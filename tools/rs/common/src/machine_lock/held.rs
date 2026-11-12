//! [`HeldSlots`]: the slots a process already holds, handed out one at a time to its workers, and grown only with
//! machine slots free at once ([`super::Pool::try_take_many`]), so its holder never queues on the machine pool and
//! never waits while holding slots (the multi-slot rule's no-hold-and-wait).

use std::io;
use std::sync::{Condvar, Mutex, MutexGuard};

use super::{Pool, Slot};

/// What the mutex guards.
#[derive(Debug)]
struct Inner {
    /// Slots held in all: the inherited ones and the machine slots taken.
    held: usize,
    /// Held slots not handed out.
    free: usize,
    /// The machine slots taken, released when the set drops.
    machine: Vec<Slot>,
}

/// A set of slots this process holds: `inherited` slots a parent holds for it, plus machine slots of `pool` that
/// [`HeldSlots::widen`] took without waiting. [`HeldSlots::hold`] hands one out until its guard drops; it waits only
/// while every held slot is handed out, never on the machine pool. The machine slots are released when the set drops.
#[derive(Debug)]
pub struct HeldSlots {
    pool: Pool,
    inner: Mutex<Inner>,
    returned: Condvar,
}

/// One slot of a [`HeldSlots`], handed back when dropped.
#[derive(Debug)]
pub struct HeldGuard<'set> {
    set: &'set HeldSlots,
}

impl Drop for HeldGuard<'_> {
    fn drop(&mut self) {
        if let Ok(mut inner) = self.set.inner.lock() {
            inner.free += 1;
        }
        self.set.returned.notify_one();
    }
}

fn poisoned() -> io::Error {
    io::Error::other("machine_lock: the held slots' mutex is poisoned")
}

impl HeldSlots {
    /// The set of `inherited` slots a parent holds, to be grown from the machine pool `pool`.
    pub fn new(pool: Pool, inherited: usize) -> Self {
        Self {
            pool,
            inner: Mutex::new(Inner {
                held: inherited,
                free: inherited,
                machine: Vec::new(),
            }),
            returned: Condvar::new(),
        }
    }

    fn inner(&self) -> io::Result<MutexGuard<'_, Inner>> {
        self.inner.lock().map_err(|_| poisoned())
    }

    /// The machine pool's queue file.
    pub fn path(&self) -> &std::path::Path {
        self.pool.path()
    }

    /// The slots held in all.
    pub fn held(&self) -> io::Result<usize> {
        Ok(self.inner()?.held)
    }

    /// Grows the set toward `wanted` slots in all with machine slots free at once, taken without waiting; the slots
    /// held in all after it. Takes nothing when `wanted` is no more than the slots held.
    pub fn widen(&self, wanted: usize) -> io::Result<usize> {
        let mut inner = self.inner()?;
        if wanted > inner.held {
            let taken = self.pool.try_take_many(wanted - inner.held)?;
            inner.held += taken.len();
            inner.free += taken.len();
            inner.machine.extend(taken);
            self.returned.notify_all();
        }
        Ok(inner.held)
    }

    /// One held slot until the guard drops, waiting only while every held slot is handed out.
    pub fn hold(&self) -> io::Result<HeldGuard<'_>> {
        let mut inner = self.inner()?;
        while inner.free == 0 {
            inner = self.returned.wait(inner).map_err(|_| poisoned())?;
        }
        inner.free -= 1;
        Ok(HeldGuard { set: self })
    }
}
