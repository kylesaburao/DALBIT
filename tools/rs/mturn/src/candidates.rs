//! `--candidates`: hints for a root's base, never a verdict. The root's last sums commits, then every line in the
//! handoff files that says a root is `live at <sha>`, read at the head ref through `git grep`.

use std::path::Path;

use crate::git;
use crate::roots::Root;

/// The number of sums commits listed.
const SUMS_COUNT: &str = "-5";
/// `git log`'s format: short sha, ISO author date, subject, tab separated.
const FORMAT: &str = "--format=%h%x09%ad%x09%s";
const DATE_ISO: &str = "--date=iso-strict";
/// The files that record what is live, as git pathspecs.
const LIVE_FILES: [&str; 3] = ["docs/DIRECTOR-HANDOFF.md", "docs/M1-HANDOFF.md", "docs/builders/*.md"];
/// The words before a live sha (case sensitive).
const LIVE_AT: &str = "live at ";
/// The lengths of an abbreviated and a full git sha.
const SHA_LENGTHS: std::ops::RangeInclusive<usize> = 7..=40;

/// Whether `line` says `live at <sha>`: the words, then a run of hex digits 7 to 40 long.
pub fn mentions_live_sha(line: &str) -> bool {
    line.match_indices(LIVE_AT).any(|(at, words)| {
        let rest = &line[at + words.len()..];
        let run = rest.chars().take_while(char::is_ascii_hexdigit).count();
        SHA_LENGTHS.contains(&run)
    })
}

/// The hint lines for `root` at `head`: a heading, the sums commits, then the `live at` lines as
/// `<file>:<line> <text>`.
pub fn lines(root: Root, head: &str, top: &Path) -> Result<Vec<String>, String> {
    let log = ["log", SUMS_COUNT, DATE_ISO, FORMAT, head, "--", root.sums];
    let text = git::run(top, &log).map_err(|reason| format!("cannot read {head}: {reason}"))?;
    let mut out = vec![format!(
        "candidates: the last sums commits of {} ({}); the base is the last sums commit",
        root.name, root.sums
    )];
    out.extend(
        text.lines()
            .map(|line| line.splitn(3, '\t').collect::<Vec<_>>().join(" ")),
    );
    out.extend(live_lines(head, top));
    Ok(out)
}

/// `git grep` at `head` for the files' `live at` lines. No match (git exits 1) gives none.
fn live_lines(head: &str, top: &Path) -> Vec<String> {
    let mut args = vec!["grep", "-n", "-F", "-I", LIVE_AT, head, "--"];
    args.extend(LIVE_FILES);
    let Ok(text) = git::run(top, &args) else {
        return Vec::new();
    };
    let prefix = format!("{head}:");
    text.lines()
        .filter_map(|row| row.strip_prefix(prefix.as_str()))
        .filter_map(|row| {
            let mut parts = row.splitn(3, ':');
            let (file, number, content) = (parts.next()?, parts.next()?, parts.next()?);
            mentions_live_sha(content).then(|| format!("{file}:{number} {}", content.trim()))
        })
        .collect()
}
