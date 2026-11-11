//! The lock lines a queued run prints, read back from its log: [`lock_line`] matches a line against the waiting
//! templates ([`LOCK_WAITING`], [`FULL_SUITE_WAITING`], [`MULTI_WAITING`]; each by its text before its first field)
//! and the taken lines ([`LOCK_TAKEN`], [`FULL_SUITE_TAKEN`]).

use super::{FULL_SUITE_TAKEN, FULL_SUITE_WAITING, LOCK_TAKEN, LOCK_WAITING, MULTI_WAITING};
use crate::template::literal_prefix;

/// Which lock a lock line is about.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Lock {
    /// A slot of the machine pool ([`LOCK_WAITING`], [`LOCK_TAKEN`]).
    Machine,
    /// The one full-suite lock ([`FULL_SUITE_WAITING`], [`FULL_SUITE_TAKEN`]).
    FullSuite,
    /// The multi-slot lock ([`MULTI_WAITING`]). It has no taken line: a multi-slot taker holds its slots after
    /// [`LOCK_TAKEN`] when it waited for them, or with no further line when they were free.
    Multi,
}

/// A lock line, parsed.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum LockLine {
    /// The run started waiting for the lock.
    Waiting(Lock),
    /// The run holds the lock after waiting.
    Taken(Lock),
}

/// The waiting templates, each with its lock.
const WAITING: [(&str, Lock); 3] = [
    (LOCK_WAITING, Lock::Machine),
    (FULL_SUITE_WAITING, Lock::FullSuite),
    (MULTI_WAITING, Lock::Multi),
];
/// The taken lines, each with its lock.
const TAKEN: [(&str, Lock); 2] = [(LOCK_TAKEN, Lock::Machine), (FULL_SUITE_TAKEN, Lock::FullSuite)];

/// The lock line `line` is (a log line without its newline), or `None` for any other line.
pub fn lock_line(line: &str) -> Option<LockLine> {
    let waiting = WAITING
        .into_iter()
        .find(|(template, _)| line.starts_with(literal_prefix(template)))
        .map(|(_, lock)| LockLine::Waiting(lock));
    waiting.or_else(|| {
        TAKEN
            .into_iter()
            .find(|(taken, _)| line == *taken)
            .map(|(_, lock)| LockLine::Taken(lock))
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::template::fill;

    #[test]
    fn matches_each_template() {
        let machine = fill(
            LOCK_WAITING,
            &[("path", "/p"), ("free", "0"), ("size", "2"), ("holders", "x")],
        );
        let full = fill(FULL_SUITE_WAITING, &[("path", "/p"), ("holder", "x")]);
        let multi = fill(MULTI_WAITING, &[("path", "/p"), ("holder", "x")]);
        assert_eq!(lock_line(&machine), Some(LockLine::Waiting(Lock::Machine)));
        assert_eq!(lock_line(&full), Some(LockLine::Waiting(Lock::FullSuite)));
        assert_eq!(lock_line(&multi), Some(LockLine::Waiting(Lock::Multi)));
        assert_eq!(lock_line(LOCK_TAKEN), Some(LockLine::Taken(Lock::Machine)));
        assert_eq!(lock_line(FULL_SUITE_TAKEN), Some(LockLine::Taken(Lock::FullSuite)));
    }

    #[test]
    fn other_lines_are_not_lock_lines() {
        let machine = fill(
            LOCK_WAITING,
            &[("path", "/p"), ("free", "0"), ("size", "2"), ("holders", "x")],
        );
        for line in [
            format!("note: {machine}"),
            format!("{LOCK_TAKEN} late"),
            "working".to_owned(),
        ] {
            assert_eq!(lock_line(&line), None, "{line}");
        }
    }
}
