//! A process's handle on the machine pool, the port of machine_lock.py's `Pool`.

use std::fs::File;
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::{Mutex, MutexGuard};

use super::files::{Mode, holders_text, lock, open, read_holder, try_lock, write_details};
use super::multi::hold_multi;
use super::wait::await_any;
use super::{
    GATE_SUFFIX, LOCK_HOLDER_QUEUE, LOCK_HOLDER_SEPARATOR, LOCK_TAKEN, LOCK_WAITING, MULTI_WAITING, holder_details,
    pool_size, slot_path,
};
use crate::template::fill;

/// One slot [`Pool::take`] handed out: the inherited slot, or a locked machine slot file. Keep it while the heavy
/// process runs; [`Pool::release`] (or dropping a machine slot) frees it.
#[derive(Debug)]
pub struct Slot(Held);

#[derive(Debug)]
enum Held {
    /// The slot this process's parent holds (no slot file).
    Inherited,
    /// A machine slot file, locked exclusively until closed.
    Machine(File),
}

impl Slot {
    /// True for the slot inherited from the parent.
    pub fn is_inherited(&self) -> bool {
        matches!(self.0, Held::Inherited)
    }
}

/// What the pool's mutex guards.
#[derive(Debug)]
struct Inner {
    /// Inherited slots not handed out.
    inherited: usize,
    /// [`LOCK_WAITING`] printed.
    waiting_printed: bool,
    /// [`LOCK_TAKEN`] printed.
    taken_printed: bool,
    /// [`MULTI_WAITING`] printed.
    multi_waiting_printed: bool,
}

/// Which once-per-pool line to print.
#[derive(Clone, Copy)]
enum Once {
    Waiting,
    Taken,
    MultiWaiting,
}

/// A process's handle on the machine pool at `path` (`size` slots; each client sees a prefix of the slots), with
/// the slots inherited from its parent ([`super::inherited_slots`]). Safe to share between threads. Its
/// [`LOCK_WAITING`] and [`LOCK_TAKEN`] lines go to stdout, or to the file [`Pool::with_output`] names.
#[derive(Debug)]
pub struct Pool {
    path: PathBuf,
    size: usize,
    details: String,
    inner: Mutex<Inner>,
    output: Option<File>,
}

/// Holds one slot until dropped ([`Pool::slot`]).
#[derive(Debug)]
pub struct SlotGuard<'pool> {
    pool: &'pool Pool,
    slot: Option<Slot>,
}

impl SlotGuard<'_> {
    /// The slot held.
    pub fn slot(&self) -> Option<&Slot> {
        self.slot.as_ref()
    }
}

impl Drop for SlotGuard<'_> {
    fn drop(&mut self) {
        if let Some(slot) = self.slot.take() {
            self.pool.release_or_warn(slot);
        }
    }
}

type IndexedSlot = (usize, File);
/// What a grab returns: a free slot file claimed (`None` when every slot is held), and the held slot files it passed,
/// open, with their indices.
type Grab = (Option<IndexedSlot>, Vec<IndexedSlot>);

fn poisoned() -> io::Error {
    io::Error::other("machine_lock: the pool's mutex is poisoned")
}

impl Pool {
    /// The pool at `path` with `size` slots ([`pool_size`] when `None`) and `inherited` slots from the parent. Reads
    /// this process's holder details once ([`holder_details`]).
    pub fn new(path: impl Into<PathBuf>, size: Option<usize>, inherited: usize) -> io::Result<Self> {
        Ok(Self {
            path: path.into(),
            size: size.unwrap_or_else(pool_size),
            details: holder_details()?,
            inner: Mutex::new(Inner {
                inherited,
                waiting_printed: false,
                taken_printed: false,
                multi_waiting_printed: false,
            }),
            output: None,
        })
    }

    /// The pool with its [`LOCK_WAITING`] and [`LOCK_TAKEN`] lines going to `output` (e.g. a run's log,
    /// [`crate::runlog::RunLog::writer`]) instead of stdout.
    #[must_use]
    pub fn with_output(mut self, output: File) -> Self {
        self.output = Some(output);
        self
    }

    /// The pool's queue file.
    pub fn path(&self) -> &Path {
        &self.path
    }

    /// The number of machine slots.
    pub fn size(&self) -> usize {
        self.size
    }

    fn inner(&self) -> io::Result<MutexGuard<'_, Inner>> {
        self.inner.lock().map_err(|_| poisoned())
    }

    /// Prints `line` to the pool's output (stdout, flushed, by default) the first time `which` comes up in this
    /// pool.
    fn print_once(&self, which: Once, line: &str) -> io::Result<()> {
        {
            let mut inner = self.inner()?;
            let printed = match which {
                Once::Waiting => &mut inner.waiting_printed,
                Once::Taken => &mut inner.taken_printed,
                Once::MultiWaiting => &mut inner.multi_waiting_printed,
            };
            if *printed {
                return Ok(());
            }
            *printed = true;
        }
        if let Some(mut file) = self.output.as_ref() {
            return writeln!(file, "{line}");
        }
        let mut out = io::stdout().lock();
        writeln!(out, "{line}")?;
        out.flush()
    }

    /// Prints [`LOCK_WAITING`] once: `taken` are the held slot files, and `queue_holder` the queue's holder when this
    /// taker waits behind it.
    fn waiting<P: AsRef<Path>>(&self, taken: &[P], queue_holder: Option<&str>) -> io::Result<()> {
        let mut holders: Vec<String> = queue_holder
            .map(|h| fill(LOCK_HOLDER_QUEUE, &[("holder", h)]))
            .into_iter()
            .collect();
        holders.push(holders_text(taken)?);
        holders.retain(|holder| !holder.is_empty());
        let path = self.path.to_string_lossy();
        let free = self.size.saturating_sub(taken.len()).to_string();
        let size = self.size.to_string();
        let holders = holders.join(LOCK_HOLDER_SEPARATOR);
        let line = fill(
            LOCK_WAITING,
            &[("path", &path), ("free", &free), ("size", &size), ("holders", &holders)],
        );
        self.print_once(Once::Waiting, &line)
    }

    /// The slot files another open holds now: a shared probe fails on a held slot. Python's `_probe_held`.
    pub fn probe_held(&self) -> io::Result<Vec<PathBuf>> {
        let mut held = Vec::new();
        for index in 0..self.size {
            let path = slot_path(&self.path, index);
            let file = open(&path)?;
            if try_lock(&file, Mode::Shared)? {
                file.unlock()?;
            } else {
                held.push(path);
            }
        }
        Ok(held)
    }

    /// Under the gate: a free slot file claimed without blocking (`None` when every slot is held), and the held slot
    /// files it passed, open.
    fn grab(&self, claimed: &[usize]) -> io::Result<Grab> {
        let mut busy = Vec::new();
        for index in 0..self.size {
            if claimed.contains(&index) {
                continue;
            }
            let path = slot_path(&self.path, index);
            let file = open(&path)?;
            if try_lock(&file, Mode::Exclusive)? {
                drop(busy);
                write_details(&file, &self.details)?;
                return Ok((Some((index, file)), Vec::new()));
            }
            busy.push((index, file));
        }
        Ok((None, busy))
    }

    fn gate(&self) -> io::Result<File> {
        let mut name = self.path.as_os_str().to_owned();
        name.push(GATE_SUFFIX);
        let gate = open(Path::new(&name))?;
        lock(&gate, Mode::Exclusive)?;
        Ok(gate)
    }

    fn take_inherited(&self) -> io::Result<bool> {
        let mut inner = self.inner()?;
        if inner.inherited > 0 {
            inner.inherited -= 1;
            return Ok(true);
        }
        Ok(false)
    }

    /// One queue turn for a single or a whole batch. Never block on the queue under the gate.
    fn take_queue(&self) -> io::Result<(File, bool)> {
        let queue = open(&self.path)?;
        let held = {
            let _gate = self.gate()?;
            if try_lock(&queue, Mode::Exclusive)? {
                return Ok((queue, false));
            }
            self.probe_held()?
        };
        self.waiting(&held, Some(&read_holder(&self.path)?))?;
        lock(&queue, Mode::Exclusive)?;
        Ok((queue, true))
    }

    /// Under the same queue lock, take a slot outside the batch's own claims.
    fn take_machine_slot(&self, queue: &File, claimed: &[usize], waited: &mut bool) -> io::Result<IndexedSlot> {
        let (grabbed, busy) = {
            let _gate = self.gate()?;
            self.grab(claimed)?
        };
        if let Some(slot) = grabbed {
            return Ok(slot);
        }
        *waited = true;
        // All slots are held, including our own. Only wait on other holders.
        let paths: Vec<_> = (0..self.size).map(|index| slot_path(&self.path, index)).collect();
        self.waiting(&paths, None)?;
        write_details(queue, &self.details)?;
        let slot = await_any(busy)?;
        write_details(&slot.1, &self.details)?;
        Ok(slot)
    }

    /// One slot, blocking until one is free: the inherited slot when free, else a machine slot. Prints
    /// [`LOCK_TAKEN`] once if it waited.
    pub fn take(&self) -> io::Result<Slot> {
        if self.take_inherited()? {
            return Ok(Slot(Held::Inherited));
        }
        let (queue, mut waited) = self.take_queue()?;
        let (_, file) = self.take_machine_slot(&queue, &[], &mut waited)?;
        drop(queue);
        if waited {
            self.print_once(Once::Taken, LOCK_TAKEN)?;
        }
        Ok(Slot(Held::Machine(file)))
    }

    /// Frees a slot [`Pool::take`] returned: the inherited slot goes back to this pool, a machine slot file is
    /// closed.
    pub fn release(&self, slot: Slot) -> io::Result<()> {
        match slot.0 {
            Held::Inherited => {
                self.inner()?.inherited += 1;
                Ok(())
            }
            Held::Machine(file) => {
                drop(file);
                Ok(())
            }
        }
    }

    /// `count` slots, blocking until all are held: the way a process takes more than one slot (the module docs' rule).
    /// Holds the multi-take lock ([`super::multi_path`]) through one queue turn for all machine slots.
    /// While another multi-slot taker holds the lock, prints [`MULTI_WAITING`] naming it, once per pool.
    /// A `count` of 0 returns no slots and
    /// of 1 takes one slot through [`Pool::take`] alone (a single taker never waits while holding a slot). A `count`
    /// above the pool's size is an `InvalidInput` error, before anything is taken; when a take fails part-way, the
    /// slots already taken are released.
    pub fn take_many(&self, count: usize) -> io::Result<Vec<Slot>> {
        if count > self.size {
            return Err(io::Error::new(
                io::ErrorKind::InvalidInput,
                format!("machine_lock: {count} slots asked of a pool of {}", self.size),
            ));
        }
        if count <= 1 {
            return (0..count).map(|_| self.take()).collect();
        }
        let _multi = hold_multi(&self.path, &self.details, |path, holder| {
            let path = path.to_string_lossy();
            let line = fill(MULTI_WAITING, &[("path", &path), ("holder", holder)]);
            self.print_once(Once::MultiWaiting, &line)
        })?;
        let mut slots = Vec::with_capacity(count);
        if let Err(error) = self.fill_batch(count, &mut slots) {
            for slot in slots {
                self.release_or_warn(slot);
            }
            return Err(error);
        }
        Ok(slots)
    }

    fn fill_batch(&self, count: usize, slots: &mut Vec<Slot>) -> io::Result<()> {
        while slots.len() < count && self.take_inherited()? {
            slots.push(Slot(Held::Inherited));
        }
        if slots.len() == count {
            return Ok(());
        }
        let (queue, mut waited) = self.take_queue()?;
        let mut claimed = Vec::with_capacity(count - slots.len());
        while slots.len() < count {
            let (index, file) = self.take_machine_slot(&queue, &claimed, &mut waited)?;
            claimed.push(index);
            slots.push(Slot(Held::Machine(file)));
        }
        drop(queue);
        if waited {
            self.print_once(Once::Taken, LOCK_TAKEN)?;
        }
        Ok(())
    }

    /// Releases `slot` where no caller can take the error: a failure goes to stderr.
    fn release_or_warn(&self, slot: Slot) {
        if let Err(error) = self.release(slot) {
            let _ = writeln!(io::stderr(), "machine_lock: a slot's release failed: {error}");
        }
    }

    /// Holds one slot ([`Pool::take`]) until the guard drops, which releases it.
    pub fn slot(&self) -> io::Result<SlotGuard<'_>> {
        Ok(SlotGuard {
            pool: self,
            slot: Some(self.take()?),
        })
    }
}
