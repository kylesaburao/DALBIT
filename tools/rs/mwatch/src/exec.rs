//! Runs a command line (a program and its arguments, as a list) in a folder.

use std::path::Path;
use std::process::{Command, Stdio};

use crate::error::WatchError;

/// A command line: the program, then its arguments.
pub type Cmd = Vec<String>;

/// `cmd` in `dir`, stdin closed: its stdout when it exits 0, else the typed failure.
pub fn output(cmd: &[String], dir: &Path) -> Result<String, WatchError> {
    let (program, args) = cmd.split_first().ok_or(WatchError::EmptyCommand)?;
    let out = Command::new(program)
        .args(args)
        .current_dir(dir)
        .stdin(Stdio::null())
        .output()
        .map_err(|source| WatchError::Spawn {
            program: program.clone(),
            source,
        })?;
    if out.status.success() {
        return Ok(String::from_utf8_lossy(&out.stdout).into_owned());
    }
    Err(WatchError::Exited {
        command: cmd.join(" "),
        code: out.status.code(),
        stderr: String::from_utf8_lossy(&out.stderr).trim().to_owned(),
    })
}

/// `cmd` with `more` after it.
pub fn with(cmd: &[String], more: impl IntoIterator<Item = String>) -> Cmd {
    cmd.iter().cloned().chain(more).collect()
}
