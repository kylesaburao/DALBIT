//! One watcher pass (the crate docs' steps): the range since the last pass, its suites in the watcher's own worktree,
//! and a check-in naming the owners when they fail.

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use crate::owners::{self, Landing};
use crate::plan::{self, Plan};
use crate::{UPSTREAM, WATCH_TASK, WATCH_WRITER};

/// Where a pass works and which commands it runs (the binary's are under [`crate::WATCH_DIR`] and in the worktree).
#[derive(Debug, Clone)]
pub struct Config {
    /// The main checkout: its git repository and its mcheck journals.
    pub repo: PathBuf,
    /// The watcher's own detached worktree.
    pub tree: PathBuf,
    /// The file holding the last sha checked.
    pub state: PathBuf,
    /// The folder of the suites' logs.
    pub logs: PathBuf,
    /// which_suites, run in the worktree.
    pub which: Vec<String>,
    /// run_suites, run in the worktree.
    pub run: Vec<String>,
    /// The pool hold the suites run under (its words before the command).
    pub hold: Vec<String>,
    /// mcheck.
    pub mcheck: Vec<String>,
}

/// The journals' folder in the main checkout.
pub const JOURNALS: &str = "status/journal";
/// A journal's extension.
const JOURNAL_EXT: &str = "jsonl";
/// The sha length the check-in's task and lines show.
const SHORT: usize = 12;
/// The failure lines a check-in quotes.
const QUOTED_FAILS: usize = 3;
/// Starts a suite's failure line in run_suites' output.
const FAIL: &str = "FAIL";
/// Names the owner when no landing in the range has one.
const UNKNOWN_OWNER: &str = "unknown";

/// What a pass found.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Outcome {
    /// The first pass: the state starts at this sha.
    Started(String),
    /// No new commits since this sha.
    Idle(String),
    /// The range reaches no suite.
    NoSuites(String),
    /// The range's suites passed.
    Passed(String),
    /// The range's suites failed: the range, the owners and the log.
    Failed {
        /// `<from>..<to>`, short.
        range: String,
        /// The landings in the range.
        owners: Vec<Landing>,
        /// The run's output.
        log: PathBuf,
    },
}

impl Outcome {
    /// The pass's one line.
    pub fn line(&self) -> String {
        match self {
            Outcome::Started(sha) => format!("started at {sha}"),
            Outcome::Idle(sha) => format!("idle at {sha}"),
            Outcome::NoSuites(range) => format!("{range}: no suites to run"),
            Outcome::Passed(range) => format!("{range}: passed"),
            Outcome::Failed { range, owners, log } => {
                format!("{range}: FAILED, owners {} ({})", owner_names(owners), log.display())
            }
        }
    }
}

fn short(sha: &str) -> &str {
    &sha[..sha.len().min(SHORT)]
}

fn owner_names(owners: &[Landing]) -> String {
    if owners.is_empty() {
        return UNKNOWN_OWNER.to_owned();
    }
    let mut names: Vec<String> = owners
        .iter()
        .map(|l| match &l.branch {
            Some(branch) => format!("{} ({branch})", l.owner),
            None => l.owner.clone(),
        })
        .collect();
    names.dedup();
    names.join(", ")
}

/// Runs `cmd` in `dir`: its stdout, or a one-line reason.
fn output(cmd: &[String], dir: &Path) -> Result<String, String> {
    let (program, args) = cmd.split_first().ok_or("an empty command")?;
    let out = Command::new(program)
        .args(args)
        .current_dir(dir)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("{program} didn't start: {e}"))?;
    if !out.status.success() {
        return Err(format!(
            "`{}` exited {}: {}",
            cmd.join(" "),
            out.status.code().unwrap_or(-1),
            String::from_utf8_lossy(&out.stderr).trim()
        ));
    }
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}

fn git(dir: &Path, args: &[&str]) -> Result<String, String> {
    let cmd: Vec<String> = ["git"].iter().chain(args).map(|s| (*s).to_owned()).collect();
    output(&cmd, dir).map(|s| s.trim().to_owned())
}

/// The worktree at `sha`: added on the first use, else moved.
fn move_tree(cfg: &Config, sha: &str) -> Result<(), String> {
    if cfg.tree.exists() {
        git(
            &cfg.tree,
            &["-c", "core.hooksPath=/dev/null", "checkout", "-q", "--detach", sha],
        )?;
    } else {
        let tree = cfg.tree.display().to_string();
        git(
            &cfg.repo,
            &[
                "-c",
                "core.hooksPath=/dev/null",
                "worktree",
                "add",
                "-q",
                "--detach",
                &tree,
                sha,
            ],
        )?;
    }
    Ok(())
}

/// Every line of the journals in the main checkout.
fn journal_lines(repo: &Path) -> Vec<String> {
    let Ok(entries) = fs::read_dir(repo.join(JOURNALS)) else {
        return Vec::new();
    };
    let mut lines = Vec::new();
    for entry in entries.flatten() {
        let path = entry.path();
        if path.extension().is_some_and(|e| e == JOURNAL_EXT)
            && let Ok(text) = fs::read_to_string(&path)
        {
            lines.extend(text.lines().map(str::to_owned));
        }
    }
    lines
}

/// One pass.
pub fn pass(cfg: &Config) -> Result<Outcome, String> {
    git(&cfg.repo, &["fetch", "-q", "origin"])?;
    let now = git(&cfg.repo, &["rev-parse", UPSTREAM])?;
    let last = fs::read_to_string(&cfg.state).ok().map(|s| s.trim().to_owned());
    let record = |sha: &str| fs::write(&cfg.state, format!("{sha}\n")).map_err(|e| format!("the state file: {e}"));
    let Some(last) = last.filter(|s| !s.is_empty()) else {
        record(&now)?;
        return Ok(Outcome::Started(now));
    };
    if last == now {
        return Ok(Outcome::Idle(now));
    }
    let range = format!("{}..{}", short(&last), short(&now));
    let outcome = run_range(cfg, &last, &now, &range)?;
    record(&now)?;
    Ok(outcome)
}

/// The range's suites, and the check-in when they fail.
fn run_range(cfg: &Config, last: &str, now: &str, range: &str) -> Result<Outcome, String> {
    let files = git(&cfg.repo, &["diff", "--name-only", last, now])?;
    let files: Vec<String> = files.lines().map(str::to_owned).collect();
    if files.is_empty() {
        return Ok(Outcome::NoSuites(range.to_owned()));
    }
    move_tree(cfg, now)?;
    let mut which = cfg.which.clone();
    which.push("--files".to_owned());
    which.extend(files);
    let picked = plan::read(&output(&which, &cfg.tree)?);
    match &picked {
        Plan::None => return Ok(Outcome::NoSuites(range.to_owned())),
        Plan::Bad(first) => return Err(format!("which_suites printed an unexpected first line: {first}")),
        Plan::Only(_) | Plan::Full(_) => {}
    }
    fs::create_dir_all(&cfg.logs).map_err(|e| format!("the logs folder: {e}"))?;
    let log = cfg.logs.join(format!("{}.log", short(now)));
    let mut cmd = cfg.hold.clone();
    cmd.extend(cfg.run.iter().cloned());
    cmd.extend(picked.args());
    cmd.extend(["--known-red".to_owned(), "--log".to_owned(), log.display().to_string()]);
    let (program, args) = cmd.split_first().ok_or("an empty run command")?;
    let ran = Command::new(program)
        .args(args)
        .current_dir(&cfg.tree)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| format!("{program} didn't start: {e}"))?;
    if ran.status.success() {
        return Ok(Outcome::Passed(range.to_owned()));
    }
    let printed = String::from_utf8_lossy(&ran.stdout).into_owned();
    let fails: Vec<&str> = printed
        .lines()
        .filter(|l| l.starts_with(FAIL))
        .take(QUOTED_FAILS)
        .collect();
    let shas: Vec<String> = git(&cfg.repo, &["rev-list", &format!("{last}..{now}")])?
        .lines()
        .map(str::to_owned)
        .collect();
    let journal = journal_lines(&cfg.repo);
    let owners = owners::in_range(&owners::landings(journal.iter().map(String::as_str)), &shas);
    check_in(cfg, now, range, &owners, &fails, &log)?;
    Ok(Outcome::Failed {
        range: range.to_owned(),
        owners,
        log,
    })
}

/// The failure's check-in: one task under [`WATCH_WRITER`], owned by the range's first owner, blocked on the fix.
fn check_in(
    cfg: &Config,
    now: &str,
    range: &str,
    owners: &[Landing],
    fails: &[&str],
    log: &Path,
) -> Result<(), String> {
    let task = format!("{WATCH_TASK}{}", short(now));
    let owner = owners.first().map_or(UNKNOWN_OWNER, |l| l.owner.as_str()).to_owned();
    let names = owner_names(owners);
    let title = format!("main {range} fails after landing: {names}");
    let reason = format!(
        "suites failed on main {range} ({}); owners {names}: fix forward; log {}",
        if fails.is_empty() {
            "no FAIL line".to_owned()
        } else {
            fails.join("; ")
        },
        log.display()
    );
    let mut start = cfg.mcheck.clone();
    start.extend([
        "start".into(),
        task.clone(),
        "--owner".into(),
        owner,
        "--title".into(),
        title,
    ]);
    start.extend(["--writer".into(), WATCH_WRITER.into()]);
    output(&start, &cfg.repo)?;
    let mut block = cfg.mcheck.clone();
    block.extend(["block".into(), task, reason, "--writer".into(), WATCH_WRITER.into()]);
    output(&block, &cfg.repo)?;
    Ok(())
}
