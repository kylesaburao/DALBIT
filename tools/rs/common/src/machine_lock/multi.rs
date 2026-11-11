//! The multi-take lock (Rust only; Python takes one slot per process and never uses it): the file every taker of more
//! than one slot holds exclusively while it takes them ([`super::Pool::take_many`]), so at most one process ever holds
//! part of what it needs while it waits for the rest (no hold and wait).

use std::fs::File;
use std::io;
use std::path::{Path, PathBuf};

use super::MULTI_SUFFIX;
use super::files::{Mode, lock, open, read_holder, try_lock, write_details};

/// The multi-take lock file of the pool at `path`: `path` + [`MULTI_SUFFIX`].
pub fn multi_path(path: &Path) -> PathBuf {
    let mut name = path.as_os_str().to_owned();
    name.push(MULTI_SUFFIX);
    PathBuf::from(name)
}

/// Takes the multi-take lock of the pool at `pool_path`, blocking while another multi-slot taker holds it: then calls
/// `on_wait` once with that holder's details before blocking. Writes `details` into the file once it has the lock and
/// returns the file; the lock is held until the file closes or the process ends.
pub(super) fn hold_multi(
    pool_path: &Path,
    details: &str,
    on_wait: impl FnOnce(&Path, &str) -> io::Result<()>,
) -> io::Result<File> {
    let path = multi_path(pool_path);
    let file = open(&path)?;
    if !try_lock(&file, Mode::Exclusive)? {
        let holder = read_holder(&path)?;
        on_wait(&path, &holder)?;
        lock(&file, Mode::Exclusive)?;
    }
    write_details(&file, details)?;
    Ok(file)
}
