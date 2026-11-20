//! A gate run: `in_scope`, `measure`, `run` (the ratchet against the base commit, measured in a worktree of it) and
//! `dump_analyze`. Each returns the exit code; a [`GateError`] is where the Python stops with a traceback.

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::time::Duration;

use common::machine_lock::Pool;

use crate::analyze::driver::{self, Memo, NoMemo, Plan, SOURCEMAP_TOOL};
use crate::analyze::{ANALYZE_BATCHES_PER_SLOT, ANALYZE_TOOL, Analyzer};
use crate::counts::{count_any_casts_in, count_literals_in, is_strict};
use crate::error::GateError;
use crate::exceptions;
use crate::lex::tokens;
use crate::lint::selene::SELENE_TOOL;
use crate::lint::stylua::STYLUA_TOOL;
use crate::lint::{LintMemo, NoLintMemo, lint};
use crate::out::Out;
use crate::proc::{Outcome, Runner, which};
use crate::py::json::{Value, dumps_indented_sorted};
use crate::ratchet;
use crate::record::{ANALYZE, Analyzed, Record};
use crate::store::GateCache;
use crate::temp::TempDir;

/// Python's `INSTALL`: how to get each tool, in the order the Python checks them.
pub const INSTALL: [(&str, &str); 4] = [
    (
        ANALYZE_TOOL,
        "install luau-lsp 1.70.1 (the macOS zip from github.com/JohnnyMorganz/luau-lsp releases) to ~/.local/bin/luau-lsp, \
         on PATH; it pairs with tools/luau/globalTypes.None.d.luau",
    ),
    (
        SOURCEMAP_TOOL,
        "install Rojo (brew install rojo), which writes the sourcemap luau-lsp reads",
    ),
    (SELENE_TOOL, "install selene (brew install selene)"),
    (STYLUA_TOOL, "install StyLua (brew install stylua)"),
];

/// The branch a run's default base is the merge-base with.
pub const UPSTREAM: &str = "origin/main";
/// Starts the line naming the base commit.
pub const BASE_LINE: &str = "base ";
/// Names the base's worktree folder, beside the repo.
const BASE_TREE_TAG: &str = "gate-base";
/// Marks a failure measured at the base.
const BASE_WORD: &str = "base";
/// How long one git command may take (only stops a hung git).
const GIT_TIMEOUT: Duration = Duration::from_secs(600);

/// Where and how a run measures.
#[derive(Debug, Clone)]
pub struct Settings {
    /// The repo root: the tools' working directory, the exceptions file's and the cache's home.
    pub repo: PathBuf,
    /// The machine pool's queue file (`machine_lock::FULL_RUN_LOCK`).
    pub pool_path: PathBuf,
    /// The pool's size (`None`: `machine_lock::pool_size()`).
    pub pool_size: Option<usize>,
    /// Slots inherited from the parent (`machine_lock::inherited_slots`).
    pub inherited: usize,
    /// `--full`: no cache read or written.
    pub full: bool,
    /// Tests only: the files to measure instead of the scope. The binary never sets it (the file list is the gate's).
    pub scope: Option<Vec<String>>,
}

/// One run's context.
pub struct Gate<'a> {
    /// Where and how.
    pub settings: Settings,
    /// Runs the tools.
    pub runner: &'a dyn Runner,
    /// Where lines go.
    pub out: &'a Out,
}

/// The measured tree (Python's `measure` return values).
struct Measured {
    now: BTreeMap<String, Record>,
    unparsed: BTreeMap<String, String>,
    tool_errors: Vec<String>,
    failed: BTreeMap<String, String>,
}

impl Gate<'_> {
    /// The files in scope after checking the tools are installed (Python's `in_scope`); `Exit(1)` when one is missing.
    fn in_scope(&self) -> Result<Vec<String>, GateError> {
        let missing: Vec<String> = INSTALL
            .iter()
            .filter(|(tool, _)| which(tool).is_none())
            .map(|(tool, how)| format!("FAIL tool {tool} not found: {how}"))
            .collect();
        if !missing.is_empty() {
            self.out.line(&missing.join("\n"));
            return Err(GateError::Exit(1));
        }
        let paths = match &self.settings.scope {
            Some(paths) => paths.clone(),
            None => crate::scope::scope(self.runner, &self.settings.repo)?,
        };
        self.out.line(&format!("{} files in scope", paths.len()));
        Ok(paths)
    }

    fn cache(&self) -> Option<GateCache<'_>> {
        if self.settings.full {
            return None;
        }
        GateCache::open(&self.settings.repo, self.runner, self.out)
    }

    /// The analyze step (Python's `analyze`), with the cache unless `--full` or `--per-file`.
    fn analyze(
        &self,
        paths: &[String],
        per_file: bool,
        cache: Option<&GateCache>,
    ) -> Result<BTreeMap<String, Analyzed>, GateError> {
        let s = &self.settings;
        let pool =
            Pool::new(&s.pool_path, s.pool_size, s.inherited).map_err(|e| GateError::io("open", &s.pool_path, e))?;
        let plan = Plan {
            per_file,
            workers: pool.size(),
            batches: pool.size() * ANALYZE_BATCHES_PER_SLOT,
        };
        let an = Analyzer {
            repo: &s.repo,
            cwd: &s.repo,
            runner: self.runner,
            slots: &pool,
            out: self.out,
        };
        let memo: &dyn Memo = match cache {
            Some(cache) if !per_file => cache,
            _ => &NoMemo,
        };
        driver::analyze(&an, paths, plan, memo)
    }

    /// Python's `measure`.
    fn measure(&self, paths: &[String], per_file: bool) -> Result<Measured, GateError> {
        let cache = self.cache();
        let analyzed = self.analyze(paths, per_file, cache.as_ref())?;
        let failed: BTreeMap<String, String> = analyzed
            .iter()
            .filter_map(|(p, r)| match r {
                Analyzed::Failed(why) => Some((p.clone(), why.clone())),
                _ => None,
            })
            .collect();
        let memo: &dyn LintMemo = match &cache {
            Some(cache) => cache,
            None => &NoLintMemo,
        };
        let linted = lint(self.runner, &self.settings.repo, paths, memo)?;
        let mut now = BTreeMap::new();
        for p in paths {
            let path = self.settings.repo.join(p);
            let raw = fs::read(&path).map_err(|e| GateError::io("open", &path, e))?;
            let toks = tokens(&String::from_utf8_lossy(&raw));
            let [selene_errors, selene_warnings, stylua_hunks] = linted.counts.get(p).copied().unwrap_or_default();
            let analyze = analyzed
                .get(p)
                .cloned()
                .ok_or_else(|| GateError::crash(format!("KeyError: '{p}'")))?;
            now.insert(
                p.clone(),
                Record {
                    strict: is_strict(&raw),
                    literals: count_literals_in(&toks),
                    analyze,
                    selene_errors,
                    selene_warnings,
                    stylua_hunks,
                    any_casts: count_any_casts_in(&toks),
                },
            );
        }
        Ok(Measured {
            now,
            unparsed: linted.unparsed,
            tool_errors: linted.tool_errors,
            failed,
        })
    }

    /// Python's `dump_analyze`: `out` is resolved against the process's working directory.
    pub fn dump_analyze(&self, out: &Path, per_file: bool) -> Result<i32, GateError> {
        let cwd = std::env::current_dir().map_err(|e| GateError::io("read", Path::new("."), e))?;
        let out_path = crate::analyze::normalize(&cwd.join(out));
        let paths = self.in_scope()?;
        let cache = self.cache();
        let analyzed = self.analyze(&paths, per_file, cache.as_ref())?;
        let mut rows = Vec::with_capacity(paths.len());
        for p in &paths {
            let record = analyzed
                .get(p)
                .cloned()
                .ok_or_else(|| GateError::crash(format!("KeyError: '{p}'")))?;
            let fields = vec![
                ("analyze".to_owned(), record.to_value()),
                ("too_complex".to_owned(), Value::Bool(record == Analyzed::TooComplex)),
            ];
            rows.push((p.clone(), Value::Object(fields)));
        }
        let text = dumps_indented_sorted(&Value::Object(rows)) + "\n";
        fs::write(&out_path, text).map_err(|e| GateError::io("write", &out_path, e))?;
        let how = if per_file { "file by file" } else { "in batches" };
        self.out.line(&format!(
            "wrote {}: {} files analyzed {how}",
            out_path.display(),
            paths.len()
        ));
        let mut failed = 0;
        for p in &paths {
            if let Some(Analyzed::Failed(why)) = analyzed.get(p) {
                self.out.line(&format!("FAIL {ANALYZE} {p}: {why}"));
                failed += 1;
            }
        }
        self.out.line("DONE");
        Ok(i32::from(failed > 0))
    }

    /// The plain run (`--check-new` is the same run): the tree against the base, `base` or else the merge-base of
    /// HEAD and [`UPSTREAM`].
    pub fn run(&self, base: Option<&str>, per_file: bool) -> Result<i32, GateError> {
        let paths = self.in_scope()?;
        let exceptions = exceptions::load(&self.settings.repo)?;
        let sha = self.base_sha(base)?;
        self.out.line(&format!("{BASE_LINE}{sha}"));
        let at_base = self.measure_base(&sha, per_file)?;
        let m = self.measure(&paths, per_file)?;
        let mut failures: Vec<String> = m.tool_errors.iter().map(|e| format!("FAIL {e}")).collect();
        failures.extend(at_base.tool_errors.iter().map(|e| format!("FAIL {BASE_WORD} {e}")));
        let mut notes = Vec::new();
        for p in &paths {
            let rec = m
                .now
                .get(p)
                .ok_or_else(|| GateError::crash(format!("KeyError: '{p}'")))?;
            if let Some(why) = unmeasured(&m, p) {
                failures.push(format!("FAIL {why}"));
                continue;
            }
            if let Some(why) = unmeasured(&at_base, p) {
                failures.push(format!("FAIL {BASE_WORD} {why}"));
                continue;
            }
            match at_base.now.get(p) {
                Some(old) => self.known_file(p, rec, old, &exceptions, &mut failures, &mut notes)?,
                None => self.new_file(p, rec, &exceptions, &mut failures, &mut notes)?,
            }
        }
        for line in notes.iter().chain(&failures) {
            self.out.line(line);
        }
        let records: Vec<&Record> = paths.iter().filter_map(|p| m.now.get(p)).collect();
        self.out.line(&format!("totals: {}", ratchet::totals(&records)));
        if !failures.is_empty() {
            self.out.line(&format!("{} failures", failures.len()));
            return Ok(1);
        }
        self.out.line("ALL PASS");
        Ok(0)
    }

    /// The base's commit: `base` resolved, or the merge-base of HEAD and [`UPSTREAM`].
    fn base_sha(&self, base: Option<&str>) -> Result<String, GateError> {
        let words: Vec<String> = match base {
            Some(rev) => vec![
                "rev-parse".into(),
                "--verify".into(),
                "--quiet".into(),
                format!("{rev}^{{commit}}"),
            ],
            None => vec!["merge-base".into(), "HEAD".into(), UPSTREAM.into()],
        };
        let mut cmd = vec!["git".to_owned()];
        cmd.extend(words);
        match self.runner.run(&cmd, &self.settings.repo, GIT_TIMEOUT)? {
            Outcome::Done(done) if done.code == 0 && !done.stdout.trim().is_empty() => {
                Ok(done.stdout.trim().to_owned())
            }
            Outcome::Done(done) => Err(GateError::crash(format!(
                "no base commit: `{}` exited {}: {} (give one with --base <rev>)",
                cmd.join(" "),
                done.code,
                done.stderr.trim()
            ))),
            Outcome::TimedOut => Err(GateError::crash(format!("`{}` timed out", cmd.join(" ")))),
        }
    }

    /// Every file in scope at the base commit `sha`, measured in a detached worktree of it (removed after) with the
    /// shared cache, so a file whose key is unchanged is read from it. Its lines go nowhere: a cache or lock note
    /// there costs only time, and its failures come back in the record.
    fn measure_base(&self, sha: &str, per_file: bool) -> Result<Measured, GateError> {
        let tree = BaseTree::add(self.runner, &self.settings.repo, sha)?;
        let mut paths = crate::scope::scope(self.runner, tree.path())?;
        if let Some(scope) = &self.settings.scope {
            paths.retain(|p| scope.contains(p));
        }
        let (quiet, _, _) = Out::buffers();
        let base = Gate {
            settings: Settings {
                repo: tree.path().to_owned(),
                scope: Some(paths.clone()),
                ..self.settings.clone()
            },
            runner: self.runner,
            out: &quiet,
        };
        base.measure(&paths, per_file)
    }
}

/// Why `p` has no usable record in `m` (its parse or its luau-lsp run failed), or `None`.
fn unmeasured(m: &Measured, p: &str) -> Option<String> {
    if let Some(reason) = m.unparsed.get(p) {
        return Some(format!("parse {p}: {reason}"));
    }
    m.failed.get(p).map(|why| format!("{ANALYZE} {p}: {why}"))
}

/// A detached worktree of the base commit in a temp folder beside the repo (so the folders above both trees are the
/// same and the analyze keys of unchanged files match), removed (and pruned) on drop. Its path is the folder's real
/// path, since luau-lsp prints real paths and the gate charges each diagnostic to a file by its path.
struct BaseTree<'a> {
    runner: &'a dyn Runner,
    repo: PathBuf,
    real: PathBuf,
    _dir: TempDir,
}

impl<'a> BaseTree<'a> {
    fn add(runner: &'a dyn Runner, repo: &Path, sha: &str) -> Result<Self, GateError> {
        let dir = TempDir::beside(repo, BASE_TREE_TAG)?;
        let real = dir
            .path()
            .canonicalize()
            .map_err(|e| GateError::io("resolve", dir.path(), e))?;
        let tree = Self {
            runner,
            repo: repo.to_owned(),
            real,
            _dir: dir,
        };
        let cmd: Vec<String> = [
            "git",
            "-c",
            "core.hooksPath=/dev/null",
            "worktree",
            "add",
            "-q",
            "--detach",
        ]
        .iter()
        .map(|s| (*s).to_owned())
        .chain([tree.path().display().to_string(), sha.to_owned()])
        .collect();
        match runner.run(&cmd, repo, GIT_TIMEOUT)? {
            Outcome::Done(done) if done.code == 0 => Ok(tree),
            Outcome::Done(done) => Err(GateError::crash(format!(
                "the base's worktree: git worktree add exited {}: {}",
                done.code,
                done.stderr.trim()
            ))),
            Outcome::TimedOut => Err(GateError::crash("the base's worktree: git worktree add timed out")),
        }
    }

    fn path(&self) -> &Path {
        &self.real
    }
}

impl Drop for BaseTree<'_> {
    fn drop(&mut self) {
        let remove: Vec<String> = ["git", "worktree", "remove", "--force"]
            .iter()
            .map(|s| (*s).to_owned())
            .chain([self.path().display().to_string()])
            .collect();
        let _ = self.runner.run(&remove, &self.repo, GIT_TIMEOUT);
        let prune: Vec<String> = ["git", "worktree", "prune"].iter().map(|s| (*s).to_owned()).collect();
        let _ = self.runner.run(&prune, &self.repo, GIT_TIMEOUT);
    }
}
