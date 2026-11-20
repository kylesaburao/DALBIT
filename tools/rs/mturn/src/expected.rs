//! `expected`: the commits to `studio/build` and `studio/context` on a head since a root's last live build, which a
//! rebuild's expected diff lists (docs/ops/rules.md "Build code on main isn't live until its root is rebuilt"), and the
//! folders that vanish between the commit MOONLIGHT's serve has now and the head, which Rojo trips on.
//!
//! [`expected`] is the library call; [`run`] is the command's report over it.

use std::path::Path;

use crate::rojo;
use crate::roots::{self, BUILD_FOLDERS};
use crate::{candidates, git};

/// The words that begin a failure line.
const FAIL: &str = "FAIL";
/// The words that begin the last line of a run.
const PASS: &str = "PASS";
/// The check's name on the last line.
const ROJO: &str = "rojo";
/// The word that heads a vanishing folder's line.
const VANISHES: &str = "VANISHES";
/// Starts each commit in `git log`'s output.
const RECORD: char = '\x1e';
/// `git log`'s format: a record mark, then short sha, ISO author date, author and subject, tab separated.
const FORMAT: &str = "--format=%x1e%h%x09%ad%x09%an%x09%s";
const DATE_ISO: &str = "--date=iso-strict";
/// Git prints paths as written, not quoted.
const NO_QUOTE: [&str; 2] = ["-c", "core.quotepath=off"];

/// One commit in the range.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Commit {
    /// The abbreviated sha.
    pub sha: String,
    /// The author date, ISO 8601.
    pub date: String,
    /// The author's name.
    pub author: String,
    /// The first line of the message.
    pub subject: String,
    /// The files the commit changed under `studio/build` and `studio/context`.
    pub files: Vec<String>,
}

/// A rebuild's expected diff.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Expected {
    /// The commits in `base..head` touching the build folders, oldest first.
    pub commits: Vec<Commit>,
    /// The served commit the rojo check starts from, abbreviated.
    pub served: String,
    /// Every directory that exists at the served commit and not at `head`, sorted (docs/ops/rojo.md "Rojo quirks").
    pub vanishing: Vec<String>,
}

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

/// The expected diff of `root`'s rebuild from `base` to `head`, in the repository `repo` is in, with the rojo check
/// over `served..head` (`served` is [`rojo::served_head`] unless the caller names another). The error is the text of
/// a FAIL line.
pub fn expected(root: &str, base: &str, head: &str, served: &str, repo: &Path) -> Result<Expected, String> {
    let found =
        roots::find(root).ok_or_else(|| format!("unknown root {root}: the known roots are {}", roots::names()))?;
    let top = toplevel(repo)?;
    let top = Path::new(&top);
    let resolved = resolve(top, base).ok_or_else(|| {
        format!(
            "unknown base {base} for {}: not a commit in this repository",
            found.name
        )
    })?;
    if !git::succeeds(top, &["merge-base", "--is-ancestor", &resolved, head]) {
        return Err(format!(
            "unreachable base {base} for {}: not an ancestor of {head}",
            found.name
        ));
    }
    let range = format!("{resolved}..{head}");
    let mut args = [
        NO_QUOTE.as_slice(),
        &["log", "--reverse", "--name-only", DATE_ISO, FORMAT, &range, "--"],
    ]
    .concat();
    args.extend(BUILD_FOLDERS);
    let text = git::run(top, &args).map_err(|reason| format!("cannot list {range}: {reason}"))?;
    let served = rojo::resolve_served(top, served).map_err(|reason| unreadable(&reason))?;
    let vanishing = rojo::between(top, &served, head)?;
    let short = git::run(top, &["rev-parse", "--short", &served])?;
    Ok(Expected {
        served: short.trim().to_owned(),
        commits: text
            .split(RECORD)
            .filter(|chunk| !chunk.is_empty())
            .filter_map(commit)
            .collect(),
        vanishing,
    })
}

/// The text of the FAIL line for a served commit that can't be read.
fn unreadable(reason: &str) -> String {
    format!("{ROJO}: MOONLIGHT's served HEAD can't be read ({reason})")
}

fn toplevel(repo: &Path) -> Result<String, String> {
    git::toplevel(repo).map_err(|reason| format!("not in a git repository: {reason}"))
}

/// The commit `base` names, or none; a base that starts with a dash would read as a git option.
fn resolve(top: &Path, base: &str) -> Option<String> {
    if base.starts_with('-') {
        return None;
    }
    git::run(
        top,
        &["rev-parse", "--verify", "--quiet", &format!("{base}^{{commit}}")],
    )
    .ok()
    .map(|out| out.trim().to_owned())
}

/// One record of the log: the header line, then a blank line and the file names.
fn commit(chunk: &str) -> Option<Commit> {
    let mut lines = chunk.lines();
    let mut fields = lines.next()?.splitn(4, '\t');
    let sha = fields.next()?.to_owned();
    let date = fields.next()?.to_owned();
    let author = fields.next()?.to_owned();
    let subject = fields.next()?.to_owned();
    let files = lines.filter(|line| !line.is_empty()).map(str::to_owned).collect();
    Some(Commit {
        sha,
        date,
        author,
        subject,
        files,
    })
}

/// The report lines for an expected diff.
fn render(root: &str, base: &str, head: &str, diff: &Expected) -> Report {
    let mut lines = vec![format!("expected {root} {base}..{head} {} commits", diff.commits.len())];
    for commit in &diff.commits {
        lines.push(format!(
            "{} {} {} {} | {}",
            commit.sha,
            commit.date,
            commit.author,
            commit.subject,
            commit.files.join(",")
        ));
    }
    lines.push(format!(
        "{ROJO} {}..{head} {} vanishing folders",
        diff.served,
        diff.vanishing.len()
    ));
    lines.extend(diff.vanishing.iter().map(|dir| format!("  {VANISHES} {dir}")));
    let ok = diff.vanishing.is_empty();
    lines.push(format!("{} {ROJO}", if ok { PASS } else { FAIL }));
    Report { lines, ok }
}

/// The report for `root`: the list since `base`, or the hints when `candidates`; the rojo check starts at `served`
/// (MOONLIGHT's served HEAD when none).
pub fn run(
    root: &str,
    base: Option<&str>,
    candidates: bool,
    head: &str,
    served: Option<&str>,
    repo: Option<&Path>,
) -> Report {
    let repo = repo.unwrap_or_else(|| Path::new("."));
    if candidates {
        let Some(found) = roots::find(root) else {
            return Report::fail(format!("unknown root {root}: the known roots are {}", roots::names()));
        };
        let result = toplevel(repo).and_then(|top| candidates::lines(found, head, Path::new(&top)));
        return match result {
            Ok(lines) => Report { lines, ok: true },
            Err(reason) => Report::fail(reason),
        };
    }
    let Some(base) = base else {
        return match roots::find(root) {
            Some(found) => Report::fail(format!(
                "no base for {}: pass --base (or --candidates for hints)",
                found.name
            )),
            None => Report::fail(format!("unknown root {root}: the known roots are {}", roots::names())),
        };
    };
    let served = match served {
        Some(named) => named.to_owned(),
        None => match toplevel(repo).and_then(|top| rojo::served_head(Path::new(&top))) {
            Ok(sha) => sha,
            Err(reason) => return Report::fail(unreadable(&reason)),
        },
    };
    match expected(root, base, head, &served, repo) {
        Ok(diff) => render(root, base, head, &diff),
        Err(reason) => Report::fail(reason),
    }
}
