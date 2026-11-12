//! The suites a run selects (run_suites.py `main`): the test files whose command sits past the header, discovery, the
//! `--only`/`--skip` filter, and the `--only` names that match no suite. Discovery itself is the whichsuites crate's
//! ([`whichsuites::discover`]), the one port of run_suites.py's `discover()`; this module only adapts its (name,
//! command) pairs into [`Suite`]s.

use std::path::Path;

use whichsuites::closures::RepoFiles;
use whichsuites::discover::{self, HEADER_LINES, SuiteFiles, late_commands};

use crate::consts::LATE_COMMAND;
use crate::error::Error;
use crate::patterns::Patterns;
use crate::repo;
use crate::template::fill;

/// The stderr line for an `--only` name that matches no suite (`unmatched`): the run stops before running anything.
pub const NO_SUITE: &str = "no suite: {name}; is it committed?";

/// One suite: its name and its command.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Suite {
    /// The path under studio/ of the script its command runs last, or its full path under another suite root
    /// (`suite_name`).
    pub name: String,
    /// Its command, run from the repo root under `sh -c`.
    pub cmd: String,
}

/// What discovery found in a repo: its test files and its suites.
pub struct Found {
    /// The test files among `git ls-files -- <SUITE_ROOTS>`'s lines (`test_files`).
    pub tests: Vec<String>,
    /// The suites in path order (`discover`).
    pub suites: Vec<Suite>,
}

/// The test files and suites of the repo at `root`.
///
/// # Errors
/// When git fails or a test file can't be read.
pub fn found(root: &Path, p: &Patterns) -> Result<Found, Error> {
    let listed = repo::suite_root_files(root)?;
    let listed: Vec<&str> = listed.iter().map(String::as_str).collect();
    let tests = discover::test_files(&listed);
    let text = root.to_string_lossy();
    let pairs = discover::discover(&p.which, &tests, &RepoFiles::new(&text))?;
    let suites = pairs.into_iter().map(|(name, cmd)| Suite { name, cmd }).collect();
    Ok(Found { tests, suites })
}

/// One FAIL line per test file whose run command sits past [`HEADER_LINES`] (`late_command_problems`).
///
/// # Errors
/// When a test file can't be read.
pub fn late_command_problems(root: &Path, p: &Patterns, tests: &[String]) -> Result<Vec<String>, Error> {
    let text = root.to_string_lossy();
    let files = RepoFiles::new(&text);
    let mut sorted: Vec<&String> = tests.iter().collect();
    sorted.sort();
    let mut out = Vec::new();
    let header = HEADER_LINES.to_string();
    for path in sorted {
        for (n, line) in late_commands(&p.which, path, &files.read(path)?) {
            let n = n.to_string();
            out.push(fill(
                LATE_COMMAND,
                &[("path", path), ("line", &n), ("header", &header), ("text", &line)],
            ));
        }
    }
    Ok(out)
}

/// The suites a run selects (`main`'s filter): every suite whose name holds an `--only` pick (all when there is none)
/// and no `--skip` pick.
pub fn select<'s>(suites: &'s [Suite], only: &[String], skip: &[String]) -> Vec<&'s Suite> {
    suites
        .iter()
        .filter(|s| only.is_empty() || only.iter().any(|o| s.name.contains(o.as_str())))
        .filter(|s| !skip.iter().any(|k| s.name.contains(k.as_str())))
        .collect()
}

/// The `--only` names of `only` that no suite's name holds, in order: a typo, or a test file git doesn't list yet.
/// `--skip` plays no part.
pub fn unmatched<'o>(suites: &[Suite], only: &'o [String]) -> Vec<&'o str> {
    only.iter()
        .map(String::as_str)
        .filter(|o| !suites.iter().any(|s| s.name.contains(o)))
        .collect()
}

/// The (name, command) pairs of `suites`, as the whichsuites crate takes them.
pub fn pairs<'s>(suites: impl IntoIterator<Item = &'s Suite>) -> Vec<(String, String)> {
    suites.into_iter().map(|s| (s.name.clone(), s.cmd.clone())).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn suite(name: &str) -> Suite {
        Suite {
            name: name.to_owned(),
            cmd: format!("luau studio/{name}"),
        }
    }

    #[test]
    fn select_matches_only_and_skip_as_substrings() {
        let found = [
            suite("a/tests/one.luau"),
            suite("a/tests/one_bundle.luau"),
            suite("a/tests/two.luau"),
        ];
        let only = vec!["one".to_owned()];
        let skip = vec!["bundle".to_owned()];
        assert_eq!(select(&found, &only, &[]).len(), 2);
        assert_eq!(select(&found, &[], &skip).len(), 2);
        assert_eq!(select(&found, &only, &skip).len(), 1);
        assert_eq!(
            pairs(&found[..1]),
            [("a/tests/one.luau".to_owned(), "luau studio/a/tests/one.luau".to_owned())]
        );
    }
}
