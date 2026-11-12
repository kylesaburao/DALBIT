//! The branches block: one `git for-each-ref` for the local branches not on the upstream, then one
//! `git rev-list --left-right --count` per branch shown. Never a `git status` per worktree.

use std::path::Path;

use common::jobs::SHORT_SHA_LEN;

use super::git::{HEADS, Worktree, git};
use crate::model::{BranchRow, Branches};
use crate::select::{ROW_LIMIT, newest, window_start};

/// Separates the fields of a for-each-ref line (a ref name can't hold a tab).
const FIELD_SEPARATOR: char = '\t';
/// Between the upstream and the branch in a symmetric range.
const SYMMETRIC: &str = "...";
/// Branches that are never landed by design, so never listed: `progress`, the append-only check-in log mcheck
/// flushes to (brief 63 item 7).
pub const NEVER_LANDED: [&str; 1] = ["progress"];

/// One for-each-ref line: name, short sha and commit time.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RefLine {
    /// The branch's short name.
    pub name: String,
    /// Its tip's short sha.
    pub short: String,
    /// Its last commit's time, in unix seconds.
    pub committed: u64,
}

/// The for-each-ref format: name, short sha and commit time, tab-separated.
fn format_arg() -> String {
    format!("--format=%(refname:short)\t%(objectname:short={SHORT_SHA_LEN})\t%(committerdate:unix)")
}

/// The lines of for-each-ref's output; a line that doesn't parse is an error naming it.
pub fn parse_refs(text: &str) -> Result<Vec<RefLine>, String> {
    text.lines()
        .filter(|line| !line.is_empty())
        .map(|line| {
            let mut fields = line.split(FIELD_SEPARATOR);
            match (fields.next(), fields.next(), fields.next().map(str::parse::<u64>)) {
                (Some(name), Some(short), Some(Ok(committed))) => Ok(RefLine {
                    name: name.to_owned(),
                    short: short.to_owned(),
                    committed,
                }),
                _ => Err(format!("for-each-ref line {line:?} did not parse")),
            }
        })
        .collect()
}

/// The lines of branches that may land: every line but those of [`NEVER_LANDED`].
pub fn landable(lines: Vec<RefLine>) -> Vec<RefLine> {
    lines
        .into_iter()
        .filter(|line| !NEVER_LANDED.contains(&line.name.as_str()))
        .collect()
}

/// `git rev-list --left-right --count`'s `<left>\t<right>` as (ahead, behind) for `upstream...branch`.
pub fn parse_counts(text: &str) -> Result<(u64, u64), String> {
    let mut parts = text.split_whitespace().map(str::parse::<u64>);
    match (parts.next(), parts.next(), parts.next()) {
        (Some(Ok(behind)), Some(Ok(ahead)), None) => Ok((ahead, behind)),
        _ => Err(format!("rev-list counts {:?} did not parse", text.trim())),
    }
}

/// The branches of the repo at `dir` not on `upstream` (less [`NEVER_LANDED`]) whose last commit is within `hours` of `now`, newest first,
/// at most [`ROW_LIMIT`], with the worktree each is checked out in.
pub fn gather(dir: &Path, upstream: &str, worktrees: &[Worktree], now: u64, hours: u64) -> Result<Branches, String> {
    let no_merged = format!("--no-merged={upstream}");
    let text = git(
        dir,
        &[
            "for-each-ref",
            &no_merged,
            "--sort=-committerdate",
            &format_arg(),
            HEADS,
        ],
    )?;
    let (shown, more) = newest(
        landable(parse_refs(&text)?),
        |line| line.committed,
        window_start(now, hours),
        ROW_LIMIT,
    );
    let rows = shown
        .into_iter()
        .map(|line| {
            let range = format!("{upstream}{SYMMETRIC}{HEADS}{}", line.name);
            let counts =
                git(dir, &["rev-list", "--left-right", "--count", &range]).and_then(|text| parse_counts(&text));
            let worktree = worktrees
                .iter()
                .find(|worktree| worktree.branch.as_deref() == Some(line.name.as_str()))
                .map(|worktree| worktree.path.clone());
            BranchRow {
                name: line.name,
                short: line.short,
                committed: line.committed,
                counts,
                worktree,
            }
        })
        .collect();
    Ok(Branches { rows, more })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_refs_and_counts() {
        let refs = parse_refs("b4-62\tc40071b26\t1762900000\nx\ty\n").unwrap_err();
        assert!(refs.contains("\"x\\ty\""), "{refs}");
        let refs = parse_refs("b4-62\tc40071b26\t1762900000\n").unwrap();
        assert_eq!(refs[0].committed, 1_762_900_000);
        assert_eq!(parse_counts("3\t1\n"), Ok((1, 3)));
        assert!(parse_counts("3").is_err());
    }

    #[test]
    fn never_landed_branches_are_left_out() {
        let refs = parse_refs("b4-63\tabc\t1\nprogress\tdef\t2\nprogress-x\t123\t3\n").unwrap();
        let names: Vec<String> = landable(refs).into_iter().map(|line| line.name).collect();
        assert_eq!(names, ["b4-63", "progress-x"]);
    }
}
