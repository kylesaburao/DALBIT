//! The machine's one full-suite lock, the port of machine_lock.py's `hold_full_suite`, and a probe of who holds it.

use std::fs::File;
use std::io::{self, Write};
use std::path::Path;

use super::files::{Mode, lock, open, read_holder, try_lock, write_details};
use super::{FULL_SUITE_TAKEN, FULL_SUITE_WAITING, holder_details};
use crate::template::fill;

/// Takes the full-suite lock at `path` ([`super::FULL_SUITE_LOCK`] on the machine), blocking while another full run
/// holds it: then prints [`FULL_SUITE_WAITING`] naming that holder once, and [`FULL_SUITE_TAKEN`] once it has the
/// lock. Writes this process's details into it and returns the file; the lock is held until the file closes or the
/// process ends.
pub fn hold_full_suite(path: &Path) -> io::Result<File> {
    let file = open(path)?;
    if !try_lock(&file, Mode::Exclusive)? {
        let holder = read_holder(path)?;
        print_line(&fill(
            FULL_SUITE_WAITING,
            &[("path", &path.to_string_lossy()), ("holder", &holder)],
        ))?;
        lock(&file, Mode::Exclusive)?;
        print_line(FULL_SUITE_TAKEN)?;
    }
    write_details(&file, &holder_details()?)?;
    Ok(file)
}

/// Who holds the full-suite lock at `path` now, without keeping it: `None` when it is free, else the holder's details
/// (as [`hold_full_suite`] prints them). Probes with a shared lock taken without blocking and released at once. A
/// missing file is free and is not created.
pub fn probe_full_suite(path: &Path) -> io::Result<Option<String>> {
    let file = match File::open(path) {
        Ok(file) => file,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(error),
    };
    if try_lock(&file, Mode::Shared)? {
        file.unlock()?;
        return Ok(None);
    }
    read_holder(path).map(Some)
}

fn print_line(line: &str) -> io::Result<()> {
    let mut out = io::stdout().lock();
    writeln!(out, "{line}")?;
    out.flush()
}
