//! The suites run on a range: run_suites under the pool hold, in the watcher's worktree, its output in a log file.

use std::fs::File;
use std::path::Path;
use std::process::{Command, Stdio};

use crate::error::WatchError;
use crate::exec::{self, Cmd};
use crate::plan;

/// Starts a failed suite's line in run_suites' output (`KNOWN RED` lines start otherwise and don't fail the run).
const FAIL_PREFIX: &str = "FAIL";
/// The extension of the file run_suites' `--log` writes its `.status` and `.times` beside.
pub const RUN_LOG_EXT: &str = "run";
/// The extension of the file holding run_suites' output.
pub const OUTPUT_EXT: &str = "log";
/// run_suites' options for a watcher run: a failure already red on main passes, and its progress goes to a `--log`.
const KNOWN_RED: &str = "--known-red";
const LOG_OPTION: &str = "--log";

/// How a run ended.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Ran {
    /// Whether run_suites exited 0.
    pub passed: bool,
    /// Its exit code, when it had one.
    pub code: Option<i32>,
    /// Its FAIL lines, in order.
    pub fails: Vec<String>,
}

/// The FAIL lines of run_suites' `output`.
pub fn fail_lines(output: &str) -> Vec<String> {
    output
        .lines()
        .filter(|l| l.starts_with(FAIL_PREFIX))
        .map(str::to_owned)
        .collect()
}

/// run_suites' command line for the suites `names`: the hold, run_suites, `--only` each, the known-red rule and the run
/// log base. The caller only has names for a list which_suites gave, so no line is the full suite's; an empty `names`
/// is refused.
pub fn command(hold: &[String], run: &[String], names: &[String], run_log: &Path) -> Option<Cmd> {
    if names.is_empty() {
        return None;
    }
    let tail = plan::only_args(names).into_iter().chain([
        KNOWN_RED.to_owned(),
        LOG_OPTION.to_owned(),
        run_log.display().to_string(),
    ]);
    Some(exec::with(&exec::with(hold, run.iter().cloned()), tail))
}

/// Runs `cmd` in `tree` with its stdout and stderr in the file `output`, then reads its FAIL lines from that file.
pub fn execute(cmd: &[String], tree: &Path, output: &Path) -> Result<Ran, WatchError> {
    let (program, args) = cmd.split_first().ok_or(WatchError::EmptyCommand)?;
    let file = File::create(output).map_err(|e| WatchError::io(format!("creating {}", output.display()), e))?;
    let again = file
        .try_clone()
        .map_err(|e| WatchError::io(format!("duplicating {}", output.display()), e))?;
    let status = Command::new(program)
        .args(args)
        .current_dir(tree)
        .stdin(Stdio::null())
        .stdout(Stdio::from(file))
        .stderr(Stdio::from(again))
        .status()
        .map_err(|source| WatchError::Spawn {
            program: program.clone(),
            source,
        })?;
    let text = std::fs::read(output).map_err(|e| WatchError::io(format!("reading {}", output.display()), e))?;
    Ok(Ran {
        passed: status.success(),
        code: status.code(),
        fails: fail_lines(&String::from_utf8_lossy(&text)),
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fail_lines_skip_known_reds() {
        let out = "PASS a\nFAIL b: 1 assertion\nKNOWN RED on main abc: c\nDONE 1 passed, 1 failed\nFAIL d\n";
        assert_eq!(fail_lines(out), ["FAIL b: 1 assertion", "FAIL d"]);
    }

    #[test]
    fn the_command_names_each_suite_and_is_never_the_full_suite() {
        let hold = vec!["mhold".to_owned(), "slots".to_owned()];
        let run = vec!["run_suites".to_owned()];
        let names = vec!["a".to_owned(), "b".to_owned()];
        assert_eq!(
            command(&hold, &run, &names, Path::new("/l/x.run")).unwrap(),
            [
                "mhold",
                "slots",
                "run_suites",
                "--only",
                "a",
                "--only",
                "b",
                "--known-red",
                "--log",
                "/l/x.run"
            ]
        );
        assert_eq!(command(&hold, &run, &[], Path::new("/l/x.run")), None);
    }
}
