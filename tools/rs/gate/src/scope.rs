//! The file list (Python's `scope`): every `.luau` file under studio/ that git tracks, except a path with a `tests`
//! directory segment. Read from `git ls-files` exactly as the Python reads it (git's quoting of unusual names
//! included), never from a flag.

use std::path::Path;
use std::time::Duration;

use crate::error::GateError;
use crate::proc::{Outcome, Runner};
use crate::py::text::splitlines;

/// Python's `SCOPE_ROOT`.
pub const SCOPE_ROOT: &str = "studio";
/// Python's `SCOPE_EXT`.
pub const SCOPE_EXT: &str = ".luau";
/// Python's `EXCLUDED_SEGMENT`.
pub const EXCLUDED_SEGMENT: &str = "tests";
/// How long `git ls-files` may take (the Python sets no timeout; this one only stops a hung git).
const GIT_TIMEOUT: Duration = Duration::from_secs(600);

/// Whether a `git ls-files` line is in scope.
pub fn in_scope(path: &str) -> bool {
    let dirs = path.rsplit_once('/').map_or("", |(dirs, _)| dirs);
    path.ends_with(SCOPE_EXT) && (dirs.is_empty() || !dirs.split('/').any(|segment| segment == EXCLUDED_SEGMENT))
}

/// The files in scope, sorted (Python's `scope()`, run in the repo root).
pub fn scope(runner: &dyn Runner, repo: &Path) -> Result<Vec<String>, GateError> {
    let cmd: Vec<String> = ["git", "ls-files", "--", SCOPE_ROOT]
        .iter()
        .map(|s| (*s).to_owned())
        .collect();
    let done = match runner.run(&cmd, repo, GIT_TIMEOUT)? {
        Outcome::Done(done) if done.code == 0 => done,
        Outcome::Done(done) => {
            return Err(GateError::crash(format!(
                "git ls-files exited {}: {}",
                done.code,
                done.stderr.trim()
            )));
        }
        Outcome::TimedOut => return Err(GateError::crash("git ls-files timed out")),
    };
    let mut paths: Vec<String> = splitlines(&done.stdout)
        .into_iter()
        .filter(|p| in_scope(p))
        .map(str::to_owned)
        .collect();
    paths.sort();
    Ok(paths)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn scope_filter() {
        assert!(in_scope("studio/a/B.luau"));
        assert!(!in_scope("studio/a/tests/B.luau"));
        assert!(in_scope("studio/a/tests.luau"));
        assert!(!in_scope("studio/a/B.lua"));
        assert!(!in_scope("\"studio/\\355.luau\""));
    }
}
