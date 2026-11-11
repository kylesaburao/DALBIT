//! The analyze step's parts, ported from code_quality_test.py: the file luau-lsp analyzes for a path
//! (`analyze_target`), its command, one file alone (`analyze_file`) and one batch with its fallbacks
//! (`analyze_batch`). [`driver`] runs them over the scope with the cache.

pub mod attrib;
pub mod batch;
pub mod driver;

use std::collections::BTreeMap;
use std::path::{Component, Path, PathBuf};
use std::time::Duration;

pub use attrib::Target;
use attrib::single_record;
use batch::{batch_records, interleave};
use common::machine_lock::Pool;

use crate::error::GateError;
use crate::out::Out;
use crate::proc::{Outcome, Runner};
use crate::record::{ANALYZE_FAILED, Analyzed};

/// Python's `ANALYZE_TOOL`.
pub const ANALYZE_TOOL: &str = "luau-lsp";
/// Python's `ANALYZE_ARGS`.
pub const ANALYZE_ARGS: [&str; 2] = ["analyze", "--formatter=plain"];
/// Python's `ANALYZE_DEFS`, relative to the repo root.
pub const ANALYZE_DEFS: &str = "tools/luau/globalTypes.None.d.luau";
/// Python's `ANALYZE_DEFS_FLAG`.
pub const ANALYZE_DEFS_FLAG: &str = "--defs=";
/// Python's `ANALYZE_SOURCEMAP_FLAG`.
pub const ANALYZE_SOURCEMAP_FLAG: &str = "--sourcemap=";
/// Python's `ANALYZE_TIMEOUT_S`: per file; a batch gets this times its file count.
pub const ANALYZE_TIMEOUT_S: u64 = 120;
/// Python's `ANALYZE_BATCHES_PER_SLOT`.
pub const ANALYZE_BATCHES_PER_SLOT: usize = 4;
/// Python's `BATCH_FALLBACK`.
pub const BATCH_FALLBACK: &str = "NOTE analyze batch of {count} files from {first} analyzed file by file: {why}";
/// Python's `BATCH_TIMED_OUT`.
pub const BATCH_TIMED_OUT: &str = "the batch timed out after {seconds} s";
/// Python's `BATCH_RUN_FAILED`.
pub const BATCH_RUN_FAILED: &str = "the luau-lsp run failed ({why})";

/// Holds one slot of the machine pool while a heavy process runs (Python's `slots.slot()`).
pub trait Slots: Sync {
    /// A slot, held until the returned guard drops.
    fn hold(&self) -> Result<Box<dyn Send + '_>, GateError>;
}

impl Slots for Pool {
    fn hold(&self) -> Result<Box<dyn Send + '_>, GateError> {
        let guard = self
            .slot()
            .map_err(|e| GateError::io("take a slot of", self.path(), e))?;
        Ok(Box::new(guard))
    }
}

/// Every slot free at once (Python's `SelfTestSlots`), for the self-test and tests.
#[derive(Debug, Default, Clone, Copy)]
pub struct FreeSlots;

impl Slots for FreeSlots {
    fn hold(&self) -> Result<Box<dyn Send + '_>, GateError> {
        Ok(Box::new(()))
    }
}

/// Python's `os.path.normpath` of an absolute path: `.` dropped, `..` taken back lexically.
pub fn normalize(path: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for part in path.components() {
        match part {
            Component::CurDir => {}
            Component::ParentDir => {
                if !out.pop() {
                    out.push(part);
                }
            }
            other => out.push(other),
        }
    }
    out
}

/// Python's `os.path.relpath(path, start)` for two absolute paths.
pub fn relpath(path: &Path, start: &Path) -> String {
    let (path, start) = (normalize(path), normalize(start));
    let path: Vec<Component> = path.components().collect();
    let start: Vec<Component> = start.components().collect();
    let common = path.iter().zip(&start).take_while(|(a, b)| a == b).count();
    let mut parts: Vec<String> = vec!["..".to_owned(); start.len() - common];
    parts.extend(
        path[common..]
            .iter()
            .map(|c| c.as_os_str().to_string_lossy().into_owned()),
    );
    if parts.is_empty() {
        ".".to_owned()
    } else {
        parts.join("/")
    }
}

/// The file luau-lsp analyzes for `path` (Python's `analyze_target`): a symlinked mirror (`real` differs from
/// `absolute`) is analyzed as its real file; the result is still charged to the mirror's own entry.
pub fn analyze_target(path: &str, absolute: &str, real: &str, repo: &str) -> Target {
    if real == absolute {
        return Target {
            path: path.to_owned(),
            absolute: absolute.to_owned(),
        };
    }
    Target {
        path: relpath(Path::new(real), Path::new(repo)),
        absolute: real.to_owned(),
    }
}

/// [`analyze_target`] for a repo-relative path in the working tree (Python's `target_of`). A dangling link keeps its
/// own path (Python's `realpath` gives the link's resolution without checking it exists).
pub fn target_of(repo: &Path, path: &str) -> Target {
    let absolute = normalize(&repo.join(path));
    let is_link = std::fs::symlink_metadata(&absolute).is_ok_and(|m| m.file_type().is_symlink());
    let real = if is_link {
        std::fs::canonicalize(&absolute).unwrap_or_else(|_| absolute.clone())
    } else {
        absolute.clone()
    };
    let text = |p: &Path| p.to_string_lossy().into_owned();
    analyze_target(path, &text(&absolute), &text(&real), &text(repo))
}

/// What the analyze step runs with.
pub struct Analyzer<'a> {
    /// The repo root, where the definitions file is.
    pub repo: &'a Path,
    /// luau-lsp's working directory (the repo root in a run; the caller's folder in the self-test, as Python's).
    pub cwd: &'a Path,
    /// Runs luau-lsp.
    pub runner: &'a dyn Runner,
    /// The machine pool.
    pub slots: &'a dyn Slots,
    /// Where NOTE lines go.
    pub out: &'a Out,
}

impl Analyzer<'_> {
    /// Python's `analyze_command`.
    pub fn command(&self, sourcemap: &str, files: &[String]) -> Vec<String> {
        let defs = self.repo.join(ANALYZE_DEFS);
        let mut cmd = vec![ANALYZE_TOOL.to_owned()];
        cmd.extend(ANALYZE_ARGS.iter().map(|a| (*a).to_owned()));
        cmd.push(format!("{ANALYZE_DEFS_FLAG}{}", defs.display()));
        cmd.push(format!("{ANALYZE_SOURCEMAP_FLAG}{sourcemap}"));
        cmd.extend(files.iter().cloned());
        cmd
    }

    /// One luau-lsp process on one file, holding one slot (Python's `analyze_file`).
    pub fn file(&self, target: &Target, sourcemap: &str) -> Result<Analyzed, GateError> {
        let cmd = self.command(sourcemap, std::slice::from_ref(&target.absolute));
        let outcome = {
            let _slot = self.slots.hold()?;
            self.runner
                .run(&cmd, self.cwd, Duration::from_secs(ANALYZE_TIMEOUT_S))?
        };
        Ok(match outcome {
            Outcome::TimedOut => Analyzed::TimedOut,
            Outcome::Done(run) => single_record(&run, target),
        })
    }

    /// One luau-lsp process over a batch, each file charged from its own block; a batch that times out, fails or
    /// can't be split says so and analyzes each file alone (Python's `analyze_batch`).
    pub fn batch(
        &self,
        targets: &[Target],
        sourcemap: &str,
        sentinels: &[String],
    ) -> Result<BTreeMap<String, Analyzed>, GateError> {
        let files: Vec<String> = targets.iter().map(|t| t.absolute.clone()).collect();
        let cmd = self.command(sourcemap, &interleave(&files, sentinels));
        let timeout = ANALYZE_TIMEOUT_S * targets.len() as u64;
        let outcome = {
            let _slot = self.slots.hold()?;
            self.runner.run(&cmd, self.cwd, Duration::from_secs(timeout))?
        };
        let why = match outcome {
            Outcome::TimedOut => BATCH_TIMED_OUT.replace("{seconds}", &timeout.to_string()),
            Outcome::Done(run) => match attrib::run_failure(&run) {
                Some(failed) => BATCH_RUN_FAILED.replace("{why}", &failed),
                None => match batch_records(&run.stdout, &run.stderr, targets) {
                    Ok(records) => return Ok(records),
                    Err(why) => why.to_owned(),
                },
            },
        };
        let first = targets.first().map(|t| t.path.as_str()).unwrap_or_default();
        let note = crate::fill(
            BATCH_FALLBACK,
            &[("count", &targets.len().to_string()), ("why", &why), ("first", first)],
        );
        self.out.line(&note);
        targets
            .iter()
            .map(|t| Ok((t.absolute.clone(), self.file(t, sourcemap)?)))
            .collect()
    }
}

/// True when an analyze record is a failed run (Python's `is_failed` on the record's text).
pub fn is_failed_text(text: &str) -> bool {
    text.starts_with(ANALYZE_FAILED)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn relpath_like_python() {
        assert_eq!(
            relpath(Path::new("/repo/studio/a/M.luau"), Path::new("/repo")),
            "studio/a/M.luau"
        );
        assert_eq!(relpath(Path::new("/x/y"), Path::new("/repo/z")), "../../x/y");
        assert_eq!(relpath(Path::new("/repo"), Path::new("/repo")), ".");
    }
}
