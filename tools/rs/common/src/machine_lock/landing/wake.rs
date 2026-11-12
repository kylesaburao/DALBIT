//! Wakes a waiting landing when any ticket ahead of it ends.

use std::fs::File;
use std::io;
use std::sync::mpsc;
use std::thread;

use super::super::files::{Mode, lock};

/// The name of each waker thread.
const WAKER_NAME: &str = "landing-wait";

/// Blocks until one of the locked tickets `ahead` is freed (its holder ended or left). flock waits on one file, so one
/// thread per file blocks on a shared lock of it; the first to get it wakes the caller and every thread closes its
/// file once its own lock comes, so a thread whose ticket's holder is still alive waits on, holding nothing, until
/// that holder ends. Fails when `ahead` is empty or every thread's lock failed.
pub(super) fn await_first_end(ahead: Vec<File>) -> io::Result<()> {
    let total = ahead.len();
    if total == 0 {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "landing lock: no ticket to wait on",
        ));
    }
    let (sender, receiver) = mpsc::channel::<io::Result<()>>();
    for file in ahead {
        let sender = sender.clone();
        thread::Builder::new().name(WAKER_NAME.to_owned()).spawn(move || {
            let locked = lock(&file, Mode::Shared);
            drop(file);
            // The caller may have woken already and gone; nobody needs this one's news then.
            let _ = sender.send(locked);
        })?;
    }
    drop(sender);
    let mut first_error = None;
    for _ in 0..total {
        match receiver.recv() {
            Ok(Ok(())) => return Ok(()),
            Ok(Err(error)) => {
                first_error.get_or_insert(error);
            }
            Err(_) => break,
        }
    }
    Err(first_error.unwrap_or_else(|| io::Error::other("landing lock: every ticket's waiter ended")))
}
