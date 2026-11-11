//! The analyze step over the scope (Python's `analyze`): writes Rojo's sourcemap (holding one slot), then runs
//! luau-lsp on batches of the distinct targets (or each path alone with `--per-file`) on the worker threads, each
//! process holding one slot. A [`Memo`] (the cache) supplies the records it holds before the batches are planned,
//! so only the targets it misses are analyzed, and keeps each fresh record.

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Path, PathBuf};
use std::time::Duration;

use super::batch::{plan_batches, write_sentinels};
use super::{Analyzer, Target, target_of};
use crate::error::GateError;
use crate::proc::Outcome;
use crate::py::text::strip;
use crate::record::Analyzed;
use crate::temp::{TempDir, TempFile};
use crate::util::parallel;

/// Python's `SOURCEMAP_TOOL`.
pub const SOURCEMAP_TOOL: &str = "rojo";
/// Python's `SOURCEMAP_PROJECT`.
pub const SOURCEMAP_PROJECT: &str = "default.project.json";
/// Python's `SOURCEMAP_SUFFIX`.
pub const SOURCEMAP_SUFFIX: &str = ".json";
/// Python's `TOOL_TIMEOUT_S`: Rojo's, selene's and StyLua's one run.
pub const TOOL_TIMEOUT_S: u64 = 600;

/// How the analyze step runs: Python's `per_file`, `ANALYZE_WORKERS` and `ANALYZE_BATCHES`.
#[derive(Debug, Clone, Copy)]
pub struct Plan {
    /// Each path in its own luau-lsp process.
    pub per_file: bool,
    /// Worker threads (the pool's size).
    pub workers: usize,
    /// The most batches (the pool's size times `ANALYZE_BATCHES_PER_SLOT`).
    pub batches: usize,
}

/// Where analyze records are remembered between runs (the cache). Both calls take `&self`; an implementation keeps
/// its keys behind a lock.
pub trait Memo: Sync {
    /// Called once the sourcemap is written: the records held for `targets`, by absolute path.
    fn recall(&self, sourcemap: &Path, targets: &[Target]) -> BTreeMap<String, Analyzed>;
    /// Keeps a record just measured.
    fn keep(&self, target: &Target, record: &Analyzed);
}

/// No memory: every target is analyzed (`--full`, `--per-file`).
#[derive(Debug, Default, Clone, Copy)]
pub struct NoMemo;

impl Memo for NoMemo {
    fn recall(&self, _sourcemap: &Path, _targets: &[Target]) -> BTreeMap<String, Analyzed> {
        BTreeMap::new()
    }

    fn keep(&self, _target: &Target, _record: &Analyzed) {}
}

/// Writes Rojo's sourcemap of the project to `target`; prints the FAIL line and stops the run (exit 1) if Rojo fails
/// (Python's `write_sourcemap`).
fn write_sourcemap(an: &Analyzer, target: &Path) -> Result<(), GateError> {
    let cmd: Vec<String> = [SOURCEMAP_TOOL, "sourcemap", SOURCEMAP_PROJECT, "-o"]
        .iter()
        .map(|s| (*s).to_owned())
        .chain([target.display().to_string()])
        .collect();
    let _slot = an.slots.hold()?;
    match an.runner.run(&cmd, an.cwd, Duration::from_secs(TOOL_TIMEOUT_S))? {
        Outcome::TimedOut => Err(GateError::crash(format!("TimeoutExpired: {SOURCEMAP_TOOL} sourcemap"))),
        Outcome::Done(run) if run.code != 0 => {
            let text = if run.stderr.is_empty() {
                &run.stdout
            } else {
                &run.stderr
            };
            an.out.line(&format!(
                "FAIL sourcemap: {SOURCEMAP_TOOL} sourcemap {SOURCEMAP_PROJECT} exited {}: {}",
                run.code,
                strip(text)
            ));
            Err(GateError::Exit(1))
        }
        Outcome::Done(_) => Ok(()),
    }
}

/// `{path: analyze record}` for `paths` (Python's `analyze`).
pub fn analyze(
    an: &Analyzer,
    paths: &[String],
    plan: Plan,
    memo: &dyn Memo,
) -> Result<BTreeMap<String, Analyzed>, GateError> {
    let sourcemap = TempFile::new(SOURCEMAP_SUFFIX)?;
    let sentinel_dir = TempDir::new()?;
    write_sourcemap(an, sourcemap.path())?;
    let sm = sourcemap.path().display().to_string();
    if plan.per_file {
        let records = parallel(plan.workers, paths, |p| an.file(&target_of(an.repo, p), &sm));
        return paths.iter().zip(records).map(|(p, r)| Ok((p.clone(), r?))).collect();
    }
    let targets: BTreeMap<&String, Target> = paths.iter().map(|p| (p, target_of(an.repo, p))).collect();
    let distinct: Vec<Target> = targets.values().cloned().collect::<BTreeSet<_>>().into_iter().collect();
    let mut records = memo.recall(sourcemap.path(), &distinct);
    let misses: Vec<Target> = distinct
        .into_iter()
        .filter(|t| !records.contains_key(&t.absolute))
        .collect();
    let mut sizes = BTreeMap::new();
    for t in &misses {
        let len = fs::metadata(&t.absolute)
            .map_err(|e| GateError::io("stat", Path::new(&t.absolute), e))?
            .len();
        sizes.insert(t.absolute.clone(), len);
    }
    let batches = plan_batches(&misses, plan.batches, |t| sizes.get(&t.absolute).copied().unwrap_or(0));
    let longest = batches.iter().map(Vec::len).max().unwrap_or(0);
    let sentinels: Vec<String> = write_sentinels(sentinel_dir.path(), longest)?
        .iter()
        .map(|p: &PathBuf| p.display().to_string())
        .collect();
    let done = parallel(plan.workers, &batches, |batch| {
        let found = an.batch(batch, &sm, &sentinels)?;
        for target in batch {
            if let Some(record) = found.get(&target.absolute) {
                memo.keep(target, record);
            }
        }
        Ok::<_, GateError>(found)
    });
    for found in done {
        records.extend(found?);
    }
    targets
        .into_iter()
        .map(|(p, t)| {
            let record = records.get(&t.absolute).cloned();
            Ok((
                p.clone(),
                record.ok_or_else(|| GateError::crash(format!("KeyError: '{}'", t.absolute)))?,
            ))
        })
        .collect()
}
