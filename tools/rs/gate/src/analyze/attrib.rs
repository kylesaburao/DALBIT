//! Charging luau-lsp's output to a file, ported from code_quality_test.py: `own_lines`, `analyze_count` and
//! `run_failure`.

use std::sync::LazyLock;

use regex::Regex;

use crate::proc::Completed;
use crate::py::text::{splitlines, strip};
use crate::record::{ANALYZE_FAILED, Analyzed};

/// Python's `ANALYZE_LINE`: a diagnostic line, `<file>:<line>:<col>[-<col>]: (E|W<n>) `.
pub const ANALYZE_LINE: &str = r"^.*?:\d+:\d+(?:-\d+)?: \([EW]\d+\) ";
/// Python's `ANALYZE_TOO_COMPLEX`.
pub const ANALYZE_TOO_COMPLEX: &str = "too complex to typecheck";
/// Python's `ANALYZE_MAPPED_SUFFIX`: luau-lsp names a mapped file by its absolute path then ` [instance path]`.
pub const ANALYZE_MAPPED_SUFFIX: &str = " [";
/// Python's `ANALYZE_UNMAPPED_SUFFIX`: an unmapped file by its path relative to the working directory then `:`.
pub const ANALYZE_UNMAPPED_SUFFIX: &str = ":";
/// Python's `ANALYZE_ERROR_LOG`.
pub const ANALYZE_ERROR_LOG: &str = "[ERROR]";

/// [`ANALYZE_LINE`] compiled; `None` only if the constant were not a valid pattern (a test checks it is).
static LINE: LazyLock<Option<Regex>> = LazyLock::new(|| Regex::new(ANALYZE_LINE).ok());

/// Whether `line` is a diagnostic line (Python's `ANALYZE_LINE.match`).
pub fn is_diagnostic(line: &str) -> bool {
    LINE.as_ref().is_some_and(|re| re.is_match(line))
}

/// A file as luau-lsp is given it: the path relative to the repo (as Python's `path`) and its absolute path.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Target {
    /// The repo-relative path.
    pub path: String,
    /// The absolute path.
    pub absolute: String,
}

/// The output lines about this file itself (Python's `own_lines`).
pub fn own_lines<'a>(lines: &[&'a str], target: &Target) -> Vec<&'a str> {
    let prefixes = [
        format!("{}{ANALYZE_MAPPED_SUFFIX}", target.absolute),
        format!("{}{ANALYZE_UNMAPPED_SUFFIX}", target.absolute),
        format!("{}{ANALYZE_UNMAPPED_SUFFIX}", target.path),
    ];
    lines
        .iter()
        .copied()
        .filter(|line| prefixes.iter().any(|p| line.starts_with(p.as_str())))
        .collect()
}

/// The file's analyze record from luau-lsp's output lines: its own diagnostics, or too complex (Python's
/// `analyze_count`).
pub fn analyze_count(lines: &[&str], target: &Target) -> Analyzed {
    let own = own_lines(lines, target);
    if own.iter().any(|line| line.contains(ANALYZE_TOO_COMPLEX)) {
        return Analyzed::TooComplex;
    }
    Analyzed::Count(own.iter().filter(|line| is_diagnostic(line)).count() as u64)
}

/// Why a finished luau-lsp run failed (a nonzero exit or an `[ERROR]` log line on stderr), or `None` (Python's
/// `run_failure`).
pub fn run_failure(run: &Completed) -> Option<String> {
    let errors: Vec<&str> = splitlines(&run.stderr)
        .into_iter()
        .filter(|line| line.starts_with(ANALYZE_ERROR_LOG))
        .map(strip)
        .collect();
    if run.code != 0 {
        let joined = format!("{}\n{}", run.stderr, run.stdout);
        let last: Vec<&str> = splitlines(&joined)
            .into_iter()
            .map(strip)
            .filter(|l| !l.is_empty())
            .collect();
        let detail = if errors.is_empty() {
            last.last().copied()
        } else {
            errors.first().copied()
        };
        return Some(format!(
            "exited {}{}",
            run.code,
            detail.map(|d| format!(": {d}")).unwrap_or_default()
        ));
    }
    errors.first().map(|e| (*e).to_owned())
}

/// The record of a finished single-file run: the failure, or the count over stdout then stderr joined as Python
/// joins them (`r.stdout + r.stderr`, no separator).
pub fn single_record(run: &Completed, target: &Target) -> Analyzed {
    if let Some(why) = run_failure(run) {
        return Analyzed::Failed(format!("{ANALYZE_FAILED}{why}"));
    }
    let joined = format!("{}{}", run.stdout, run.stderr);
    analyze_count(&splitlines(&joined), target)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pattern_compiles() {
        assert!(LINE.is_some());
        assert!(is_diagnostic("a.luau:3:1-4: (W0) TypeError: x"));
        assert!(!is_diagnostic("[INFO] Loading"));
    }
}
