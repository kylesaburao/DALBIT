//! `expected`: the commits to `studio/build` and `studio/context` on a ref since a root's last live build, which a
//! rebuild's expected diff lists (docs/ops/rules.md "Build code on main isn't live until its root is rebuilt").

use std::path::Path;

use crate::git;
use crate::roots::{self, BUILD_FOLDERS, Root};

/// The words that begin a failure line.
const FAIL: &str = "FAIL";
/// The number of sums commits `--candidates` lists.
const CANDIDATE_COUNT: &str = "-5";
/// `git log`'s format: short sha, ISO author date, subject, tab separated and then joined with spaces.
const FORMAT: &str = "--format=%h%x09%ad%x09%s";
const DATE_ISO: &str = "--date=iso-strict";

/// What a run printed and whether it passed.
#[derive(Debug, PartialEq, Eq)]
pub struct Report {
    /// The lines for stdout.
    pub lines: Vec<String>,
    /// False when the run ends in a FAIL line.
    pub ok: bool,
}

impl Report {
    fn fail(text: String) -> Self {
        Report {
            lines: vec![format!("{FAIL} {text}")],
            ok: false,
        }
    }
}

/// The report for `root`: the list since `base`, or the hints when `candidates`.
pub fn run(root: &str, base: Option<&str>, candidates: bool, reference: &str, repo: Option<&Path>) -> Report {
    let Some(found) = roots::find(root) else {
        return Report::fail(format!("unknown root {root}: the known roots are {}", roots::names()));
    };
    let start = repo.unwrap_or_else(|| Path::new("."));
    let top = match git::toplevel(start) {
        Ok(top) => top,
        Err(reason) => return Report::fail(format!("not in a git repository: {reason}")),
    };
    let top = Path::new(&top);
    if candidates {
        return hints(found, reference, top);
    }
    let Some(base) = base else {
        return Report::fail(format!(
            "no base for {}: pass --base (or --candidates for hints)",
            found.name
        ));
    };
    list(found, base, reference, top)
}

fn rows(text: &str) -> Vec<String> {
    text.lines()
        .map(|line| line.splitn(3, '\t').collect::<Vec<_>>().join(" "))
        .collect()
}

fn hints(root: Root, reference: &str, top: &Path) -> Report {
    let args = ["log", CANDIDATE_COUNT, DATE_ISO, FORMAT, reference, "--", root.sums];
    match git::run(top, &args) {
        Ok(text) => {
            let mut lines = vec![format!(
                "candidates: the last sums commits of {} ({}); the base is the last sums commit",
                root.name, root.sums
            )];
            lines.extend(rows(&text));
            Report { lines, ok: true }
        }
        Err(reason) => Report::fail(format!("cannot read {reference}: {reason}")),
    }
}

fn list(root: Root, base: &str, reference: &str, top: &Path) -> Report {
    // A base that starts with a dash would read as a git option.
    let resolved = if base.starts_with('-') {
        None
    } else {
        git::run(
            top,
            &["rev-parse", "--verify", "--quiet", &format!("{base}^{{commit}}")],
        )
        .ok()
    };
    let Some(resolved) = resolved.map(|out| out.trim().to_owned()) else {
        return Report::fail(format!(
            "unknown base {base} for {}: not a commit in this repository",
            root.name
        ));
    };
    if !git::succeeds(top, &["merge-base", "--is-ancestor", &resolved, reference]) {
        return Report::fail(format!(
            "unreachable base {base} for {}: not an ancestor of {reference}",
            root.name
        ));
    }
    let range = format!("{resolved}..{reference}");
    let mut args = vec!["log", "--reverse", DATE_ISO, FORMAT, range.as_str(), "--"];
    args.extend(BUILD_FOLDERS);
    match git::run(top, &args) {
        Ok(text) => {
            let mut lines = rows(&text);
            lines.push(format!("expected: {} commits since {base}", lines.len()));
            Report { lines, ok: true }
        }
        Err(reason) => Report::fail(format!("cannot list {range}: {reason}")),
    }
}
