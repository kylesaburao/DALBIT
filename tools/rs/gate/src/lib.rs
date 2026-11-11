//! The code-quality gate's runner: `studio/gates/tests/code_quality_test.py` ported whole (docs/ops/rules.md "Code
//! quality"), with the two speed changes the user approved ("The fast gate"): incremental, cached analysis, and one
//! pass per landing. Its checks, counts, thresholds, file list, ratchet, baseline file and format, messages, exit
//! codes and modes are the Python's; the module docstring of code_quality_test.py describes them and stays the
//! reference.
//!
//! # What is cached
//!
//! Two kinds of entry live in the one shared cache, `cache/gate/` at the main checkout's root (docs/ops/rules.md
//! "Computed-result cache", "One place, shared"; `cache::Cache::open_shared`), which every worktree and job reads
//! and writes: written atomically, read only on an exact key, each write deleting the item's older entries:
//! - `analyze-<hash of the target's repo-relative path>`: one luau-lsp target's analyze record, a count or
//!   too-complex;
//! - `lint-<hash of the path>`: one scope file's selene errors, selene warnings and StyLua hunks.
//!
//! Nothing else is cached: strict, literals and any_casts are read from the file every run; a failed or timed-out
//! luau-lsp run, a file that doesn't parse, and every file of a selene or StyLua run that reported a run-level
//! error are measured again next time. `--full` reads and writes no entry; `--per-file` analyzes every file (its
//! purpose is comparing the two analyze paths) and still uses the lint entries.
//!
//! "Changed" means a file's key differs from every entry's: the run analyzes exactly the targets whose analyze key
//! misses and lints exactly the files whose lint key misses. A target's key covers its whole require closure, so a
//! changed file's reverse dependents miss with it: no separate change detector is needed.
//!
//! # The analyze key, and why it is enough
//!
//! luau-lsp's record for a target is a function of what it reads. Every part it reads is in the key:
//! 1. **The gate's code** (`CODE_HASH`, every source file of this crate, from `build.rs`): the command line, the
//!    attribution of lines to files, the batch sentinels, the timeout and the payload format.
//! 2. **luau-lsp's version** (`luau-lsp --version`): the checker itself.
//! 3. **The definitions file** (`tools/luau/globalTypes.None.d.luau`, its bytes): the Roblox types.
//! 4. **The sourcemap's bytes**, Rojo's one-shot `rojo sourcemap default.project.json` of this run: luau-lsp types
//!    `script`, `game` and every instance path from it, and resolves instance requires through it, so any change to
//!    the instance tree (a file added, removed or renamed, a project file edited) can move any file's count. It is
//!    hashed whole into every analyze key, which is sound by construction; such a run re-analyzes every target.
//! 5. **The Luau config files** (`.luaurc`, `.config.luau`) in every folder above any file of the graph, each as
//!    its bytes or as absent: they set modes, lints and require aliases.
//! 6. **The target's repo-relative path.** Its absolute path (the worktree's location) is left out, so every worktree
//!    shares entries: luau-lsp prints the absolute path and the gate charges lines by that same prefix, so where the
//!    checkout sits changes no count; everything luau-lsp reads is named relative to the repo here (the sourcemap's
//!    file paths are relative, closure files display relative to the repo, config folders by their path from it).
//! 7. **Its require closure**: every file reachable from the target through requires, each as its display path and
//!    content (or absent). A dependency's exported types change its dependents' diagnostics, transitively, so
//!    the closure is the target's dependencies "transitively, whatever can change its analyze result".
//!
//! The closure must hold every module luau-lsp loads for the target. luau-lsp resolves requires syntactically (Luau's
//! RequireTracer and the Roblox platform's `resolveModule`, checked against luau-lsp 1.70.1 on a fixture): a
//! constant string is a path from the file's folder (an `init` file's `./` from its parent's); an instance path is a
//! chain from `script`, `game` or a `local x = <expr>` initializer whose steps each push a literal name, pop one
//! (`.Parent`) or jump to a named ancestor, and anything computed (a `NAMES.X` index, another call) resolves to
//! nothing ("Unknown require: unsupported path"). So the module reached is named by the chain's last literal step,
//! or is the file itself or an ancestor. `deps::requires` reads that step; the graph then adds an edge to every
//! sourcemap file of an instance with that name, to the file's own and ancestor instances' files for `.Parent` or a
//! bare `script`, and to every candidate path of a string require (from both folders, as a file and as a folder's
//! init, present or absent, so a file appearing there changes the key). Where it can't be sure (a local declared
//! second in a list, an escape it can't read, `.Parent`) it adds every module named anywhere in the file, which
//! holds the target by the same argument; an alias other than `@self` adds every sourcemap file. Edges only ever
//! over-include: an extra edge costs a re-analysis, never a stale count.
//!
//! # The lint key, and why it is enough
//!
//! selene and StyLua each read one file at a time: a file's counts don't depend on any other file. The key holds the
//! gate's code, selene's and StyLua's versions, the configs at the repo root (`selene.toml`, the standard library it
//! names in either form, `moonlight.yml`/`.toml`, that library's base `roblox.yml`/`.toml`, `stylua.toml`,
//! `.styluaignore`, each as bytes or absent), the path as passed (selene's config can match paths) and the file's
//! bytes.
//!
//! # One pass per landing
//!
//! The gate and the downward `--rebaseline` of one landing measure the same tree, so the second run's keys all hit:
//! it reads every record from the first run's entries and runs no luau-lsp, selene or StyLua at all.

pub mod analyze;
pub mod args;
pub mod baseline;
pub mod counts;
pub mod deps;
pub mod error;
pub mod keys;
pub mod lex;
pub mod lint;
pub mod out;
pub mod proc;
pub mod py;
pub mod ratchet;
pub mod record;
mod rows;
pub mod run;
pub mod scope;
pub mod selftest;
pub mod store;
pub mod temp;
pub mod util;

use std::path::{Path, PathBuf};
use std::time::Duration;

use args::Parsed;
use error::GateError;
use out::Out;
use proc::{Outcome, Runner};
use run::{Gate, Settings};

/// Fills Python `str.format`-style `{name}` fields in one pass (a value holding a field name isn't expanded again).
pub fn fill(template: &str, fields: &[(&str, &str)]) -> String {
    let mut out = String::with_capacity(template.len());
    let mut rest = template;
    while let Some(open) = rest.find('{') {
        out.push_str(&rest[..open]);
        let after = &rest[open + 1..];
        let Some(close) = after.find('}') else {
            out.push_str(&rest[open..]);
            return out;
        };
        match fields.iter().find(|(key, _)| *key == &after[..close]) {
            Some((_, value)) => out.push_str(value),
            None => out.push_str(&rest[open..open + close + 2]),
        }
        rest = &after[close + 1..];
    }
    out.push_str(rest);
    out
}

/// The repo whose gate runs: the working directory's git toplevel (the Python takes its own checkout; "Run from the
/// repo root").
pub fn find_repo(runner: &dyn Runner, cwd: &Path) -> Result<PathBuf, GateError> {
    const TOPLEVEL_TIMEOUT: Duration = Duration::from_secs(60);
    let cmd = ["git", "rev-parse", "--show-toplevel"].map(str::to_owned);
    match runner.run(&cmd, cwd, TOPLEVEL_TIMEOUT)? {
        Outcome::Done(run) if run.code == 0 => Ok(PathBuf::from(py::text::strip(&run.stdout))),
        _ => Err(GateError::crash(format!(
            "{} is not inside a git checkout",
            cwd.display()
        ))),
    }
}

/// The binary's whole run (Python's `main`): the exit code. `settings` is the run's context without the options;
/// `settings.full` is set here from `--full`.
pub fn main_with(prog: &str, argv: &[String], mut settings: Settings, runner: &dyn Runner, out: &Out) -> i32 {
    let parsed = match args::parse(prog, argv) {
        Parsed::Help(text) => {
            out.line(text.trim_end_matches('\n'));
            return 0;
        }
        Parsed::Error(text) => {
            out.err_line(text.trim_end_matches('\n'));
            return args::USAGE_EXIT;
        }
        Parsed::Run(parsed) => parsed,
    };
    if parsed.allow_raise && !parsed.rebaseline {
        out.err_line(args::error(prog, "--allow-raise is allowed only with --rebaseline").trim_end_matches('\n'));
        return args::USAGE_EXIT;
    }
    if parsed.dump_analyze.is_some() && (parsed.rebaseline || parsed.allow_raise) {
        let message = "--dump-analyze runs only the analyze step: not with --rebaseline or --allow-raise";
        out.err_line(args::error(prog, message).trim_end_matches('\n'));
        return args::USAGE_EXIT;
    }
    if parsed.self_test {
        return selftest::self_test(runner, &settings.repo, out);
    }
    settings.full = parsed.full;
    let gate = Gate { settings, runner, out };
    let result = match &parsed.dump_analyze {
        Some(path) => gate.dump_analyze(Path::new(path), parsed.per_file),
        None => {
            if parsed.allow_raise {
                out.tamper_warning("--allow-raise was passed: this run records raised counts and non-strict new files");
            }
            gate.run(parsed.rebaseline, parsed.allow_raise, parsed.per_file)
        }
    };
    match result {
        Ok(code) => code,
        Err(GateError::Exit(code)) => code,
        Err(error) => {
            out.err_line(&format!("code_quality: error: {error}"));
            1
        }
    }
}
