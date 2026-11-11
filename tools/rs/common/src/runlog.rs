//! A run's log file: the run's lines, then one final `DONE exit <code>` line, the shell convention of
//! docs/BUILDER.md ("A run is its own background job"). A wait on the run is `mwait` ([`wait_command`]), which ends on
//! that line, on the run's exit or at a deadline.

use std::fs::{File, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

use crate::deadline::Deadline;

/// The start of a log's final line, followed by the run's exit code.
pub const DONE_PREFIX: &str = "DONE exit ";
/// The one wait's command, installed on PATH machine-wide (tools/rs/README.md "mwait").
pub const WAIT_PROGRAM: &str = "mwait";
/// The end of each log line.
const LINE_END: &str = "\n";
/// Characters a path may hold and still go into a shell command unquoted.
const SHELL_SAFE: &str = "/._-+:@%,=";
/// Shell single quote, and how one is written inside a single-quoted word.
const QUOTE: char = '\'';
const QUOTED_QUOTE: &str = r#"'"'"'"#;

/// A run's log, written line by line (each line reaches the file as it is written). The log is open in append mode,
/// so lines from [`RunLog::writer`] handles (a child's output) and from the log itself stay in order and never
/// overwrite each other.
#[derive(Debug)]
pub struct RunLog {
    path: PathBuf,
    file: File,
}

impl RunLog {
    /// Creates (or empties) the log at `path` and opens it for appending.
    pub fn create(path: impl Into<PathBuf>) -> io::Result<Self> {
        let path = path.into();
        File::create(&path)?;
        let file = OpenOptions::new().append(true).open(&path)?;
        Ok(Self { path, file })
    }

    /// Another append handle on the log, e.g. a child's stdout or stderr, or [`crate::machine_lock::Pool`]'s
    /// output: its writes land at the log's end, after every line written before them.
    pub fn writer(&self) -> io::Result<File> {
        self.file.try_clone()
    }

    /// The log's path.
    pub fn path(&self) -> &Path {
        &self.path
    }

    /// Appends `text` as one line.
    pub fn line(&mut self, text: &str) -> io::Result<()> {
        self.file.write_all(format!("{text}{LINE_END}").as_bytes())
    }

    /// Appends the final line, [`DONE_PREFIX`] and `exit_code`, and closes the log.
    pub fn finish(mut self, exit_code: i32) -> io::Result<()> {
        self.line(&done_line(exit_code))?;
        self.file.sync_all()
    }
}

/// A log's final line for `exit_code`, without its newline.
pub fn done_line(exit_code: i32) -> String {
    format!("{DONE_PREFIX}{exit_code}")
}

/// The command a caller prints so a waiter ends on the log's DONE line, when the run `pid` is gone, or at `deadline`:
/// `mwait <log> <pid> <deadline>` ([`WAIT_PROGRAM`]), the log quoted for the shell when it needs it.
pub fn wait_command(log: &Path, pid: u32, deadline: Deadline) -> String {
    let log = shell_quote(&log.to_string_lossy());
    format!("{WAIT_PROGRAM} {log} {pid} {deadline}")
}

/// `word` as one shell word: as is when every character is safe, else single-quoted.
fn shell_quote(word: &str) -> String {
    if !word.is_empty()
        && word
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || SHELL_SAFE.contains(c))
    {
        return word.to_owned();
    }
    format!("{QUOTE}{}{QUOTE}", word.replace(QUOTE, QUOTED_QUOTE))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn deadline(text: &str) -> Deadline {
        text.parse().unwrap()
    }

    #[test]
    fn wait_command_is_mwait() {
        assert_eq!(
            wait_command(Path::new("/tmp/x/run.log"), 4242, deadline("90m")),
            "mwait /tmp/x/run.log 4242 90m"
        );
        assert_eq!(
            wait_command(Path::new("/tmp/x/run.log"), 7, deadline("7200")),
            "mwait /tmp/x/run.log 7 2h"
        );
    }

    #[test]
    fn wait_command_quotes_odd_paths() {
        assert_eq!(
            wait_command(Path::new("/tmp/a b/it's.log"), 1, deadline("30s")),
            r#"mwait '/tmp/a b/it'"'"'s.log' 1 30s"#
        );
    }

    #[test]
    fn done_line_format() {
        assert_eq!(done_line(0), "DONE exit 0");
        assert_eq!(done_line(-1), "DONE exit -1");
    }
}
