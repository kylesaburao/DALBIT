//! A gate run, ported from code_quality_test.py: `in_scope`, `measure`, `run` (the ratchet and the baseline) and
//! `dump_analyze`, plus `check_new` (`--check-new`). Each returns the exit code; a [`GateError`] is where the Python
//! stops with a traceback.

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use common::machine_lock::Pool;

use crate::analyze::driver::{self, Memo, NoMemo, Plan, SOURCEMAP_TOOL};
use crate::analyze::{ANALYZE_BATCHES_PER_SLOT, ANALYZE_TOOL, Analyzer};
use crate::baseline::{self, BASELINE};
use crate::counts::{count_any_casts_in, count_literals_in, is_strict};
use crate::error::GateError;
use crate::lex::tokens;
use crate::lint::selene::SELENE_TOOL;
use crate::lint::stylua::STYLUA_TOOL;
use crate::lint::{LintMemo, NoLintMemo, lint};
use crate::out::Out;
use crate::proc::{Runner, which};
use crate::py::json::{Value, dumps_indented_sorted};
use crate::ratchet;
use crate::record::{ANALYZE, Analyzed, Record};
use crate::store::GateCache;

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

/// Where and how a run measures.
#[derive(Debug, Clone)]
pub struct Settings {
    /// The repo root: the tools' working directory, the baseline's and the cache's home.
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

    /// Python's `run`.
    pub fn run(&self, rebaseline: bool, allow_raise: bool, per_file: bool) -> Result<i32, GateError> {
        self.ratchet(rebaseline, allow_raise, false, per_file)
    }

    /// `--check-new`: the plain run, with each new file checked as `--rebaseline` checks it; writes no baseline.
    pub fn check_new(&self, per_file: bool) -> Result<i32, GateError> {
        self.ratchet(false, false, true, per_file)
    }

    /// The ratchet over the tree: [`Gate::run`], or [`Gate::check_new`] with `check_new` (never with `rebaseline`).
    fn ratchet(&self, rebaseline: bool, allow_raise: bool, check_new: bool, per_file: bool) -> Result<i32, GateError> {
        let paths = self.in_scope()?;
        let base = baseline::load(&self.settings.repo)?;
        let m = self.measure(&paths, per_file)?;
        let mut failures: Vec<String> = m.tool_errors.iter().map(|e| format!("FAIL {e}")).collect();
        let new_keys = ratchet::keys_absent_everywhere(&base, &paths)?;
        let mut notes = Vec::new();
        let mut written: Vec<(String, Value)> = Vec::new();
        let mut lowered = Vec::new();
        for p in &paths {
            let rec = m
                .now
                .get(p)
                .ok_or_else(|| GateError::crash(format!("KeyError: '{p}'")))?;
            let old = ratchet::lookup(&base, p);
            if m.unparsed.contains_key(p) || m.failed.contains_key(p) {
                let why = match m.unparsed.get(p) {
                    Some(reason) => format!("parse {p}: {reason}"),
                    None => format!("{ANALYZE} {p}: {}", m.failed.get(p).map_or("", String::as_str)),
                };
                failures.push(format!("FAIL {why} (its baseline is kept)"));
                if let Some(old) = old {
                    written.push((p.clone(), old.clone()));
                }
                continue;
            }
            let Some(old) = old else {
                self.new_file(
                    p,
                    rec,
                    (rebaseline, allow_raise, check_new),
                    &mut failures,
                    &mut notes,
                    &mut written,
                );
                continue;
            };
            let kept = self.known_file(
                p,
                rec,
                old,
                (rebaseline, allow_raise),
                &new_keys,
                &mut failures,
                &mut notes,
                &mut lowered,
            )?;
            written.push((p.clone(), kept));
        }
        let mut stale: Vec<&String> = base.iter().map(|(p, _)| p).filter(|p| !paths.contains(p)).collect();
        stale.sort();
        stale.dedup();
        for p in stale {
            notes.push(format!(
                "{} {p} (no longer in scope)",
                if rebaseline { "REMOVED" } else { "STALE" }
            ));
        }
        for line in notes.iter().chain(&failures) {
            self.out.line(line);
        }
        if rebaseline && !failures.is_empty() && !allow_raise {
            self.out.line(&format!(
                "{BASELINE} NOT written: --rebaseline only lowers counts, and the failures above would not"
            ));
        } else if rebaseline {
            baseline::write(&self.settings.repo, &written)?;
            self.out.line(&format!("wrote {BASELINE}"));
            if allow_raise {
                self.out
                    .tamper_warning(&format!("{BASELINE} was written with --allow-raise"));
            } else {
                self.out.line(&format!(
                    "RATCHET DOWN ONLY: no count rose and no new file carries debt; {} entries lowered",
                    lowered.len()
                ));
                for line in &lowered {
                    self.out.line(&format!("  lowered {line}"));
                }
            }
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
}
