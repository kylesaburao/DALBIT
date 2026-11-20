//! The git calls a pass makes in one repository, and a pushed commit as the log shows it.

use std::path::Path;

use crate::error::WatchError;
use crate::exec::{self, Cmd};
use crate::{BRANCH, REMOTE, UPSTREAM};

/// The git program.
const GIT: &str = "git";
/// Separates a commit's fields in `git log`'s format.
const FIELD: char = '\u{1f}';
/// `git log`'s format: sha, author name, subject.
const LOG_FORMAT: &str = "--format=%H%x1f%an%x1f%s";
/// Turns off the repository's hooks for the commands that move a checkout.
pub const NO_HOOKS: [&str; 2] = ["-c", "core.hooksPath=/dev/null"];

/// One pushed commit.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Commit {
    /// The full sha.
    pub sha: String,
    /// The author's name.
    pub author: String,
    /// The subject line.
    pub subject: String,
}

/// Git in one folder.
pub struct Git<'a> {
    dir: &'a Path,
}

fn git_cmd(args: &[&str]) -> Cmd {
    std::iter::once(GIT)
        .chain(args.iter().copied())
        .map(str::to_owned)
        .collect()
}

impl<'a> Git<'a> {
    /// Git in `dir`.
    pub fn new(dir: &'a Path) -> Self {
        Self { dir }
    }

    /// `git <args>`: its trimmed stdout.
    pub fn run(&self, args: &[&str]) -> Result<String, WatchError> {
        exec::output(&git_cmd(args), self.dir).map(|s| s.trim().to_owned())
    }

    /// `git <args>`: its trimmed stdout when it exits 0, None when it exits non-zero (a query's "no").
    fn query(&self, args: &[&str]) -> Result<Option<String>, WatchError> {
        match self.run(args) {
            Ok(out) => Ok(Some(out)),
            Err(WatchError::Exited { .. }) => Ok(None),
            Err(other) => Err(other),
        }
    }

    /// Fetches main from the remote.
    pub fn fetch(&self) -> Result<(), WatchError> {
        self.run(&["fetch", "-q", REMOTE, BRANCH]).map(drop)
    }

    /// The sha of the remote-tracking main.
    pub fn tip(&self) -> Result<String, WatchError> {
        self.run(&["rev-parse", UPSTREAM])
    }

    /// The merge-base of `a` and `b`; None when they share none or git doesn't know one of them.
    pub fn merge_base(&self, a: &str, b: &str) -> Result<Option<String>, WatchError> {
        self.query(&["merge-base", a, b])
            .map(|out| out.filter(|sha| !sha.is_empty()))
    }

    /// The commits after `base` up to `tip`, newest first.
    pub fn commits(&self, base: &str, tip: &str) -> Result<Vec<Commit>, WatchError> {
        let range = format!("{base}..{tip}");
        self.run(&["log", LOG_FORMAT, &range]).map(|text| parse_commits(&text))
    }
}

/// The commits in `git log`'s [`LOG_FORMAT`] lines (a line that doesn't have its three fields is skipped).
pub fn parse_commits(text: &str) -> Vec<Commit> {
    text.lines()
        .filter_map(|line| {
            let mut fields = line.splitn(3, FIELD);
            Some(Commit {
                sha: fields.next()?.to_owned(),
                author: fields.next()?.to_owned(),
                subject: fields.next()?.to_owned(),
            })
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn commits_parse_from_the_log() {
        let text = "aaa\u{1f}Ann B\u{1f}club: split a suite\nbbb\u{1f}Cy\u{1f}x\u{1f}y\nbroken line\n";
        assert_eq!(
            parse_commits(text),
            vec![
                Commit {
                    sha: "aaa".into(),
                    author: "Ann B".into(),
                    subject: "club: split a suite".into()
                },
                Commit {
                    sha: "bbb".into(),
                    author: "Cy".into(),
                    subject: "x\u{1f}y".into()
                },
            ]
        );
    }
}
