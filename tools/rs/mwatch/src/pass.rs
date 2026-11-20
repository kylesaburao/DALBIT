//! One watcher pass (the crate docs' steps): the range since the last pass, its suites in the watcher's own worktree,
//! and a post when they fail or the full suite would be needed.

use std::path::PathBuf;

use crate::error::WatchError;
use crate::exec::{self, Cmd};
use crate::git::{Commit, Git};
use crate::plan::{self, Plan};
use crate::range::{self, Pick};
use crate::run::{self, OUTPUT_EXT, RUN_LOG_EXT};
use crate::{owner, post, short, state, tree};

/// Where a pass works and which commands it runs.
#[derive(Debug, Clone)]
pub struct Config {
    /// The main checkout: its git repository (fetched into) and where mcheck's journal is.
    pub repo: PathBuf,
    /// The watcher's own detached worktree.
    pub tree: PathBuf,
    /// The file holding the last sha checked (in the git common dir).
    pub state: PathBuf,
    /// The folder of the suites' logs.
    pub logs: PathBuf,
    /// which_suites, run in the worktree.
    pub which: Cmd,
    /// run_suites, run in the worktree.
    pub run: Cmd,
    /// The pool hold the suites run under: its words before run_suites.
    pub hold: Cmd,
    /// mcheck.
    pub mcheck: Cmd,
}

/// What a pass found.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Outcome {
    /// The state starts at this sha and nothing ran.
    Started(String),
    /// No new commits since this sha.
    Idle(String),
    /// Main moved back to this sha, an ancestor of the last one checked: nothing new.
    Rewound(String),
    /// The range reaches no suite.
    NoSuites(String),
    /// The range's suites passed.
    Passed(String),
    /// The range needs the full suite: nothing ran, and it was posted.
    FullNeeded(String),
    /// The range's suites failed, and it was posted for the owner.
    Failed {
        /// `<base>..<tip>`, short.
        range: String,
        /// The mcheck owner name.
        owner: String,
        /// The run's output.
        log: PathBuf,
    },
}

impl Outcome {
    /// The pass's one line; None for an idle pass.
    pub fn line(&self) -> Option<String> {
        Some(match self {
            Outcome::Idle(_) => return None,
            Outcome::Started(sha) => format!("started at {}", short(sha)),
            Outcome::Rewound(sha) => format!("main moved back to {}: nothing new", short(sha)),
            Outcome::NoSuites(range) => format!("{range}: no suites to run"),
            Outcome::Passed(range) => format!("{range}: passed"),
            Outcome::FullNeeded(range) => format!("{range}: the full suite would be needed; not run, posted"),
            Outcome::Failed { range, owner, log } => {
                format!("{range}: FAILED, posted for {owner} ({})", log.display())
            }
        })
    }
}

/// One pass.
pub fn pass(cfg: &Config) -> Result<Outcome, WatchError> {
    let git = Git::new(&cfg.repo);
    git.fetch()?;
    let tip = git.tip()?;
    let last = state::read(&cfg.state)?;
    let merge_base = match last.as_deref() {
        Some(last) if last != tip => git.merge_base(last, &tip)?,
        _ => None,
    };
    match range::pick(last.as_deref(), &tip, merge_base.as_deref()) {
        Pick::Start => {
            state::write(&cfg.state, &tip)?;
            Ok(Outcome::Started(tip))
        }
        Pick::Idle => Ok(Outcome::Idle(tip)),
        Pick::Rewound => {
            state::write(&cfg.state, &tip)?;
            Ok(Outcome::Rewound(tip))
        }
        Pick::Check { base } => check(cfg, &base, &tip),
    }
}

/// The range after `base` up to `tip`: its suites, and the post. The state moves to `tip` once the suites have run (or
/// were refused), before the post, so a post that fails doesn't rerun suites whose failure is now cached.
fn check(cfg: &Config, base: &str, tip: &str) -> Result<Outcome, WatchError> {
    let range = format!("{}..{}", short(base), short(tip));
    let commits = Git::new(&cfg.repo).commits(base, tip)?;
    if commits.is_empty() {
        state::write(&cfg.state, tip)?;
        return Ok(Outcome::NoSuites(range));
    }
    tree::sync(&cfg.repo, &cfg.tree, tip)?;
    let answer = exec::output(&exec::with(&cfg.which, [base.to_owned()]), &cfg.tree)?;
    match plan::read(&answer) {
        Plan::Bad(first) => Err(WatchError::UnreadablePlan(first)),
        Plan::None => {
            state::write(&cfg.state, tip)?;
            Ok(Outcome::NoSuites(range))
        }
        Plan::Full(why) => {
            state::write(&cfg.state, tip)?;
            let title = format!("main {range} needs the full suite");
            let reason = post::full_reason(&range, &why, &commits);
            post_for(cfg, tip, &commits, &title, &reason)?;
            Ok(Outcome::FullNeeded(range))
        }
        Plan::Only(names) => run_listed(cfg, &range, tip, &commits, &names),
    }
}

/// Runs the listed suites on the tip; a failure is posted.
fn run_listed(
    cfg: &Config,
    range: &str,
    tip: &str,
    commits: &[Commit],
    names: &[String],
) -> Result<Outcome, WatchError> {
    std::fs::create_dir_all(&cfg.logs).map_err(|e| WatchError::io(format!("creating {}", cfg.logs.display()), e))?;
    let log = cfg.logs.join(format!("{}.{OUTPUT_EXT}", short(tip)));
    let run_log = cfg.logs.join(format!("{}.{RUN_LOG_EXT}", short(tip)));
    let cmd =
        run::command(&cfg.hold, &cfg.run, names, &run_log).ok_or_else(|| WatchError::UnreadablePlan(String::new()))?;
    let ran = run::execute(&cmd, &cfg.tree, &log)?;
    state::write(&cfg.state, tip)?;
    if ran.passed {
        return Ok(Outcome::Passed(range.to_owned()));
    }
    let title = format!("main {range} fails after its push");
    let reason = post::failure_reason(range, &ran, &log, commits);
    let owner = post_for(cfg, tip, commits, &title, &reason)?;
    Ok(Outcome::Failed {
        range: range.to_owned(),
        owner,
        log,
    })
}

/// Posts for the author of the newest of `commits`: the owner's mcheck name.
fn post_for(cfg: &Config, tip: &str, commits: &[Commit], title: &str, reason: &str) -> Result<String, WatchError> {
    let owner = owner::name(commits.first().map_or("", |c| c.author.as_str()));
    post::post(&cfg.mcheck, &cfg.repo, tip, &owner, title, reason)?;
    Ok(owner)
}
