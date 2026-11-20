//! selene and StyLua over the scope (the part of Python's `measure` that runs them): one selene run, then one StyLua
//! run, over the files a [`LintMemo`] (the cache) doesn't hold. Both are per-file tools: a file's counts depend only
//! on its own text, its path and the tools' configs, so held counts stand for a run over that file.

pub mod selene;
pub mod stylua;

use std::collections::BTreeMap;
use std::path::Path;

use crate::error::GateError;
use crate::proc::Runner;

/// The threads each lint tool runs with, as the `--num-threads` value. Both tools default to one thread per core, and
/// a gate run lints the whole scope in one call, so each tool's memory grows with the core count. Measured on one tree
/// (2026-11-20): StyLua's peak memory fell from 6.39 GB to 1.81 GB and selene's from 2.82 GB to 1.09 GB at
/// 4 threads, with the sorted output identical.
pub const LINT_THREADS: &str = "4";

/// A file's lint counts: selene's errors and warnings, StyLua's hunks.
pub type LintCounts = [u64; 3];

/// Where lint counts are remembered between runs.
pub trait LintMemo: Sync {
    /// The counts held for `paths`.
    fn recall(&self, paths: &[String]) -> BTreeMap<String, LintCounts>;
    /// Keeps a file's counts from a clean run.
    fn keep(&self, path: &str, counts: LintCounts);
}

/// No memory: every file is linted.
#[derive(Debug, Default, Clone, Copy)]
pub struct NoLintMemo;

impl LintMemo for NoLintMemo {
    fn recall(&self, _paths: &[String]) -> BTreeMap<String, LintCounts> {
        BTreeMap::new()
    }

    fn keep(&self, _path: &str, _counts: LintCounts) {}
}

/// The lint step's results (Python's `linted`, `formatted`, `unparsed` and `tool_errors`).
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct Linted {
    /// Each path's counts.
    pub counts: BTreeMap<String, LintCounts>,
    /// `{path: why it doesn't parse}`, StyLua's message over selene's for the same path.
    pub unparsed: BTreeMap<String, String>,
    /// The tools' other errors as `<tool> <error>`, selene's first.
    pub tool_errors: Vec<String>,
}

/// selene then StyLua over the paths `memo` misses; held counts for the rest. Counts are kept only from runs with
/// no failure, for files that parse.
pub fn lint(runner: &dyn Runner, repo: &Path, paths: &[String], memo: &dyn LintMemo) -> Result<Linted, GateError> {
    let mut linted = Linted {
        counts: memo.recall(paths),
        ..Linted::default()
    };
    let dirty: Vec<String> = paths
        .iter()
        .filter(|p| !linted.counts.contains_key(*p))
        .cloned()
        .collect();
    if dirty.is_empty() {
        return Ok(linted);
    }
    let sel = selene::selene(runner, repo, &dirty)?;
    let sty = stylua::stylua(runner, repo, &dirty)?;
    linted.unparsed = sel.unparsed.clone();
    linted.unparsed.extend(sty.unparsed.clone());
    linted.tool_errors = sel
        .failures
        .iter()
        .map(|e| format!("{} {e}", selene::SELENE_TOOL))
        .collect();
    linted
        .tool_errors
        .extend(sty.errors.iter().map(|e| format!("{} {e}", stylua::STYLUA_TOOL)));
    let clean = sel.failures.is_empty() && sty.errors.is_empty();
    for path in &dirty {
        let [errors, warnings] = sel.counts.get(path).copied().unwrap_or_default();
        let counts = [errors, warnings, sty.hunks.get(path).copied().unwrap_or_default()];
        if clean && !linted.unparsed.contains_key(path) {
            memo.keep(path, counts);
        }
        linted.counts.insert(path.clone(), counts);
    }
    Ok(linted)
}
