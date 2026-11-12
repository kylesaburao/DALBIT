//! The machine's landing lock (Rust only): at most one `tools/land.sh` past its plan step on the machine at a time,
//! the others queued in the order they asked, each told its place (the cost audit of 2026-11-11, cause 5: concurrent
//! landings ran the same expensive suites side by side with no machine-wide limit).
//!
//! The queue at a path is a mutex file (the path itself, held only while the queue is read or changed), a counter
//! inside it, and a folder of tickets beside it (path + [`LANDING_QUEUE_SUFFIX`]). A landing that asks takes the next
//! number under the mutex and creates its ticket, `<number>` zero-padded, locked exclusively (flock) for as long as it
//! waits and holds, with its holder details inside. The landing lock is held by the live ticket with the lowest
//! number. Each waiter blocks on every live ticket ahead of it at once ([`wake`]) and looks again when one ends, so it
//! moves up when any landing ahead ends, and takes the lock when none is left. A ticket whose flock can be taken is
//! dead (its holder ended without removing it) and is removed by the next reader. The OS frees a dead holder's flock,
//! so a killed landing never holds up the queue.

mod wake;

use std::fs::{self, File};
use std::io;
use std::path::{Path, PathBuf};

use super::files::{Mode, lock, open, read_holder, try_lock, write_details};
use crate::template::fill;

/// Defines the landing lock's path once, so [`LANDING_LOCK`] and its neighbours can be built from it.
macro_rules! landing_lock {
    () => {
        "/private/tmp/moonlight-landing.lock"
    };
}

/// The machine's landing queue: its mutex file, beside the machine pool's files.
pub const LANDING_LOCK: &str = landing_lock!();
/// Overrides [`LANDING_LOCK`], so a test's landings never touch the machine's queue.
pub const LANDING_LOCK_ENV: &str = "MOONLIGHT_LANDING_LOCK";
/// The tickets folder's suffix after the queue's path.
pub const LANDING_QUEUE_SUFFIX: &str = ".queue";
/// A waiting landing's place: `place` landings wait ahead of it besides the holder's (1 is next), of `waiting`
/// landings waiting in all, itself included.
pub const LANDING_POSITION: &str = "landing queue: position {place} of {waiting}, held by {holder}";
/// A ticket's holder details: the landing's pid (land.sh's), its checkout and its branch.
pub const LANDING_HOLDER: &str = "{pid} {checkout} {branch}";
/// The digits of a ticket's name: the counter's width, so names sort as numbers.
const TICKET_DIGITS: usize = 20;

/// Where a waiting landing stands.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Position {
    /// 1 when it is next: the live tickets ahead of it, the holder's included.
    pub place: usize,
    /// The live tickets that wait, its own included (the holder's not).
    pub waiting: usize,
    /// The holder's details ([`LANDING_HOLDER`]).
    pub holder: String,
}

impl Position {
    /// The position's line ([`LANDING_POSITION`]).
    pub fn line(&self) -> String {
        let place = self.place.to_string();
        let waiting = self.waiting.to_string();
        fill(
            LANDING_POSITION,
            &[("place", &place), ("waiting", &waiting), ("holder", &self.holder)],
        )
    }
}

/// The holder details for a landing ([`LANDING_HOLDER`]).
pub fn landing_holder(pid: u32, checkout: &str, branch: &str) -> String {
    fill(
        LANDING_HOLDER,
        &[("pid", &pid.to_string()), ("checkout", checkout), ("branch", branch)],
    )
}

/// The landing queue at a path.
#[derive(Debug, Clone)]
pub struct LandingQueue {
    path: PathBuf,
}

/// A landing's place in the queue: its ticket, locked until the ticket drops, which leaves the queue (and frees the
/// landing lock when it was held).
#[derive(Debug)]
pub struct Ticket {
    queue: LandingQueue,
    number: u64,
    path: PathBuf,
    file: Option<File>,
}

/// A live ticket ahead of another, read under the mutex.
struct Ahead {
    file: File,
    holder: String,
}

impl LandingQueue {
    /// The queue at `path` (its mutex file; [`LANDING_LOCK`] on the machine).
    pub fn new(path: impl Into<PathBuf>) -> Self {
        Self { path: path.into() }
    }

    /// The tickets folder.
    pub fn tickets(&self) -> PathBuf {
        let mut name = self.path.as_os_str().to_owned();
        name.push(LANDING_QUEUE_SUFFIX);
        PathBuf::from(name)
    }

    /// Holds the mutex until the file closes.
    fn mutex(&self) -> io::Result<File> {
        let file = open(&self.path)?;
        lock(&file, Mode::Exclusive)?;
        Ok(file)
    }

    /// Joins the queue with `details` ([`landing_holder`]): the next number, its ticket created and locked.
    pub fn join(&self, details: &str) -> io::Result<Ticket> {
        let dir = self.tickets();
        fs::create_dir_all(&dir)?;
        let mutex = self.mutex()?;
        let counted = fs::read_to_string(&self.path)?.trim().parse::<u64>().unwrap_or(0);
        let highest = numbered(&dir)?.into_iter().map(|(n, _)| n + 1).max().unwrap_or(0);
        let number = counted.max(highest);
        write_details(&mutex, &(number + 1).to_string())?;
        let path = dir.join(format!("{number:0TICKET_DIGITS$}"));
        let file = open(&path)?;
        lock(&file, Mode::Exclusive)?;
        write_details(&file, details)?;
        drop(mutex);
        Ok(Ticket {
            queue: self.clone(),
            number,
            path,
            file: Some(file),
        })
    }
}

/// The tickets in `dir` with their numbers, lowest first; names that aren't numbers are left alone.
fn numbered(dir: &Path) -> io::Result<Vec<(u64, PathBuf)>> {
    let mut found = Vec::new();
    for entry in fs::read_dir(dir)? {
        let path = entry?.path();
        if let Some(number) = path
            .file_name()
            .and_then(|n| n.to_str())
            .and_then(|n| n.parse::<u64>().ok())
        {
            found.push((number, path));
        }
    }
    found.sort();
    Ok(found)
}

impl Ticket {
    /// The ticket's number in the queue.
    pub fn number(&self) -> u64 {
        self.number
    }

    /// Under the mutex: the live tickets ahead of this one, lowest first, open, and the live ones behind it. Removes
    /// each dead ticket it meets.
    fn look(&self) -> io::Result<(Vec<Ahead>, usize)> {
        let _mutex = self.queue.mutex()?;
        let mut ahead = Vec::new();
        let mut behind = 0;
        for (number, path) in numbered(&self.queue.tickets())? {
            if number == self.number {
                continue;
            }
            let file = open(&path)?;
            if try_lock(&file, Mode::Shared)? {
                drop(file);
                fs::remove_file(&path)?;
            } else if number < self.number {
                let holder = read_holder(&path)?;
                ahead.push(Ahead { file, holder });
            } else {
                behind += 1;
            }
        }
        Ok((ahead, behind))
    }

    /// Blocks until this ticket holds the landing lock (no live ticket ahead). Each time its position differs from
    /// the last one it reported (the first time included), calls `on_position` with it before waiting.
    pub fn wait_turn(&self, mut on_position: impl FnMut(&Position) -> io::Result<()>) -> io::Result<()> {
        let mut last: Option<Position> = None;
        loop {
            let (ahead, behind) = self.look()?;
            let Some(first) = ahead.first() else {
                return Ok(());
            };
            let position = Position {
                place: ahead.len(),
                waiting: ahead.len() + behind,
                holder: first.holder.clone(),
            };
            if last.as_ref() != Some(&position) {
                on_position(&position)?;
                last = Some(position);
            }
            wake::await_first_end(ahead.into_iter().map(|a| a.file).collect())?;
        }
    }
}

impl Drop for Ticket {
    /// Leaves the queue: removes the ticket under the mutex, then closes it, which frees its lock. A ticket that can't
    /// be removed is closed all the same, and the next reader removes it as dead.
    fn drop(&mut self) {
        let mutex = self.queue.mutex();
        let _ = fs::remove_file(&self.path);
        drop(self.file.take());
        drop(mutex);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn position_line_and_holder() {
        let holder = landing_holder(42, "/w/b4", "b4-x");
        assert_eq!(holder, "42 /w/b4 b4-x");
        let position = Position {
            place: 2,
            waiting: 3,
            holder,
        };
        assert_eq!(position.line(), "landing queue: position 2 of 3, held by 42 /w/b4 b4-x");
    }

    #[test]
    fn tickets_sit_beside_the_mutex() {
        let queue = LandingQueue::new("/x/land.lock");
        assert_eq!(queue.tickets(), PathBuf::from("/x/land.lock.queue"));
        assert!(LANDING_LOCK.starts_with("/private/tmp/"));
    }
}
