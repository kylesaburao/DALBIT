//! The check-in a failure (or a range that needs the full suite) is posted with: one `watch:<tip>` task through
//! `mcheck`, started for the owner and then blocked with the reason. The texts are pure.

use std::path::Path;

use crate::error::WatchError;
use crate::exec::{self, Cmd};
use crate::git::Commit;
use crate::run::Ran;
use crate::{WATCH_TASK, WATCH_WRITER, short};

/// The failure lines a reason quotes.
const QUOTED_FAILS: usize = 3;
/// The commits a reason lists before it says how many more.
const LISTED_COMMITS: usize = 5;
/// Joins the parts of a reason.
const PART_SEPARATOR: &str = "; ";
/// mcheck's subcommands and options.
const START: &str = "start";
const BLOCK: &str = "block";
const OWNER: &str = "--owner";
const TITLE: &str = "--title";
const WRITER: &str = "--writer";

/// `text` as one line (a line break becomes a space), since mcheck takes one-line texts.
fn one_line(text: &str) -> String {
    text.replace(['\n', '\r'], " ")
}

/// The pushed commits, one `<sha> <author>: <subject>` each, newest first, at most [`LISTED_COMMITS`].
pub fn commits_text(commits: &[Commit]) -> String {
    let mut parts: Vec<String> = commits
        .iter()
        .take(LISTED_COMMITS)
        .map(|c| format!("{} {}: {}", short(&c.sha), c.author, c.subject))
        .collect();
    if commits.len() > LISTED_COMMITS {
        parts.push(format!("and {} more", commits.len() - LISTED_COMMITS));
    }
    one_line(&parts.join(PART_SEPARATOR))
}

/// The reason for a failed run of `range`.
pub fn failure_reason(range: &str, ran: &Ran, log: &Path, commits: &[Commit]) -> String {
    let fails = if ran.fails.is_empty() {
        format!(
            "no FAIL line, exit {}",
            ran.code.map_or("by signal".to_owned(), |c| c.to_string())
        )
    } else {
        ran.fails
            .iter()
            .take(QUOTED_FAILS)
            .map(String::as_str)
            .collect::<Vec<_>>()
            .join(PART_SEPARATOR)
    };
    one_line(&format!(
        "suites failed on main {range} ({fails}): fix forward; log {}; pushed {}",
        log.display(),
        commits_text(commits)
    ))
}

/// The reason for a range whose suites weren't run because which_suites wants the full suite for `why`.
pub fn full_reason(range: &str, why: &str, commits: &[Commit]) -> String {
    one_line(&format!(
        "the full suite would be needed on main {range} ({why}), and the watcher runs none: run it if it is wanted; pushed {}",
        commits_text(commits)
    ))
}

/// Posts the task `watch:<tip>` through `mcheck`, run in `repo` (the main checkout, so the journal is its status folder):
/// started for `owner` with `title`, then blocked with `reason`.
pub fn post(
    mcheck: &[String],
    repo: &Path,
    tip: &str,
    owner: &str,
    title: &str,
    reason: &str,
) -> Result<(), WatchError> {
    let task = format!("{WATCH_TASK}{}", short(tip));
    let call = |words: &[&str]| -> Cmd {
        exec::with(
            mcheck,
            words
                .iter()
                .map(|w| (*w).to_owned())
                .chain([WRITER.to_owned(), WATCH_WRITER.to_owned()]),
        )
    };
    exec::output(&call(&[START, &task, OWNER, owner, TITLE, &one_line(title)]), repo)?;
    exec::output(&call(&[BLOCK, &task, &one_line(reason)]), repo).map(drop)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::PathBuf;

    fn commit(n: usize) -> Commit {
        Commit {
            sha: format!("{n:0<40}"),
            author: "Ann".into(),
            subject: format!("subject {n}"),
        }
    }

    #[test]
    fn commits_are_listed_up_to_a_cap() {
        let few: Vec<Commit> = (1..=2).map(commit).collect();
        assert_eq!(
            commits_text(&few),
            "100000000000 Ann: subject 1; 200000000000 Ann: subject 2"
        );
        let many: Vec<Commit> = (1..=LISTED_COMMITS + 2).map(commit).collect();
        assert!(commits_text(&many).ends_with("; and 2 more"));
    }

    #[test]
    fn a_failure_reason_is_one_line_with_the_fails_the_log_and_the_commits() {
        let ran = Ran {
            passed: false,
            code: Some(1),
            fails: (1..=5).map(|n| format!("FAIL s{n}")).collect(),
        };
        let reason = failure_reason("a..b", &ran, &PathBuf::from("/l/x.log"), &[commit(1)]);
        assert!(!reason.contains('\n'));
        assert!(reason.contains("FAIL s1; FAIL s2; FAIL s3)"), "{reason}");
        assert!(!reason.contains("FAIL s4"));
        assert!(reason.contains("log /l/x.log"));
        assert!(reason.contains("Ann: subject 1"));
        let none = Ran {
            passed: false,
            code: None,
            fails: Vec::new(),
        };
        assert!(failure_reason("a..b", &none, Path::new("/l"), &[]).contains("no FAIL line, exit by signal"));
    }

    #[test]
    fn the_full_reason_says_nothing_ran() {
        let reason = full_reason("a..b", "a shared module", &[commit(1)]);
        assert!(reason.starts_with("the full suite would be needed on main a..b (a shared module)"));
    }
}
