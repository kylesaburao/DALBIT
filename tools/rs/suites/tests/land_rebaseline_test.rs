//! `tools/land.sh`'s steps 3 and 4 for a code range: the checks (the plan, the gate, the suites) before the machine's
//! landing lock, the gate step, which runs the gate as its downward `--rebaseline` and commits a changed baseline on
//! the branch before the suites, and the catch-up under the lock when main moved, end to end on a fixture: a bare
//! origin, a main checkout and a worktree on branch `feature` holding one commit, with stubs for the gate,
//! which_suites, the suites, the hold reader, mcheck and the landing lock's holder (it prints land.sh's own
//! LANDING_TAKEN and holds until its stdin ends, so the real mhold and the machine's landing queue are never touched).
//! The driver sources land.sh's functions (every line before its trap loop) and points its tool constants at the
//! stubs; the gate keeps land.sh's own arguments, so the stub fails unless it is given `--rebaseline`. The baseline
//! sits at a fixture path, which the stub names in its `wrote` line as the gate does; the real gate and baseline are
//! never run or touched. which_suites, the holder, the gate and the suites each append a line to one order file as
//! they start, and land.sh's texts are read from land.sh rather than copied. The move stub, called by the suites stub
//! or the holder (MOVE_AT_ENV), pushes one commit of main's (MOVE_ENV) to origin once, as another landing would.
//!
//! - `a_code_range_runs_its_checks_before_the_lock`: the holder is called once, as `land <checkout> <branch>`, after
//!   which_suites, the gate and the suites, and land.sh prints its LANDING_TAKEN line. Catches a lock held through the
//!   checks.
//! - `a_holder_that_ends_before_the_lock_stops_at_step_4`: a holder that prints a queue line and ends stops the
//!   landing at step 4 with LANDING_ENDED, its queue line printed and nothing pushed.
//! - `main_moved_with_disjoint_code_reruns_only_the_suites`: main gains a code file of its own during the suites, so
//!   under the lock land.sh rebases and reruns which_suites and the suites, not the gate, then lands on top of it.
//!   Catches a tested main read after the checks (no rerun), a rerun of the gate, or a stop.
//! - `main_moved_with_files_no_suite_reads_reruns_nothing`: main gains a file the which_suites stub selects no suite for
//!   (asked with `--files`), so land.sh rebases and pushes with no rerun. Catches a suites rerun for files no suite reads.
//! - `main_moved_its_baseline_redoes_the_baseline_commit`: main changes the baseline while the branch carries the
//!   landing's baseline commit, so under the lock land.sh drops that commit, rebases, reruns the gate's rebaseline and
//!   commits again: one baseline commit, holding main's entry and the branch's. Catches a stop on the baseline as a
//!   shared file, a redo before the rebase, or a push of the stale commit.
//! - `main_moved_without_rust_reruns_no_rust_check`: a branch that touches tools/rs/ runs its Rust check (a check.sh
//!   stub the branch carries) once in step 3; main then gains a code file outside tools/rs/, so the rerun under the
//!   lock runs which_suites and the suites but not the Rust check. Catches a check.sh rerun, and its machine slots held
//!   under the lock, whenever main moved at all.
//! - `an_outside_page_on_a_stamped_tree_runs_the_rust_check`: main carries the Rust check and its tools/rs tree has a
//!   stamp, and the branch changes only a page source that RUST_OUTSIDE lists, so step 3 runs the Rust check rather
//!   than skipping it as proved. Catches a stamp of the tools/rs tree taken as proof for a source outside it.
//! - `an_earlier_dry_runs_baseline_commit_is_redone`: a dry run leaves the landing's baseline commit on the branch; the
//!   landing after it finds the baseline unchanged, and when main then moves the baseline it still drops that commit
//!   and redoes it. Catches a baseline commit recognised only when this run made it, which stops as a shared file.
//! - `main_moved_a_shared_doc_rebases_and_lands`: main edits a docs/ .md the branch also edits, in another hunk, so
//!   land.sh rebases (the two edits merge) and pushes with no rerun. Catches a stop, or a rerun, on a shared file no
//!   check reads.
//! - `main_moved_a_shared_file_no_suite_reads_rebases_and_lands`: main edits a file the which_suites stub selects no
//!   suite for (outside DOCS_ONLY) that the branch also edits, in another hunk, so land.sh rebases and pushes with no
//!   rerun and says the file overlaps the branch. Catches a stop, or a rerun, on a shared file which_suites says no
//!   suite reads.
//! - `main_moved_a_shared_code_file_reruns_the_gate_and_its_suites_only`: main edits a studio/ .luau the branch also
//!   edits, in another hunk, so land.sh rebases, reruns the gate (its scope holds the merged file), then exactly the
//!   suites `which_suites --files` selects for that file, on the rebased tree, and lands that tree. Catches a stop on
//!   a clean merge, no gate rerun, the branch's whole list rerun, or a push of a tree the suites didn't run on.
//! - `main_moved_a_shared_readme_reruns_only_its_suites_and_no_gate`: the same with studio/Workspace.README.lua, which
//!   the gate doesn't read but a suite does: only that suite reruns, with no gate run.
//! - `main_moved_overlap_and_other_code_reruns_the_branch_list_and_the_overlap_once_each`: main edits the shared file
//!   and adds code of its own, so the branch's list reruns with the overlap's suite added once. Catches the overlap's
//!   suites dropped or run twice.
//! - `a_stamp_that_proves_the_selected_crates_skips_the_rust_check` and
//!   `a_stamp_of_a_subset_or_without_crates_does_not_skip_a_wider_set`: step 3 skips check.sh for a stamp of all crates
//!   or of a superset of the crates `check.sh --select` names, and runs it for a stamp of a subset, of fewer than
//!   `all`, or with no crate set. Catches a narrower proof standing in for a wider one.
//! - `a_pass_stamps_the_crates_it_tested_and_a_partial_pass_stamps_nothing`: a pass writes the tree's own stamp for
//!   `all` and a per-crate-set file otherwise, each with its `crates:` line; a `partial` or `none` pass writes none.
//! - `main_moved_the_rust_workspace_reruns_only_the_meet_crates`, `main_moved_an_unrelated_crate_prints_the_empty_meet_and_lands`,
//!   `main_moved_the_rust_workspace_for_a_branch_with_no_rust_runs_no_meet` and `a_failing_meet_stops_at_step_4`: when
//!   main's commits and the branch both touch tools/rs/, the catch-up runs `check.sh --meet <tested main> <main's tip>
//!   <branch tip>` (the stub records the three shas) in place of the whole check, with no suite or gate rerun, prints
//!   its selection line, and stops on its failure; a branch with no tools/rs/ change runs none. Checkset's own tests
//!   (`checkset/tests/meet.rs`, `select.rs`) hold which crates the meet names.
//! - `both_changed_the_baseline_cleanly_reruns_the_gate_and_no_suite`,
//!   `both_changed_the_baseline_in_conflict_takes_main_s_and_recomputes`,
//!   `the_baseline_and_a_code_overlap_rerun_the_gate_and_the_overlaps_suites` and
//!   `a_recomputed_gate_that_fails_stops_the_landing`: a baseline both changed (the branch's edit in a commit of its
//!   own) rebases as main's version, a conflict confined to it resolving as main's side, and the gate recomputes it
//!   with no suite rerun, or with only the overlap's suites beside a code overlap; a failing recomputation stops.
//! - `main_moved_a_conflicting_code_file_stops`: main adds the branch's own code file, so the rebase conflicts and
//!   the landing stops at step 4 naming the file, with nothing pushed.
//! - `main_moved_with_docs_only_reruns_nothing`: main gains a docs/ .md commit, so land.sh rebases and pushes with no
//!   gate or suite rerun. Catches a rerun for prose.
//! - `a_new_file_at_zero_commits_the_baseline_and_lands`: the rebaseline adds a file at 0 and lowers a count, so one
//!   commit of the baseline alone, BASELINE_SUBJECT naming both files, is on the branch when the suites run, and the
//!   push carries it to origin's main.
//! - `a_rise_stops_at_the_gate_with_no_commit` and `new_file_debt_stops_at_the_gate_with_no_commit`: the rebaseline
//!   fails, so land.sh prints its FAIL line, stops at step 3, commits nothing and runs no suite.
//! - `an_unchanged_baseline_makes_no_commit`: the rebaseline rewrites the same bytes, so the dry run goes on with no
//!   commit.
//!
//! Run: cargo test -p suites --test land_rebaseline_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

/// land.sh's names for the texts the test reads: the baseline commit's subject, the holder's taken line and the stop
/// when the holder ends first.
const SUBJECT_KEY: &str = "BASELINE_SUBJECT=";
const TAKEN_KEY: &str = "LANDING_TAKEN=";
const ENDED_KEY: &str = "LANDING_ENDED=";
/// The fixture's baseline: a path of the fixture's own, never the gate's.
const BASELINE: &str = "gates/fixture_baseline.json";
const BASELINE_TEXT: &str = "{\"studio/x/Old.luau\": 2}\n";
const OLD_FILE: &str = "studio/x/Old.luau";
const NEW_FILE: &str = "studio/x/New.luau";
const BRANCH: &str = "feature";
const FEATURE_SUBJECT: &str = "feature: New";
/// The subject of the branch commit that edits the shared file (shared_fixture).
const FEATURE_SUBJECT_SHARED: &str = "feature: shared file";
/// What the stubs record: the gate's arguments, one line per call, and the branch as the suites see it.
const GATE_CALLS: &str = "gate.calls";
const SUITES_SEEN: &str = "suites.seen";
/// The suites stub's arguments, one line per run.
const SUITES_ARGS: &str = "suites.args";
/// The stubs' start lines, in order: which_suites, the holder (with its arguments), the gate and the suites.
const ORDER: &str = "order";
/// The holder's case that prints a queue line (given in QUEUE_ENV) and ends before it holds the lock.
const ENDS_CASE: &str = "ends";
const QUEUE_ENV: &str = "FIXTURE_QUEUE_LINE";
const QUEUE_LINE: &str = "landing queue: position 2 of 2, held by 1 /fixture/other other";
/// The case the gate stub plays.
const CASE_ENV: &str = "FIXTURE_CASE";
/// What main's moving commit changes (MOVE_DOCS, MOVE_CODE or MOVE_BASELINE), and the stub that makes it (`suites` or
/// `holder`).
const MOVE_ENV: &str = "FIXTURE_MOVE";
const MOVE_AT_ENV: &str = "FIXTURE_MOVE_AT";
const MOVE_DOCS: &str = "docs";
const MOVE_CODE: &str = "code";
const MOVE_BASELINE: &str = "baseline";
const MOVE_SHARED_DOC: &str = "shared-doc";
const MOVE_SHARED_CODE: &str = "shared-code";
const MOVE_SHARED_CODE_CLEAN: &str = "shared-code-clean";
const MOVE_SHARED_UNREAD: &str = "shared-unread";
const MOVE_SHARED_README: &str = "shared-readme";
const MOVE_RUST_OTHER: &str = "rust-other";
const MOVE_SHARED_BASELINE: &str = "shared-baseline";
const MOVE_SHARED_BASELINE_CONFLICT: &str = "shared-baseline-conflict";
const MOVE_SHARED_BASELINE_AND_CODE: &str = "shared-baseline-and-code";
const MOVE_SHARED_AND_CODE: &str = "shared-and-code";
const MOVE_UNREAD: &str = "unread";
/// A file outside DOCS_ONLY that the which_suites stub selects no suite for.
const UNREAD_FILE: &str = "tools/unread.csv";
/// A file on main that the branch and main's MOVE_SHARED_ commit each edit in one line, far apart: a docs/ .md, a
/// studio/ .luau and a file outside DOCS_ONLY that the which_suites stub selects no suite for.
const SHARED_DOC: &str = "docs/shared.md";
const SHARED_CODE: &str = "studio/x/Shared.luau";
const README_FILE: &str = "studio/Workspace.README.lua";
const SHARED_DOC_TEXT: &str = "a\nb\nc\nd\ne\nf\ng\n";
const BRANCH_DOC_TEXT: &str = "a branch\nb\nc\nd\ne\nf\ng\n";
const MERGED_DOC_TEXT: &str = "a branch\nb\nc\nd\ne\nf\ng main";
/// main's own file in MOVE_CODE and MOVE_BASELINE, and the subject of its moving commit (`main: <move>`).
const MAIN_FILE: &str = "studio/y/Main.luau";
const MOVE_SUBJECT: &str = "main: ";
/// land.sh's Rust check as the branch carries it (land.sh runs `./tools/rs/check.sh`): a stub that records `rust` in
/// the order file beside the worktree.
const RUST_CHECK: &str = "tools/rs/check.sh";
const RUST_CHECK_STUB: &str = r#"#!/bin/zsh
root=${0:A:h:h:h:h}
case ${1-} in
  --select)
    print -r -- "check.sh: testing fixture (selected)"
    print -r -- "check.sh: crates: ${FIXTURE_CRATES:-all}"
    ;;
  --meet)
    print -r -- rust-meet >> $root/order
    print -r -- "$*" >> $root/rust.args
    [[ -n ${FIXTURE_MEET_FAIL:-} ]] && { print -r -- "check.sh: FAIL at test"; exit 101 }
    print -r -- "${FIXTURE_MEET_LINE:-check.sh: testing nothing (meet: fixture)}"
    print -r -- "check.sh: PASS"
    ;;
  *)
    print -r -- rust >> $root/order
    print -r -- "check.sh: testing fixture (run)"
    print -r -- "check.sh: crates: ${FIXTURE_CRATES:-all}"
    print -r -- "test result: ok. fixture"
    print -r -- "check.sh: PASS"
    ;;
esac
"#;
/// The environment the check.sh stub reads: the crates its selection and its runs name, the line its meet prints, and
/// whether its meet fails.
const CRATES_ENV: &str = "FIXTURE_CRATES";
const MEET_LINE_ENV: &str = "FIXTURE_MEET_LINE";
const MEET_FAIL_ENV: &str = "FIXTURE_MEET_FAIL";
/// What the stub's meet records: its arguments, one line per call.
const RUST_ARGS: &str = "rust.args";
const RUST_SUBJECT: &str = "feature: rust check";
/// land.sh's stamps' folder name and its summary text for a skipped Rust check.
const STAMPS_KEY: &str = "PROVED_STAMPS=";
const PROVED_KEY: &str = "PROVED_AT=";
/// A page source outside tools/rs, listed in the fixture's RUST_OUTSIDE.
const OUTSIDE_PAGE: &str = "docs/page/page.js";

/// Sources land.sh's functions, points its tools at the stubs in `$2`, then lands: `zsh -c DRIVER land <land.sh>
/// <stubs> <land.sh's arguments>`.
const DRIVER: &str = r#"
set -u
land_sh=$1 stubs=$2
shift 2
source =(sed '/^for sig in \$STOP_SIGNALS/,$d' $land_sh)
GATE[1]=$stubs/gate
WHICH=($stubs/which)
RUN_LINE=$stubs/suites
HOLD_READER=($stubs/hold)
CHECK=($stubs/mcheck)
LANDING_HOLDER=($stubs/landing)
export LANDING_TAKEN
PLACES=$stubs/places.sh
SHOW_GENERATOR=$stubs/generate.py
RUST_OUTSIDE=$stubs/outside.txt
land "$@"
"#;

/// The gate stub: records its arguments, then plays the case in FIXTURE_CASE in the gate's own lines.
const GATE_STUB: &str = r#"#!/bin/zsh
print -r -- gate >> ${0:h:h}/order
print -r -- "$*" >> ${0:h:h}/gate.calls
[[ "$*" == --rebaseline ]] || { print -r -- "FAIL stub: given '$*', not --rebaseline"; exit 2 }
b=gates/fixture_baseline.json
case $FIXTURE_CASE in
  enter)
    print -r -- "ADDED studio/x/New.luau"
    # main's own file keeps its entry, as the real gate measures the tree it is given
    main_entry=""
    [[ -e studio/y/Main.luau ]] && main_entry=', "studio/y/Main.luau": 0'
    print -r -- "{\"studio/x/New.luau\": 0, \"studio/x/Old.luau\": 1$main_entry}" > $b
    print -r -- "wrote $b"
    print -r -- "RATCHET DOWN ONLY: no count rose and no new file carries debt; 1 entries lowered"
    print -r -- "  lowered studio/x/Old.luau literals 2 -> 1"
    ;;
  same|ends)
    print -r -- '{"studio/x/Old.luau": 2}' > $b
    print -r -- "wrote $b"
    print -r -- "RATCHET DOWN ONLY: no count rose and no new file carries debt; 0 entries lowered"
    ;;
  redo-rise)
    if (( $(wc -l < ${0:h:h}/gate.calls) >= 2 )); then
      print -r -- "FAIL literals studio/x/Old.luau: 2 -> 3"
      print -r -- "1 failures"
      exit 1
    fi
    print -r -- '{"studio/x/Old.luau": 2}' > $b
    print -r -- "wrote $b"
    ;;
  rise|debt)
    if [[ $FIXTURE_CASE == rise ]]; then
      print -r -- "FAIL literals studio/x/Old.luau: 2 -> 3"
    else
      print -r -- "FAIL new-debt studio/x/New.luau: new file carries debt literals 1"
    fi
    print -r -- "$b NOT written: --rebaseline only lowers counts, and the failures above would not"
    print -r -- "totals: fixture"
    print -r -- "1 failures"
    exit 1
    ;;
esac
print -r -- "totals: fixture"
print -r -- "ALL PASS"
"#;

/// which_suites' stub: one listed suite, run through the suites stub beside it. `--files` selects per path: nothing
/// for UNREAD_FILE, the shared code file's own suite, the README's own suite, else the listed one.
const WHICH_STUB: &str = r#"#!/bin/zsh
if [[ ${1-} == --files ]]; then
  shift
  typeset -aU picks
  for f in "$@"; do
    case $f in
      UNREAD_FILE|tools/rs/*) ;;
      SHARED_CODE_FILE) picks+=(fixture/tests/shared.luau) ;;
      README_FILE_NAME) picks+=(fixture/tests/readme.luau) ;;
      *) picks+=(fixture/tests/run.luau) ;;
    esac
  done
  (( $#picks )) || { print -r -- "no suites to run"; exit 0 }
  print -r -- "${0:h}/suites ${(j: :)${picks/#/--only }}"
  exit 0
fi
print -r -- which >> ${0:h:h}/order
print -r -- "${0:h}/suites --only fixture/tests/run.luau"
"#;
/// The suites stub: records the branch's last subject and the tree's status, then passes.
const SUITES_STUB: &str = r#"#!/bin/zsh
print -r -- suites >> ${0:h:h}/order
print -r -- "$*" >> ${0:h:h}/suites.args
${0:h}/move suites
{ git log -1 --format=%s; git status --porcelain } > ${0:h:h}/suites.seen
print -r -- "PASS fixture/tests/run.luau"
print -r -- "DONE 1 passed, 0 failed"
"#;
/// The landing lock's holder: records its arguments, then says it holds the lock and holds it until land.sh ends, or
/// in the `ends` case prints FIXTURE_QUEUE_LINE and ends.
const LANDING_STUB: &str = r#"#!/bin/zsh
print -r -- "landing $*" >> ${0:h:h}/order
if [[ $FIXTURE_CASE == ends ]]; then
  print -r -- "$FIXTURE_QUEUE_LINE"
  exit 0
fi
${0:h}/move holder
print -r -- "$LANDING_TAKEN"
cat > /dev/null
"#;
/// Moves origin's main once, when called by the stub FIXTURE_MOVE_AT names: one commit from the fixture's main
/// checkout, `main: <FIXTURE_MOVE>`, of a docs/ .md, a code file of main's own, or that file with its baseline entry.
/// Its git output goes nowhere, since the holder's stdout is land.sh's coprocess pipe.
const MOVE_STUB: &str = r#"#!/bin/zsh
root=${0:h:h}
[[ -n ${FIXTURE_MOVE:-} && $1 == ${FIXTURE_MOVE_AT:-} && ! -e $root/moved ]] || exit 0
: > $root/moved
print -r -- move >> $root/order
cd $root/main
case $FIXTURE_MOVE in
  docs) mkdir -p docs; print -r -- notes > docs/notes.md ;;
  shared-doc) print -l a b c d e f "g main" > docs/shared.md ;;
  unread) mkdir -p tools; print -r -- "a,b" > tools/unread.csv ;;
  shared-code) print -r -- "return 9" > studio/x/New.luau ;;
  shared-code-clean) print -l a b c d e f "g main" > studio/x/Shared.luau ;;
  shared-unread) print -l a b c d e f "g main" > tools/unread.csv ;;
  rust-other) mkdir -p tools/rs/other/src; print -r -- "x" > tools/rs/other/src/lib.rs ;;
  shared-baseline) print -l a b c d e f "g main" > gates/fixture_baseline.json ;;
  shared-baseline-conflict) print -l "a main" b c d e f g > gates/fixture_baseline.json ;;
  shared-baseline-and-code)
    print -l a b c d e f "g main" > gates/fixture_baseline.json
    print -l a b c d e f "g main" > studio/x/Shared.luau
    ;;
  shared-readme) print -l a b c d e f "g main" > studio/Workspace.README.lua ;;
  shared-and-code)
    print -l a b c d e f "g main" > studio/x/Shared.luau
    mkdir -p studio/y; print -r -- "return 3" > studio/y/Main.luau
    ;;
  code) mkdir -p studio/y; print -r -- "return 3" > studio/y/Main.luau ;;
  baseline)
    mkdir -p studio/y; print -r -- "return 3" > studio/y/Main.luau
    print -r -- '{"studio/x/Old.luau": 2, "studio/y/Main.luau": 0}' > gates/fixture_baseline.json
    ;;
esac
{ git add -A && git commit -q -m "main: $FIXTURE_MOVE" && git push -q origin main } > /dev/null 2>&1
"#;
/// No hold, and a silent mcheck.
const QUIET_STUB: &str = "#!/bin/zsh\nexit 0\n";
/// places.sh's DIR table with no served checkout.
const PLACES_STUB: &str = "DIR=(\n)\n";

/// One fixture: its folder, the worktree land.sh runs in, the bare origin and main's first commit.
struct Fixture {
    dir: PathBuf,
    wt: PathBuf,
    origin: PathBuf,
    base: String,
}

/// What a landing printed and how it ended.
struct Landing {
    out: String,
    code: i32,
}

/// The real tools/land.sh, beside the workspace `tools/rs`.
fn land_sh() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../land.sh")
}

/// The quoted value on land.sh's line that starts with `key`.
fn constant(key: &str) -> String {
    let text = fs::read_to_string(land_sh()).unwrap();
    let line = text
        .lines()
        .find(|l| l.starts_with(key))
        .unwrap_or_else(|| panic!("land.sh names {key}"));
    let value = line[key.len()..].strip_prefix('"').expect("a quoted value");
    value[..value.find('"').expect("a closing quote")].to_owned()
}

/// `program` in `dir` with git reading no user or system config, so the machine's settings can't change a fixture
/// commit (land.sh's baseline commit included).
fn isolated(program: &str, dir: &Path) -> Command {
    let mut cmd = Command::new(program);
    cmd.current_dir(dir)
        .env("GIT_CONFIG_GLOBAL", "/dev/null")
        .env("GIT_CONFIG_NOSYSTEM", "1")
        .env("GIT_AUTHOR_NAME", "fixture")
        .env("GIT_AUTHOR_EMAIL", "fixture@example.invalid")
        .env("GIT_COMMITTER_NAME", "fixture")
        .env("GIT_COMMITTER_EMAIL", "fixture@example.invalid");
    cmd
}

fn git(dir: &Path, args: &[&str]) -> String {
    let out = isolated("git", dir).args(args).output().unwrap();
    assert!(
        out.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    String::from_utf8(out.stdout).unwrap().trim_end().to_owned()
}

fn write(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

fn stub(path: &Path, text: &str) {
    write(path, text);
    fs::set_permissions(path, fs::Permissions::from_mode(0o755)).unwrap();
}

fn fixture(name: &str) -> Fixture {
    let dir = std::env::temp_dir().join(format!("land-rebaseline-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    let main = dir.join("main");
    let origin = dir.join("origin.git");
    let wt = dir.join("wt");
    fs::create_dir_all(&main).unwrap();
    git(&main, &["init", "-q", "-b", "main"]);
    write(&main.join(BASELINE), BASELINE_TEXT);
    write(&main.join(OLD_FILE), "--!strict\nreturn 1\n");
    git(&main, &["add", "-A"]);
    git(&main, &["commit", "-q", "-m", "base"]);
    let base = git(&main, &["rev-parse", "HEAD"]);
    git(&dir, &["init", "-q", "--bare", "-b", "main", origin.to_str().unwrap()]);
    git(&main, &["remote", "add", "origin", origin.to_str().unwrap()]);
    git(&main, &["push", "-q", "origin", "main"]);
    git(&main, &["fetch", "-q", "origin"]);
    git(&main, &["worktree", "add", "-q", "-b", BRANCH, wt.to_str().unwrap()]);
    write(&wt.join(NEW_FILE), "--!strict\nreturn 2\n");
    git(&wt, &["add", "-A"]);
    git(&wt, &["commit", "-q", "-m", FEATURE_SUBJECT]);
    let stubs = dir.join("stubs");
    stub(&stubs.join("gate"), GATE_STUB);
    stub(
        &stubs.join("which"),
        &WHICH_STUB
            .replace("UNREAD_FILE", UNREAD_FILE)
            .replace("SHARED_CODE_FILE", SHARED_CODE)
            .replace("README_FILE_NAME", README_FILE),
    );
    stub(&stubs.join("suites"), SUITES_STUB);
    stub(&stubs.join("hold"), QUIET_STUB);
    stub(&stubs.join("mcheck"), QUIET_STUB);
    stub(&stubs.join("landing"), LANDING_STUB);
    stub(&stubs.join("move"), MOVE_STUB);
    write(&stubs.join("places.sh"), PLACES_STUB);
    write(&stubs.join("generate.py"), "");
    // land.sh's list of the page sources outside tools/rs that its Rust check reads: none in the fixture.
    write(&stubs.join("outside.txt"), "");
    Fixture { dir, wt, origin, base }
}

impl Fixture {
    fn land(&self, case: &str, args: &[&str]) -> Landing {
        self.land_moving(case, "", "", args)
    }

    /// A landing during which main moves once: `what` (a MOVE_ value) from the stub `at` (`suites` or `holder`).
    fn land_moving(&self, case: &str, what: &str, at: &str, args: &[&str]) -> Landing {
        self.land_with(case, what, at, &[], args)
    }

    /// `land_moving` with more environment for the stubs.
    fn land_with(&self, case: &str, what: &str, at: &str, envs: &[(&str, &str)], args: &[&str]) -> Landing {
        let stubs = self.dir.join("stubs");
        let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
        let out = isolated("zsh", &self.wt)
            .env("PATH", path)
            .env(CASE_ENV, case)
            .env(QUEUE_ENV, QUEUE_LINE)
            .env(MOVE_ENV, what)
            .env(MOVE_AT_ENV, at)
            .envs(envs.iter().copied())
            .env_remove("MCHECK_TASK")
            .env_remove("MCHECK_WRITER")
            .args(["-c", DRIVER, "land"])
            .arg(land_sh())
            .arg(&stubs)
            .args(args)
            .output()
            .unwrap();
        Landing {
            out: String::from_utf8_lossy(&out.stdout).into_owned(),
            code: out.status.code().unwrap_or(-1),
        }
    }

    fn read(&self, name: &str) -> Option<String> {
        fs::read_to_string(self.dir.join(name)).ok()
    }

    /// The lines a stub recorded in `name`, none when it wrote nothing.
    fn lines(&self, name: &str) -> Vec<String> {
        self.read(name).unwrap_or_default().lines().map(str::to_owned).collect()
    }

    /// The suites each run_suites call was given, one entry per run, without the flags land.sh adds.
    fn suite_runs(&self) -> Vec<String> {
        self.lines(SUITES_ARGS)
            .into_iter()
            .map(|l| l.split(" --known-red").next().unwrap_or_default().to_owned())
            .collect()
    }

    fn gate_calls(&self) -> Vec<String> {
        self.lines(GATE_CALLS)
    }

    /// The stubs' start lines, in order.
    fn order(&self) -> Vec<String> {
        self.lines(ORDER)
    }

    /// The holder's start line for this fixture's worktree, as land.sh calls it.
    fn holder_line(&self) -> String {
        let checkout = fs::canonicalize(&self.wt).unwrap();
        format!("landing land {} {BRANCH}", checkout.display())
    }

    /// The branch's subjects beyond main's first commit, newest first.
    fn branch_subjects(&self) -> Vec<String> {
        let log = git(&self.wt, &["log", "--format=%s", &format!("{}..HEAD", self.base)]);
        log.lines().map(str::to_owned).collect()
    }

    fn clean(&self) -> bool {
        git(&self.wt, &["status", "--porcelain"]).is_empty()
    }

    /// A second branch commit that touches tools/rs/: the Rust check's stub.
    fn add_rust_check(&self) {
        stub(&self.wt.join(RUST_CHECK), RUST_CHECK_STUB);
        git(&self.wt, &["add", "-A"]);
        git(&self.wt, &["commit", "-q", "-m", RUST_SUBJECT]);
    }

    fn done(self) {
        fs::remove_dir_all(&self.dir).unwrap();
    }
}

#[test]
fn a_new_file_at_zero_commits_the_baseline_and_lands() {
    let f = fixture("enter");
    let landing = f.land("enter", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing.out.contains(&format!("LANDED {BRANCH} on main")),
        "{}",
        landing.out
    );
    assert!(
        landing.out.contains("gate: ALL PASS (baseline committed at "),
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"]);
    let subject = constant(SUBJECT_KEY);
    assert_eq!(f.branch_subjects(), [subject.clone(), FEATURE_SUBJECT.to_owned()]);
    let body = git(&f.wt, &["log", "-1", "--format=%b"]);
    assert!(body.contains(&format!("entered at 0: {NEW_FILE}")), "{body}");
    assert!(body.contains(&format!("went down: {OLD_FILE}")), "{body}");
    assert_eq!(git(&f.wt, &["show", "--format=", "--name-only", "HEAD"]), BASELINE);
    assert_eq!(
        f.read(SUITES_SEEN).unwrap(),
        format!("{subject}\n"),
        "the suites ran after the commit, clean"
    );
    assert_eq!(
        git(&f.origin, &["rev-parse", "main"]),
        git(&f.wt, &["rev-parse", "HEAD"])
    );
    assert!(f.clean());
    f.done();
}

/// A failing rebaseline: its FAIL line, the step 3 stop, no commit, no suite, nothing pushed.
fn assert_stopped_at_the_gate(case: &str, fail_line: &str) {
    let f = fixture(case);
    let before = git(&f.wt, &["rev-parse", "HEAD"]);
    let origin_before = git(&f.origin, &["rev-parse", "main"]);
    let landing = f.land(case, &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(landing.out.lines().any(|l| l == fail_line), "{}", landing.out);
    assert!(
        landing
            .out
            .contains("STOPPED at step 3: code-quality gate failed: 1 FAIL lines, exit 1"),
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"]);
    assert_eq!(git(&f.wt, &["rev-parse", "HEAD"]), before);
    assert_eq!(f.branch_subjects(), [FEATURE_SUBJECT]);
    assert!(f.read(SUITES_SEEN).is_none(), "no suite runs after a failed gate");
    assert_eq!(git(&f.origin, &["rev-parse", "main"]), origin_before);
    assert!(f.clean());
    f.done();
}

#[test]
fn a_rise_stops_at_the_gate_with_no_commit() {
    assert_stopped_at_the_gate("rise", "FAIL literals studio/x/Old.luau: 2 -> 3");
}

#[test]
fn new_file_debt_stops_at_the_gate_with_no_commit() {
    assert_stopped_at_the_gate(
        "debt",
        "FAIL new-debt studio/x/New.luau: new file carries debt literals 1",
    );
}

#[test]
fn an_unchanged_baseline_makes_no_commit() {
    let f = fixture("same");
    let landing = f.land("same", &["--dry-run", BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing
            .out
            .contains(&format!("DRY RUN {BRANCH}: stopped before the push")),
        "{}",
        landing.out
    );
    assert!(
        landing.out.contains("gate: ALL PASS (baseline unchanged)"),
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"]);
    assert_eq!(f.branch_subjects(), [FEATURE_SUBJECT]);
    assert_eq!(f.read(SUITES_SEEN).unwrap(), format!("{FEATURE_SUBJECT}\n"));
    assert!(f.clean());
    f.done();
}

#[test]
fn a_code_range_runs_its_checks_before_the_lock() {
    let f = fixture("lock");
    let landing = f.land("same", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line()],
        "{}",
        landing.out
    );
    let taken = constant(TAKEN_KEY);
    assert!(landing.out.lines().any(|l| l == taken), "{}", landing.out);
    assert_eq!(
        git(&f.origin, &["rev-parse", "main"]),
        git(&f.wt, &["rev-parse", "HEAD"])
    );
    f.done();
}

#[test]
fn a_holder_that_ends_before_the_lock_stops_at_step_4() {
    let f = fixture(ENDS_CASE);
    let before = git(&f.wt, &["rev-parse", "HEAD"]);
    let origin_before = git(&f.origin, &["rev-parse", "main"]);
    let landing = f.land(ENDS_CASE, &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(landing.out.lines().any(|l| l == QUEUE_LINE), "{}", landing.out);
    let stop = format!("STOPPED at step 4: {} (", constant(ENDED_KEY));
    assert!(landing.out.lines().any(|l| l.starts_with(&stop)), "{}", landing.out);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line()],
        "the checks, then the holder: {}",
        landing.out
    );
    assert_eq!(git(&f.wt, &["rev-parse", "HEAD"]), before);
    assert_eq!(git(&f.origin, &["rev-parse", "main"]), origin_before);
    assert!(f.clean());
    f.done();
}

/// The landing landed: origin's main is the branch head, and main's moving commit (`main: <what>`) is under it.
fn assert_landed_on_the_moved_main(f: &Fixture, landing: &Landing, what: &str) {
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing.out.contains(&format!("LANDED {BRANCH} on main")),
        "{}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["rev-parse", "main"]),
        git(&f.wt, &["rev-parse", "HEAD"])
    );
    let subjects = f.branch_subjects();
    assert_eq!(
        subjects.last().map(String::as_str),
        Some(format!("{MOVE_SUBJECT}{what}").as_str()),
        "main's commit is under the branch: {subjects:?}"
    );
    assert!(f.clean());
}

#[test]
fn main_moved_with_disjoint_code_reruns_only_the_suites() {
    let f = fixture("moved-code");
    let landing = f.land_moving("same", MOVE_CODE, "suites", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_CODE);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", "move", &f.holder_line(), "which", "suites"],
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"], "no gate rerun");
    assert!(
        landing.out.contains(&format!("main moved with code ({MAIN_FILE}...)")),
        "{}",
        landing.out
    );
    f.done();
}

#[test]
fn main_moved_its_baseline_redoes_the_baseline_commit() {
    let f = fixture("moved-baseline");
    let landing = f.land_moving("enter", MOVE_BASELINE, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_BASELINE);
    assert_eq!(
        f.order(),
        [
            "which",
            "gate",
            "suites",
            &f.holder_line(),
            "move",
            "gate",
            "which",
            "suites"
        ],
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline", "--rebaseline"]);
    let subject = constant(SUBJECT_KEY);
    assert_eq!(
        f.branch_subjects(),
        [
            subject.clone(),
            FEATURE_SUBJECT.to_owned(),
            format!("{MOVE_SUBJECT}{MOVE_BASELINE}")
        ],
        "one baseline commit, on the moved main"
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{BASELINE}")]),
        format!("{{\"{NEW_FILE}\": 0, \"{OLD_FILE}\": 1, \"{MAIN_FILE}\": 0}}"),
        "main's entry and the branch's"
    );
    assert_eq!(f.read(SUITES_SEEN).unwrap(), format!("{subject}\n"));
    f.done();
}

#[test]
fn main_moved_with_docs_only_reruns_nothing() {
    let f = fixture("moved-docs");
    let landing = f.land_moving("same", MOVE_DOCS, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_DOCS);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move"],
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"]);
    f.done();
}

#[test]
fn main_moved_with_files_no_suite_reads_reruns_nothing() {
    let f = fixture("moved-unread");
    let landing = f.land_moving("same", MOVE_UNREAD, "suites", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_UNREAD);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", "move", &f.holder_line()],
        "{}",
        landing.out
    );
    assert!(
        landing.out.contains("main moved with files no suite reads"),
        "{}",
        landing.out
    );
    f.done();
}

#[test]
fn main_moved_without_rust_reruns_no_rust_check() {
    let f = fixture("moved-no-rust");
    f.add_rust_check();
    let landing = f.land_moving("same", MOVE_CODE, "suites", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_CODE);
    assert_eq!(
        f.order(),
        [
            "which",
            "gate",
            "suites",
            "move",
            "rust",
            &f.holder_line(),
            "which",
            "suites"
        ],
        "{}",
        landing.out
    );
    f.done();
}

#[test]
fn an_outside_page_on_a_stamped_tree_runs_the_rust_check() {
    let f = fixture("outside-stamped");
    let main = f.dir.join("main");
    stub(&main.join(RUST_CHECK), RUST_CHECK_STUB);
    git(&main, &["add", "-A"]);
    git(&main, &["commit", "-q", "-m", "main: rust check"]);
    git(&main, &["push", "-q", "origin", "main"]);
    let rust_tree = git(
        &main,
        &[
            "rev-parse",
            &format!("HEAD:{}", Path::new(RUST_CHECK).parent().unwrap().display()),
        ],
    );
    let common = git(&main, &["rev-parse", "--path-format=absolute", "--git-common-dir"]);
    let proved_sha = git(&main, &["rev-parse", "HEAD"]);
    write(
        &Path::new(&common).join(constant(STAMPS_KEY)).join(&rust_tree),
        &format!("{proved_sha} fixture\ncrates: all\n"),
    );
    write(&f.dir.join("stubs").join("outside.txt"), &format!("{OUTSIDE_PAGE}\n"));
    write(&f.wt.join(OUTSIDE_PAGE), "page\n");
    git(&f.wt, &["add", "-A"]);
    git(&f.wt, &["commit", "-q", "-m", "feature: page"]);
    let landing = f.land("same", &["--dry-run", BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(f.order(), ["which", "gate", "suites", "rust"], "{}", landing.out);
    assert!(!landing.out.contains(&constant(PROVED_KEY)), "{}", landing.out);
    f.done();
}

#[test]
fn an_earlier_dry_runs_baseline_commit_is_redone() {
    let f = fixture("dry-then-land");
    let dry = f.land("enter", &["--dry-run", BRANCH]);
    assert_eq!(dry.code, 0, "{}", dry.out);
    let subject = constant(SUBJECT_KEY);
    assert_eq!(f.branch_subjects(), [subject.clone(), FEATURE_SUBJECT.to_owned()]);
    let landing = f.land_moving("enter", MOVE_BASELINE, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_BASELINE);
    assert_eq!(
        f.gate_calls(),
        ["--rebaseline", "--rebaseline", "--rebaseline"],
        "the dry run's gate, the landing's and the redo: {}",
        landing.out
    );
    assert_eq!(
        f.branch_subjects(),
        [
            subject,
            FEATURE_SUBJECT.to_owned(),
            format!("{MOVE_SUBJECT}{MOVE_BASELINE}")
        ],
        "one baseline commit, on the moved main"
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{BASELINE}")]),
        format!("{{\"{NEW_FILE}\": 0, \"{OLD_FILE}\": 1, \"{MAIN_FILE}\": 0}}"),
        "main's entry and the branch's"
    );
    f.done();
}

/// A fixture whose main holds `path` and whose branch edits its first line in a second commit.
fn shared_fixture(name: &str, path: &str) -> Fixture {
    let mut f = fixture(name);
    let main = f.dir.join("main");
    write(&main.join(path), SHARED_DOC_TEXT);
    git(&main, &["add", "-A"]);
    git(&main, &["commit", "-q", "-m", "base: shared file"]);
    git(&main, &["push", "-q", "origin", "main"]);
    f.base = git(&main, &["rev-parse", "HEAD"]);
    git(&f.wt, &["rebase", "-q", "main"]);
    write(&f.wt.join(path), BRANCH_DOC_TEXT);
    git(&f.wt, &["add", "-A"]);
    git(&f.wt, &["commit", "-q", "-m", "feature: shared file"]);
    f
}

#[test]
fn main_moved_a_shared_doc_rebases_and_lands() {
    let f = shared_fixture("moved-shared-doc", SHARED_DOC);
    let landing = f.land_moving("same", MOVE_SHARED_DOC, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_SHARED_DOC);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move"],
        "no rerun: {}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{SHARED_DOC}")]),
        MERGED_DOC_TEXT,
        "both edits"
    );
    f.done();
}

#[test]
fn main_moved_a_shared_file_no_suite_reads_rebases_and_lands() {
    let f = shared_fixture("moved-shared-unread", UNREAD_FILE);
    let landing = f.land_moving("same", MOVE_SHARED_UNREAD, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_SHARED_UNREAD);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move"],
        "no rerun: {}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"], "no gate rerun");
    assert!(
        landing.out.contains(&format!(
            "main moved with files no suite reads ({UNREAD_FILE}...), overlapping this branch's {UNREAD_FILE}..."
        )),
        "{}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{UNREAD_FILE}")]),
        MERGED_DOC_TEXT,
        "both edits"
    );
    f.done();
}

#[test]
fn main_moved_a_shared_code_file_reruns_the_gate_and_its_suites_only() {
    let f = shared_fixture("moved-shared-code-clean", SHARED_CODE);
    let landing = f.land_moving("same", MOVE_SHARED_CODE_CLEAN, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_SHARED_CODE_CLEAN);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move", "gate", "suites"],
        "the overlap's selection, not the range's: {}",
        landing.out
    );
    assert_eq!(
        f.suite_runs(),
        ["--only fixture/tests/run.luau", "--only fixture/tests/shared.luau"],
        "the rerun runs only what --files selects for the shared file"
    );
    assert_eq!(
        f.gate_calls(),
        ["--rebaseline", "--rebaseline"],
        "the gate reruns on the merged file"
    );
    assert!(
        landing.out.contains(&format!(
            "main moved with code ({SHARED_CODE}...), overlapping this branch's {SHARED_CODE}...: rerunning the suites the overlapping files select"
        )),
        "{}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{SHARED_CODE}")]),
        MERGED_DOC_TEXT,
        "both edits"
    );
    assert_eq!(
        f.read(SUITES_SEEN).unwrap(),
        format!("{FEATURE_SUBJECT_SHARED}\n"),
        "the suites ran on the rebased tree that was pushed"
    );
    f.done();
}

#[test]
fn main_moved_a_shared_readme_reruns_only_its_suites_and_no_gate() {
    let f = shared_fixture("moved-shared-readme", README_FILE);
    let landing = f.land_moving("same", MOVE_SHARED_README, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_SHARED_README);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move", "suites"],
        "{}",
        landing.out
    );
    assert_eq!(
        f.suite_runs(),
        ["--only fixture/tests/run.luau", "--only fixture/tests/readme.luau"],
        "only the suites --files selects for the README"
    );
    assert_eq!(
        f.gate_calls(),
        ["--rebaseline"],
        "the README is outside the gate's scope"
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{README_FILE}")]),
        MERGED_DOC_TEXT,
        "both edits"
    );
    f.done();
}

#[test]
fn main_moved_overlap_and_other_code_reruns_the_branch_list_and_the_overlap_once_each() {
    let f = shared_fixture("moved-shared-and-code", SHARED_CODE);
    let landing = f.land_moving("same", MOVE_SHARED_AND_CODE, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_SHARED_AND_CODE);
    assert_eq!(
        f.order(),
        [
            "which",
            "gate",
            "suites",
            &f.holder_line(),
            "move",
            "gate",
            "which",
            "suites"
        ],
        "{}",
        landing.out
    );
    assert_eq!(
        f.suite_runs(),
        [
            "--only fixture/tests/run.luau",
            "--only fixture/tests/run.luau --only fixture/tests/shared.luau"
        ],
        "the branch's list, plus the overlap's suite, each once"
    );
    f.done();
}

#[test]
fn main_moved_a_conflicting_code_file_stops() {
    let f = fixture("moved-conflict");
    let landing = f.land_moving("same", MOVE_SHARED_CODE, "holder", &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    let stop = format!("STOPPED at step 4: the rebase onto the moved origin/main conflicts in {NEW_FILE}; ");
    assert!(landing.out.lines().any(|l| l.starts_with(&stop)), "{}", landing.out);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move"],
        "{}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["log", "-1", "--format=%s", "main"]),
        format!("{MOVE_SUBJECT}{MOVE_SHARED_CODE}"),
        "nothing pushed after main's commit"
    );
    assert!(f.clean());
    f.done();
}

/// The folder of the fixture's proved stamps.
fn stamp_dir(f: &Fixture) -> PathBuf {
    let common = git(&f.wt, &["rev-parse", "--path-format=absolute", "--git-common-dir"]);
    Path::new(&common).join(constant(STAMPS_KEY))
}

/// A dry run of a branch that changes tools/rs/, whose tree has a stamp holding `stamped` (a crates line's value; none
/// writes a stamp with no crate set) when given, and whose check.sh selects `needs`: the order the stubs ran in.
fn stamped_dry_run(name: &str, stamped: Option<&str>, needs: &str) -> (Fixture, Landing) {
    let f = fixture(name);
    f.add_rust_check();
    if let Some(crates) = stamped {
        let tree = git(&f.wt, &["rev-parse", "HEAD:tools/rs"]);
        let sha = git(&f.wt, &["rev-parse", "HEAD"]);
        let text = if crates.is_empty() {
            format!("{sha} fixture\n")
        } else {
            format!("{sha} fixture\ncrates: {crates}\n")
        };
        write(&stamp_dir(&f).join(format!("{tree}.fixture")), &text);
    }
    let landing = f.land_with("same", "", "", &[(CRATES_ENV, needs)], &["--dry-run", BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    (f, landing)
}

#[test]
fn a_stamp_that_proves_the_selected_crates_skips_the_rust_check() {
    for (name, stamped) in [("skip-all", "all"), ("skip-superset", "a b c")] {
        let (f, landing) = stamped_dry_run(name, Some(stamped), "a b");
        assert_eq!(f.order(), ["which", "gate", "suites"], "{stamped}: {}", landing.out);
        let tree = git(&f.wt, &["rev-parse", "HEAD:tools/rs"]);
        assert!(
            landing.out.contains(&format!("{}{tree} (", constant("PROVED_AT="))),
            "{}",
            landing.out
        );
        assert!(landing.out.contains("crates: a b)"), "{}", landing.out);
        f.done();
    }
}

#[test]
fn a_stamp_of_a_subset_or_without_crates_does_not_skip_a_wider_set() {
    for (name, stamped, needs) in [
        ("run-subset", Some("a"), "a b"),
        ("run-all-needed", Some("a b"), "all"),
        ("run-old-stamp", Some(""), "a b"),
    ] {
        let (f, landing) = stamped_dry_run(name, stamped, needs);
        assert_eq!(
            f.order(),
            ["which", "gate", "suites", "rust"],
            "{stamped:?} for {needs}: {}",
            landing.out
        );
        f.done();
    }
}

#[test]
fn a_pass_stamps_the_crates_it_tested_and_a_partial_pass_stamps_nothing() {
    let (f, _) = stamped_dry_run("stamp-set", None, "a b");
    let stamps: Vec<PathBuf> = fs::read_dir(stamp_dir(&f))
        .unwrap()
        .map(|e| e.unwrap().path())
        .collect();
    assert_eq!(stamps.len(), 1, "{stamps:?}");
    let tree = git(&f.wt, &["rev-parse", "HEAD:tools/rs"]);
    let name = stamps[0].file_name().unwrap().to_string_lossy().into_owned();
    assert!(name.starts_with(&format!("{tree}.")), "a crate set's own file: {name}");
    let text = fs::read_to_string(&stamps[0]).unwrap();
    assert_eq!(text.lines().nth(1), Some("crates: a b"), "{text}");
    f.done();
    let (f, _) = stamped_dry_run("stamp-all", None, "all");
    let tree = git(&f.wt, &["rev-parse", "HEAD:tools/rs"]);
    assert!(
        stamp_dir(&f).join(&tree).is_file(),
        "the whole workspace's stamp is the tree's own file"
    );
    f.done();
    for (name, crates) in [("stamp-partial", "partial"), ("stamp-none", "none")] {
        let (f, _) = stamped_dry_run(name, None, crates);
        assert!(!stamp_dir(&f).exists(), "{crates} proves no crate");
        f.done();
    }
}

#[test]
fn main_moved_the_rust_workspace_reruns_only_the_meet_crates() {
    let f = fixture("moved-rust-meet");
    f.add_rust_check();
    let line = "check.sh: testing keepout, planar (meet: fixture)";
    let landing = f.land_with("same", MOVE_RUST_OTHER, "holder", &[(MEET_LINE_ENV, line)], &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_RUST_OTHER);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", "rust", &f.holder_line(), "move", "rust-meet"],
        "no suite or gate rerun, and a meet run in place of the whole check: {}",
        landing.out
    );
    let main_tip = git(&f.wt, &["rev-parse", "HEAD~2"]);
    let head = git(&f.wt, &["rev-parse", "HEAD"]);
    assert_eq!(
        f.lines(RUST_ARGS),
        [format!("--meet {} {main_tip} {head}", f.base)],
        "the tested main, main's tip and the branch's tip"
    );
    assert!(
        landing
            .out
            .contains("main moved the Rust workspace: testing keepout, planar (meet: fixture)"),
        "{}",
        landing.out
    );
    assert!(
        landing.out.contains("check.sh --meet: passed (testing keepout, planar"),
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"]);
    f.done();
}

#[test]
fn main_moved_an_unrelated_crate_prints_the_empty_meet_and_lands() {
    let f = fixture("moved-rust-empty");
    f.add_rust_check();
    let landing = f.land_moving("same", MOVE_RUST_OTHER, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_RUST_OTHER);
    assert!(
        landing
            .out
            .contains("main moved the Rust workspace: testing nothing (meet: fixture)"),
        "{}",
        landing.out
    );
    f.done();
}

#[test]
fn main_moved_the_rust_workspace_for_a_branch_with_no_rust_runs_no_meet() {
    let f = fixture("moved-rust-branch-none");
    let landing = f.land_moving("same", MOVE_RUST_OTHER, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_RUST_OTHER);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move"],
        "{}",
        landing.out
    );
    f.done();
}

#[test]
fn a_failing_meet_stops_at_step_4() {
    let f = fixture("moved-rust-meet-fails");
    f.add_rust_check();
    let landing = f.land_with("same", MOVE_RUST_OTHER, "holder", &[(MEET_FAIL_ENV, "1")], &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(
        landing
            .out
            .lines()
            .any(|l| l.starts_with("STOPPED at step 4: tools/rs/check.sh --meet failed, exit 101 (")),
        "{}",
        landing.out
    );
    assert_ne!(
        git(&f.origin, &["rev-parse", "main"]),
        git(&f.wt, &["rev-parse", "HEAD"])
    );
    f.done();
}

/// A fixture whose main holds the baseline in seven lines and whose branch edits its first line.
fn baseline_fixture(name: &str) -> Fixture {
    shared_fixture(name, BASELINE)
}

#[test]
fn both_changed_the_baseline_cleanly_reruns_the_gate_and_no_suite() {
    let f = baseline_fixture("baseline-clean");
    let landing = f.land_moving("same", MOVE_SHARED_BASELINE, "holder", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move", "gate"],
        "the gate reruns, no suite does: {}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline", "--rebaseline"]);
    assert!(
        landing.out.contains(&format!("both changed the baseline {BASELINE}")),
        "{}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{BASELINE}")]),
        BASELINE_TEXT.trim_end(),
        "the gate's recomputation"
    );
    assert_eq!(
        git(&f.origin, &["rev-parse", "main"]),
        git(&f.wt, &["rev-parse", "HEAD"])
    );
    assert_eq!(f.branch_subjects()[0], constant(SUBJECT_KEY));
    assert!(f.clean());
    f.done();
}

#[test]
fn both_changed_the_baseline_in_conflict_takes_main_s_and_recomputes() {
    let f = baseline_fixture("baseline-conflict");
    let landing = f.land_moving("same", MOVE_SHARED_BASELINE_CONFLICT, "holder", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move", "gate"],
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline", "--rebaseline"]);
    // The branch's baseline-only commit resolves to main's version and drops out; the baseline commit is on top.
    assert_eq!(
        f.branch_subjects(),
        [
            constant(SUBJECT_KEY),
            FEATURE_SUBJECT.to_owned(),
            format!("{MOVE_SUBJECT}{MOVE_SHARED_BASELINE_CONFLICT}")
        ]
    );
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{BASELINE}")]),
        BASELINE_TEXT.trim_end()
    );
    assert!(f.clean());
    f.done();
}

#[test]
fn the_baseline_and_a_code_overlap_rerun_the_gate_and_the_overlaps_suites() {
    let f = fixture("baseline-and-code");
    let main = f.dir.join("main");
    for path in [BASELINE, SHARED_CODE] {
        write(&main.join(path), SHARED_DOC_TEXT);
    }
    git(&main, &["add", "-A"]);
    git(&main, &["commit", "-q", "-m", "base: shared files"]);
    git(&main, &["push", "-q", "origin", "main"]);
    let mut f = f;
    f.base = git(&main, &["rev-parse", "HEAD"]);
    git(&f.wt, &["rebase", "-q", "main"]);
    for path in [BASELINE, SHARED_CODE] {
        write(&f.wt.join(path), BRANCH_DOC_TEXT);
    }
    git(&f.wt, &["add", "-A"]);
    git(&f.wt, &["commit", "-q", "-m", FEATURE_SUBJECT_SHARED]);
    let landing = f.land_moving("same", MOVE_SHARED_BASELINE_AND_CODE, "holder", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move", "gate", "suites"],
        "{}",
        landing.out
    );
    assert_eq!(
        f.suite_runs(),
        ["--only fixture/tests/run.luau", "--only fixture/tests/shared.luau"],
        "only the shared code file's suites"
    );
    assert_eq!(f.gate_calls(), ["--rebaseline", "--rebaseline"]);
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{SHARED_CODE}")]),
        MERGED_DOC_TEXT
    );
    f.done();
}

#[test]
fn a_recomputed_gate_that_fails_stops_the_landing() {
    let f = baseline_fixture("baseline-redo-fails");
    let before = git(&f.origin, &["rev-parse", "main"]);
    let landing = f.land_moving("redo-rise", MOVE_SHARED_BASELINE, "holder", &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(
        landing
            .out
            .contains("STOPPED at step 3: code-quality gate failed: 1 FAIL lines"),
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline", "--rebaseline"]);
    assert_eq!(
        git(&f.origin, &["log", "-1", "--format=%s", "main"]),
        format!("{MOVE_SUBJECT}{MOVE_SHARED_BASELINE}"),
        "nothing pushed after main's commit (was {before})"
    );
    assert!(f.clean(), "the baseline file is restored");
    f.done();
}
