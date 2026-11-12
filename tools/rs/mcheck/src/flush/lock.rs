//! The flush lock and the pending lock: flocks on files beside the machine pool's lock files (or the test override).
//! Each open is its own open file description, so its flock is independent of every other open.

use std::fs::{File, OpenOptions, TryLockError};
use std::io;
use std::path::Path;

use super::FlushError;

/// Opens (creating) the lock file at `path`.
pub fn open(path: &Path) -> Result<File, FlushError> {
    OpenOptions::new()
        .read(true)
        .write(true)
        .create(true)
        .truncate(false)
        .open(path)
        .map_err(|source| FlushError::io(format!("open the lock {}", path.display()), source))
}

/// Takes `file`'s exclusive flock, waiting for it, retrying when a signal interrupts the wait.
pub fn take(file: &File) -> Result<(), FlushError> {
    loop {
        match file.lock() {
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            Err(source) => return Err(FlushError::io("take a lock", source)),
            Ok(()) => return Ok(()),
        }
    }
}

/// Takes `file`'s exclusive flock only when it is free: false when another open holds it.
pub fn try_take(file: &File) -> Result<bool, FlushError> {
    match file.try_lock() {
        Ok(()) => Ok(true),
        Err(TryLockError::WouldBlock) => Ok(false),
        Err(TryLockError::Error(source)) => Err(FlushError::io("try a lock", source)),
    }
}

/// True when another open holds the lock at `path` (probed and released at once; false when it can't be probed).
pub fn held(path: &Path) -> bool {
    let Ok(file) = open(path) else { return false };
    match try_take(&file) {
        Ok(true) => {
            let _ = file.unlock();
            false
        }
        Ok(false) => true,
        Err(_) => false,
    }
}
