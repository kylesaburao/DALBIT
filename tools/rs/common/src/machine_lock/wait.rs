//! Waits on several held slot files at once, the port of machine_lock.py's `_await_any`.

use std::fs::File;
use std::io;
use std::sync::{Arc, Condvar, Mutex};
use std::thread;

use super::files::{Mode, lock};

/// The waiter threads' shared state.
#[derive(Default)]
struct State {
    /// Set once the caller has taken its slot; a thread that locks after that frees its file.
    done: bool,
    /// Files locked while `done` was unset, in lock order.
    collected: Vec<(usize, File)>,
    /// Threads whose lock call failed.
    failed: usize,
    /// The first such failure.
    error: Option<io::Error>,
}

type Shared = Arc<(Mutex<State>, Condvar)>;

/// The name of each waiter thread.
const WAITER_NAME: &str = "machine-lock-wait";

fn poisoned() -> io::Error {
    io::Error::other("machine_lock: the slot waiters' mutex is poisoned")
}

/// Blocks until one of the held slot files `busy` is free and returns it locked. flock waits on one file, so one
/// thread per file blocks on its lock; the first to lock is kept, and a thread whose lock succeeds after that unlocks
/// and closes its file. The threads own their files. Fails when `busy` is empty or every thread's lock failed (the
/// Python waits forever there).
pub(super) fn await_any(busy: Vec<(usize, File)>) -> io::Result<(usize, File)> {
    let total = busy.len();
    if total == 0 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "machine_lock: no slot to wait on",
        ));
    }
    let shared: Shared = Arc::new((Mutex::new(State::default()), Condvar::new()));
    for (index, file) in busy {
        let waiter = Arc::clone(&shared);
        if let Err(error) = thread::Builder::new()
            .name(WAITER_NAME.to_owned())
            .spawn(move || wait_slot(index, file, &waiter))
        {
            // Existing waiters may outlive this call. Release any wins and reject later ones.
            let mut state = shared.0.lock().map_err(|_| poisoned())?;
            state.done = true;
            state.collected.clear();
            return Err(error);
        }
    }
    let (mutex, cond) = &*shared;
    let mut state = mutex.lock().map_err(|_| poisoned())?;
    while state.collected.is_empty() {
        if state.failed == total {
            return Err(state.error.take().unwrap_or_else(poisoned));
        }
        state = cond.wait(state).map_err(|_| poisoned())?;
    }
    state.done = true;
    let mut collected = std::mem::take(&mut state.collected).into_iter();
    drop(state);
    let kept = collected.next().ok_or_else(poisoned)?;
    for (_, extra) in collected {
        release(extra);
    }
    Ok(kept)
}

/// One waiter thread: blocks on `file`'s lock, then hands it over or, once the wait is over, frees it.
fn wait_slot(index: usize, file: File, shared: &Shared) {
    let (mutex, cond) = &**shared;
    let locked = lock(&file, Mode::Exclusive);
    let Ok(mut state) = mutex.lock() else {
        return; // the caller sees the poison; dropping the file frees its lock
    };
    match locked {
        Err(error) => {
            state.failed += 1;
            state.error.get_or_insert(error);
            cond.notify_all();
        }
        Ok(()) if !state.done => {
            state.collected.push((index, file));
            cond.notify_all();
        }
        Ok(()) => {
            drop(state);
            release(file);
        }
    }
}

/// Unlocks and closes a file this process locked and won't keep.
fn release(file: File) {
    // Closing the file frees its lock too, so a failed unlock loses nothing.
    let _ = file.unlock();
}
