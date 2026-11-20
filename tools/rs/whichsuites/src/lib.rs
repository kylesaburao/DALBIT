//! `which_suites`: lists the suites to run for a diff, so "the suites that read what changed" isn't guesswork. It's a
//! suggestion that errs toward running more, never a gate; it reads text, runs no suite, and runs luau only to evaluate
//! Kit at the base and the head ([`kitvalues`]). Run it
//! through its wrapper, which builds it from the checkout it is run in (tools/rs/README.md "whichsuites"):
//!
//! ```text
//! tools/rs/bin/which_suites [<base-ref>]
//! tools/rs/bin/which_suites --files a b c
//! tools/rs/bin/which_suites --reach <suite>...
//! ```
//!
//! The default base is the merge-base with origin/main, and uncommitted and untracked files count. The first line
//! printed is a ready-to-paste run_suites line (`tools/rs/bin/run_suites`); then how many suites of the total, one short reason per suite, and
//! the reminders the diff calls for (numerics, ECLIPSE's two proofs, the Rust tools' check). When a change can't be
//! attributed it prints the plain run line, then "run the full suite" with the reason, then FULL_ONLY: the full run
//! replaces the list, never runs on top of it (the user, 2026-11-09, docs/BUILDER.md "Heavy runs" item 2), so that
//! answer names no suites, only how many read the change. When a Kit change narrows (below), the second line is the
//! wider set with its own command.
//!
//! A suite is what run_suites' discovery finds ([`discover`]: test files under studio/ and under the dashboard's
//! tools/dash/, the latter named by their full paths), and what it reads is, walked transitively:
//! - its command's source arguments (luau_bundle's paths, `kit`, `ls:<dir>`, `git:<ref>:<path>`);
//! - Luau requires: `require("./x")`, `require("../x")`, and any other form by its last name (`script.Parent.X`,
//!   `shared:WaitForChild("X")`), looked up beside the file, then by file stem across the repo;
//! - Python imports by stem, and repo paths in string literals and `os.path.join` calls, except inside a
//!   `sys.path.insert` or `sys.path.append` call: an import search path is not a read ([`syspath`]), and the modules
//!   imported from it are found by stem;
//! - sh scripts' named paths, their `VAR=` expansions, and words naming a `.luau` in a folder they name;
//! - in any of these, a file-name glob (`dir/Name*.luau`, GLOB_ANY its only placeholder) reads the files of its folder
//!   it matches, so a changed file it doesn't match doesn't pick the suite; when it matches none, it reads the folder;
//! - the Rust a suite builds ([`crates`]): its own script's `CRATE=<name>` line (checkset's wrapper key) reads that
//!   workspace crate, the crates it depends on by normal and build path dependencies, transitively, read from the
//!   tree's manifests, and the workspace-wide files but check.sh.
//!
//! Tiers, each included in the command: direct (the suite's command or test file is the changed file), closure (reads
//! it transitively), kit-field (below), folder (a read this can't name: a glob over folders, a name built at run time, a `cp -R`, so
//! anything in that folder counts; those folders are listed but not walked), smoke (below; counted only when listed).
//!
//! Kit, by value ([`kitvalues`]): from a diff (not `--files`), Kit is evaluated by `luau` at the base and in the working
//! tree, and the change is the paths whose values differ (a function by its code), as blocks, `Block.Key` sections,
//! fields (each path's last key, whose reader must also name a block whose values differ) and deleted paths; the rules
//! below then apply to it. When every value is the same no Kit reader is listed. When a side can't be evaluated, or Kit.Palette's values differ, Kit's changed lines decide.
//!
//! Kit, by field: [`kitmap`] maps a diff's Kit hunks to top-level blocks. A suite that takes Kit (the `kit` source,
//! kit_source.py, a Kit file, or a folder holding one) is listed when its closure's text names a changed block: `.X` or
//! a quoted "X" in Luau, the word X in Python and sh. A Python or sh file reads Kit by regex, so a changed key's name
//! counts for it too, and such a reader needs no block name. Otherwise it is listed for every hunk when: a hunk reaches
//! no block, its closure names no block at all, its Luau indexes Kit by a variable or iterates it, it reads a whole
//! tree. SHOW_KIT_READER (the numerics' freshness check) is listed only when the change reaches a block the numerics
//! manifest's Kit reads name, or no one block. The
//! Kit loader and the stubs' host don't count as naming fields.
//!
//! Kit, by key: when every changed Kit line is attributed to a key ([`kitmap`] says how, with what they derive), the
//! run command's kit-field suites are only those whose closure's text names one of those keys, SHOW_KIT_READER as
//! above, and the readers of a block holding a comment-only hunk. The set above follows on the line `wider,
//! if the field is read generically`: a suite that iterates Kit or a table, or names only the block, reads the field by
//! no name text can see. A hunk that can't be attributed makes the set above the run command, with no wider line. The
//! ECLIPSE proofs' reminders use the set above either way.
//!
//! Kit, by section (docs/BUILDER.md "Heavy runs" item 3a, [`kitrule`]): a branch whose Kit edits only change or add
//! values in named sections runs its own suites, the kit-field readers above and the gate. When
//! every changed Kit line is placed on a section ([`kitmap::sections`] says how and what can't be placed: a function's
//! code, a whole block's opening, a statement that writes no Kit value, a local that reaches none, a line past Kit's
//! last statement), Kit.Palette is unchanged and the diff has line ranges, the sections the change touches and the ones
//! Kit computes from them are checked against what the build reads ([`buildread`]: the Seoul generators, the
//! constructors and the show data, each with what it reads). When none of them is build-read, the run command leaves
//! out the kit-field picks whose reason is generic (a whole tree, Kit indexed or iterated, no block named: the wide
//! set) and the Seoul suites (SEOUL_SUITES_PREFIX); every direct, closure
//! and folder pick stay, and the set without the rule follows on the `wider` line. A change that deletes a key,
//! section, local or Kit path and isn't build-read runs instead the readers of its sections' blocks or of a deleted
//! path's own name and every generic pick, Seoul ones included ([`kitreaders::deletion_hit`]); its `wider` line is
//! every reader of a block its lines reach. A `kit:` line says which part of the rule applied: the sections and that
//! they aren't build-read, the deletion, the build-read section and what reads it, or why every Kit reader stays.
//!
//! Only the shared runners (FULL_SUITE_FILES: luau_bundle.py and kit_source.py, which no suite names as a read) mean
//! the full suite; a changed file no suite is found to read, code or data or a doc, selects nothing. A changed file counts as read
//! when any suite reads it at any tier, whatever tier that suite is listed at: a test fixture its suite requires is
//! read when the suite's own test file changed too.
//!
//! The process scripts (PROCESS_SCRIPTS and PROCESS_CRATES: land.sh, places.sh, machine_lock.py, hold.py and the
//! run_suites and which_suites tools with the hold's Rust form) never ask for the full suite: a change to one lists its
//! own tests (the suites whose test file reads it directly) and the smoke run, a few fast suites through run_suites,
//! one per runner kind, each the kind's suite with the fewest closure files ([`process`]). A process script counts as
//! read but isn't walked: what it reads is what it drives (land.sh names the gate, the show generator and whole
//! folders), not an input of a suite that names or loads it.
//!
//! The Rust tools under RUST_TOOLS_PREFIX are checked by RUST_CHECK (fmt, clippy, test), never by run_suites: a path
//! there lists only the suites that build it ([`crates`]; a generator's `--check` suite) and a process tool's smoke
//! run, gives no full-suite reason, and a diff touching one prints a reminder to run RUST_CHECK. The dashboard's tools under DASH_TOOLS have their suites: a change there no suite is
//! found to read runs every one of them.
//!
//! --only matches any name containing its argument, so a selected name inside another suite's name would run that one
//! too; the output names any such extra.
//!
//! While a hold exists (studio/gates/hold.py, docs/BUILDER.md "Heavy runs" item 3), the run line leaves out each pick
//! whose --only would run a held suite or one that reaches a held suite (`suite_reach`: a suite whose closure reads
//! another suite's own script reaches it; run_suites refuses by the same closure, walked in-process
//! by [`closures`]), with a LEFT_OUT line each; then the hold's line and the landing verdict ("Landing during a hold",
//! `apply_hold`): VERDICT_WAITS when the diff touches a Kit file, Plan.luau, studio/context/ or studio/build/, show
//! data (the folders SHOW_GENERATOR's GENERATED_SINKS names, and the manifests in NUMERICS_TOOLS), a numerics input or
//! a Rust file a left-out suite builds (`held_builds`: the generator of what a held suite checks), or when the answer is the full suite and the hold holds a suite; else VERDICT_LANDS. The first line stays a ready
//! run line. A hold file that can't be read is an error (exit UNREADABLE_EXIT).
//!
//! `--reach <suite>...` prints, for each named suite discovery finds, one line: its name, then each suite it reaches,
//! sorted, tab-separated. It takes neither a base nor `--files`.
//!
//! Its output was byte-identical to the Python tool it replaced (studio/gates/which_suites.py) on the parity corpus;
//! the [`py`] module keeps the CPython behaviour that output depends on. A change to what it selects is proved with
//! [`parity`], which replays the corpus on a reference build and this one and lists every case whose output changed.
//!
//! - [`run`]: a whole run, from the command line to the printed lines;
//! - [`cli`]: argparse's parse of the command line;
//! - [`analyze`]: the pure core, on a [`tree::Tree`] and the changed paths;
//! - [`reads`] and [`suites`]: the transitive read walk and each suite's closure;
//! - [`crates`]: the Rust a suite builds;
//! - [`kitmap`] and [`kitreaders`]: Kit's changed blocks, fields and sections, and the suites that read them;
//! - [`kitvalues`]: Kit's evaluated values at the base and the head, compared;
//! - [`kitrule`] and [`buildread`]: BUILDER.md 3a's narrowing, and what the build reads of Kit;
//! - [`process`]: the process scripts' own tests and smoke run, and the dashboard's suites;
//! - [`report`] and [`numerics`]: the printed lines and the reminders;
//! - [`hold`] and [`holdreport`]: the hold and which_suites under it;
//! - [`discover`]: run_suites' suite discovery (ported from run_suites.py, with tools/dash/ a suite root), and the run
//!   commands past the header it would miss;
//! - [`closures`]: the walk for another tool (run_suites in Rust, `tools/rs/suites`, its one source of discovery,
//!   closures and reach): [`closures::Repo`] (the tree and the suites), [`closures::reach`] (what `--reach` prints)
//!   and [`closures::closures`] (owned closures, with [`consts::FULL_SUITE_FILES`] and [`consts::KIT_FILES`] the
//!   files every suite and every Kit reader runs on);
//! - [`diffs`], [`git`] and [`disk`]: git and file access, kept out of the pure core;
//! - [`py`]: the CPython runtime behaviour the output depends on;
//! - [`parity`]: the replay of the parity corpus on two builds;
//! - [`consts`] and [`patterns`]: the named constants and patterns.

pub mod analyze;
pub mod buildread;
pub mod cli;
pub mod closures;
pub mod consts;
pub mod crates;
pub mod diffs;
pub mod discover;
pub mod disk;
pub mod error;
pub mod git;
pub mod hold;
pub mod holdreport;
pub mod kitmap;
pub mod kitreaders;
pub mod kitrule;
pub mod kitvalues;
pub mod numerics;
pub mod parity;
pub mod patterns;
pub mod process;
pub mod py;
pub mod reads;
pub mod report;
pub mod run;
pub mod suites;
pub mod syspath;
pub mod tree;
