//! The code-quality gate (docs/ops/rules.md "Code quality"; docs/ops/gates.md "Code quality"): a per-file ratchet over
//! every Luau file Rojo serves but the vendored Fusion, run as `tools/rs/bin/code_quality`. It is
//! `studio/gates/tests/code_quality_test.py` ported, with incremental, cached analysis (gates.md "The fast gate") and
//! with the committed baseline retired (the user, 2026-11-17, "landing simplified"): each run compares the tree with
//! the counts of a base commit, measured on the spot. Its checks, counts, thresholds and file list (less the vendor
//! folder the user left out, [`scope::EXCLUDED_PREFIXES`]) are the Python's; this header is the contract.
//!
//! # The checks
//!
//! Scope ([`scope`]): every `.luau` file under `studio/` that git tracks, except a path with a `tests` directory
//! segment (Rojo ignores those) and a path under a folder of [`scope::EXCLUDED_PREFIXES`] (the vendored Fusion UI
//! framework, never edited by us: brief 61 item 184). A file's record ([`record`]) holds:
//! - `strict`: the file starts with `--!strict` on its first line (a BOM or a blank line before it doesn't count);
//! - `literals`: literal-string name accesses: `GetAttribute`, `SetAttribute`, `GetAttributeChangedSignal`,
//!   `WaitForChild`, `FindFirstChild`, `FindFirstChildOfClass` and the CollectionService tag calls (`GetTagged`,
//!   `HasTag`, `AddTag`, `RemoveTag`, `GetInstanceAddedSignal`, `GetInstanceRemovedSignal`) whose name argument is a
//!   quoted string, and `.Name == "x"` / `~=` either way round; comments and string contents don't count ([`counts`]);
//! - `analyze`: `luau-lsp analyze --formatter=plain` with the Roblox type definitions pinned at
//!   `tools/luau/globalTypes.None.d.luau` and a sourcemap that `rojo sourcemap default.project.json` writes once per
//!   run: the diagnostics on the file's own lines (luau-lsp also reports the modules the file requires; those lines and
//!   its `[INFO]`/`[WARN]` log lines don't count), or `too-complex` when it reports the file too complex to typecheck
//!   (its count is then partial and not ratcheted). A symlinked mirror (the DalbitShared links into `studio/build`) is
//!   analyzed as its real file, the path the sourcemap records; the count is charged to the mirror's own entry;
//! - `selene_errors`, `selene_warnings`: selene's diagnostics with the repo's `selene.toml`;
//! - `stylua_hunks`: the hunks StyLua's check mode would change with the repo's `stylua.toml` (hunks, not lines).
//!   StyLua never runs in write mode here;
//! - `any_casts`: `:: any` casts, a `::` followed directly by the type name `any` as a whole word (`x :: any`,
//!   `x::any`, `x :: any?` and `x :: any | nil` count; `:: anything` and `:: {any}` don't); comments and string
//!   contents don't count.
//!
//! The analyze step ([`analyze`]) runs luau-lsp on batches of files ("I want the lock to compass a batch for
//! parallelism rather than waste trying to pipeline one script at a time", the user, 2026-11-01): up to the pool's size
//! times [`analyze::ANALYZE_BATCHES_PER_SLOT`] batches, largest files dealt first, one luau-lsp process per batch
//! holding one slot of the machine pool (`common::machine_lock`, shared with every worktree's gates and suites), with
//! [`analyze::ANALYZE_TIMEOUT_S`] per file. A sentinel file after each file ends its block of output, and each file is
//! charged only the diagnostics on its own lines in its own block. A batch that times out, whose sentinels are missing
//! or out of order, or that writes a diagnostic to stderr is analyzed again file by file (a NOTE line says so). When no
//! slot is free the gate prints `waiting for lock <path> (<free> of <size> slots free; held by <holders>)` once, then
//! `lock taken`; run as a suite, its first slot is the one its parent holds for it.
//!
//! # The ratchet against the base
//!
//! The base is `--base <rev>`, else the merge-base of HEAD and `origin/main` ([`run::UPSTREAM`]); the run prints
//! `base <sha>`. The gate measures the base in a detached `git worktree` of it in a temp folder (removed after), with
//! the same cache, so every file whose keys didn't change is read from the cache, then measures the tree. Per file in
//! the tree's scope:
//! - a file the base holds: no key may be worse than the base's (a count above it, `strict` lost, a numeric analyze
//!   count become too complex, a timed-out tool); a count may go down, and nothing records it;
//! - a file the base doesn't hold (a new file, or a renamed one: a path is a file) must start with `--!strict`
//!   (`FAIL strict <path>: new file does not start with --!strict`) and have every count 0 (`FAIL new-debt <path>: a
//!   new file starts at 0, it has <key> <count>, ...`); one that passes prints `NEW <path>: strict, every count 0`;
//! - a file the tree no longer holds is not looked at;
//! - a file whose tool run failed, in the tree or at the base, fails (`FAIL ...`, `FAIL base ...`), never read as
//!   zero diagnostics: a luau-lsp run that exits nonzero or logs `[ERROR]`, a selene run that exits nonzero with no
//!   diagnostic, is killed by a signal, writes to stderr or writes a line that isn't JSON; and so does a missing tool.
//!
//! A raise the user accepted is a line of the protected exceptions file ([`exceptions`]); a key it covers passes up to
//! its value with an `ACCEPTED <path>: ...` line. Nothing else lets a count rise: only the user may accept a raise
//! (CLAUDE.md "Gate tampering is forbidden"), and only the user edits that file.
//!
//! ```text
//! tools/rs/bin/code_quality [--full] [--base <rev>]
//! tools/rs/bin/code_quality --check-new [--full] [--base <rev>]
//! tools/rs/bin/code_quality --self-test
//! tools/rs/bin/code_quality --dump-analyze <out.json> [--per-file]
//! ```
//!
//! `--check-new` is the plain run under its older name. `--dump-analyze` writes each file's analyze record and
//! too-complex flag and exits, writing nothing else, so `--per-file` and the batches can be compared on one commit.
//! `--self-test` checks the counters, the strict check, the ratchet and the batches on fixtures. A run writes nothing
//! but cache entries.
//!
//! # What is cached
//!
//! Two kinds of entry live in the one shared cache, `cache/gate/` at the main checkout's root (docs/ops/rules.md
//! "Computed-result cache", "One place, shared"; `cache::Cache::open_shared`), which every worktree and job reads
//! and writes: written atomically and read only on an exact key. Each key of a file is its own item, so the base's
//! entries and the tree's (and other worktrees') stand side by side; a file keeps the newest
//! [`store::KEEP_PER_FILE`] of each kind, and a run trims the files it wrote:
//! - `analyze-<hash of the target's repo-relative path>-<the key's first hex digits>`: one luau-lsp target's analyze
//!   record, a count or too-complex;
//! - `lint-<hash of the path>-<the key's first hex digits>`: one scope file's selene errors, selene warnings and
//!   StyLua hunks.
//!
//! Nothing else is cached: strict, literals and any_casts are read from the file every run; a failed or timed-out
//! luau-lsp run, a file that doesn't parse, and every file of a selene or StyLua run that reported a run-level
//! error are measured again next time. `--full` reads and writes no entry; `--per-file` analyzes every file (its
//! purpose is comparing the two analyze paths) and still uses the lint entries.
//!
//! "Changed" means a file's key differs from every entry's: the run analyzes exactly the targets whose analyze key
//! misses (and every target that has none: "The analyze key" says when) and lints exactly the files whose lint key
//! misses. A target's key covers its whole require closure, so a
//! changed file's reverse dependents miss with it: no separate change detector is needed.
//!
//! # The analyze key, and why it is enough
//!
//! luau-lsp's record for a target is a function of what it reads. Every part it reads is in the key:
//! 1. **The gate's code** (`CODE_HASH` from `build.rs`: every source file of this crate and of the cache crate, and
//!    the workspace's `Cargo.lock`): the command line, the attribution of lines to files, the batch sentinels, the
//!    timeout, the payload format and the entry format.
//! 2. **luau-lsp's version** (`luau-lsp --version`): the checker itself.
//! 3. **The definitions file** (`tools/luau/globalTypes.None.d.luau`, its bytes): the Roblox types.
//! 4. **The target's view of the sourcemap** (`deps::view`), from Rojo's one-shot `rojo sourcemap
//!    default.project.json` of this run. luau-lsp gives each service's class and `Player`'s containers their
//!    instances' children as typed properties, can type `script` and the paths from it (under the gate's command
//!    `script`, `game` and `workspace` are `any`; the argument holds either way) and resolves instance requires
//!    through it, but an instance reaches a target's count only by its name or its file
//!    (read from luau-lsp 1.70.1's `RobloxSourcemap.cpp`, `RobloxFileResolver.cpp` and `RobloxSourceNode.cpp`, and
//!    its Luau's old solver, which the gate's command runs: `LuauSolverV2` is on Luau's experimental list, which the
//!    CLI's enable-all leaves off):
//!    - an instance's type is a lazy extern class whose children are properties under their names, found only by a
//!      lookup of that name: an index, a constant string to `FindFirstChild`, `WaitForChild`, `FindFirstAncestor` or
//!      `GetService`, a string require's path part, or a free table's property, all written in a file of the closure;
//!      an extern class meets a sealed table only whole (one mismatch) and another class by name, and no substitution
//!      or clone the old solver runs walks a class's properties, so a child nothing names moves no count;
//!    - a module's `script` is the instance that lists its file, and a require resolves by instance names to the
//!      file of the instance it reaches;
//!    - each service's class (the root's children, by class) and `Player`'s containers get their instance's children
//!      whatever the service's name.
//!
//!    So the view keeps the root and its children; every instance named in a closure file (`deps::names`: every
//!    name-like run of its text, and every constant string with its path parts), in the definitions file, or with
//!    Luau's metamethod prefix; every instance that lists a closure file; and every ancestor of a kept instance. Each
//!    kept instance enters with its depth and every field but its children, in the sourcemap's order (a later
//!    child's property replaces an earlier one's, and a lookup takes the first). A file added, moved or removed
//!    elsewhere in the tree leaves every key whose view doesn't hold it, so worktrees that differ only there share
//!    entries. The view is the whole sourcemap's bytes, which is sound by construction, for a luau-lsp other than the
//!    one the argument was read from (`deps::view::LUAU_LSP_READ`) and for a sourcemap luau-lsp wouldn't load.
//!
//!    All of this needs each instance path to name one instance. luau-lsp joins the names with `/` into a plain
//!    string (`game/A/B`), maps it to the last instance that joins to it, and reads that instance's file under the
//!    string's module name. So two siblings with one name (`X.luau` beside `X.server.luau`, `Mod.luau` beside `Mod/`),
//!    or a name holding a `/` (`Pkg/Bolt` beside the folder `Pkg`), let a file that neither the view nor the closure
//!    holds stand in for a module. While any joined path is shared or holds such a name, no target has a key: every
//!    file is analyzed and no record is kept (a `NOTE cache` line names the path).
//! 5. **The Luau config files** (`.luaurc`, `.config.luau`, and `.robloxrc` where the folder's `.luaurc` is absent,
//!    the only case luau-lsp reads it) in every folder above any file of the target's closure, each as its bytes or
//!    as absent: they set modes, lints and require aliases. luau-lsp reads them for each module
//!    it loads, from the folder of the module's file (its sourcemap path, which Rojo writes resolved through links)
//!    up to the filesystem root (1.70.1's `WorkspaceFileResolver::getConfig`), and every loaded file is in the
//!    closure; a folder added elsewhere leaves the key.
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
//! holds the target by the same argument. Edges only ever over-include: an extra edge costs a re-analysis, never a
//! stale count. An alias other than `@self` can name a folder outside the sourcemap (a `.luaurc` alias resolves on the
//! filesystem), whose files no closure holds, so a target whose closure requires through one has no key: it is
//! analyzed every run and its record isn't kept (one `NOTE cache` line counts such targets).
//!
//! # The lint key, and why it is enough
//!
//! selene and StyLua each read one file at a time: a file's counts don't depend on any other file. The key holds the
//! gate's code, selene's and StyLua's versions, the configs at the repo root (`selene.toml`, the standard library it
//! names in either form, `moonlight.yml`/`.toml`, that library's base `roblox.yml`/`.toml`, `stylua.toml`,
//! `.styluaignore`, each as bytes or absent), the path as passed (selene's config can match paths) and the file's
//! bytes.
//!
//! # The base and the cache
//!
//! The cache keeps one entry per item, so a file that differs between the base and the tree is analyzed at each and
//! their entries replace each other: a run analyzes what the branch changed (and its dependents) once for the base and
//! once for the tree, and a file unchanged since the base is read from the cache for both.

pub mod analyze;
pub mod args;
pub mod counts;
pub mod deps;
pub mod error;
pub mod exceptions;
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
    if parsed.dump_analyze.is_some() && (parsed.check_new || parsed.base.is_some()) {
        let message = "--dump-analyze runs only the analyze step: not with --check-new or --base";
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
        None => gate.run(parsed.base.as_deref(), parsed.per_file),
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
