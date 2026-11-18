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
//! - `main_moved_with_disjoint_code_reruns_nothing`: main gains a code file of its own during the suites, so under the
//!   lock land.sh rebases and pushes on top of it with no which_suites, suites or gate call after the move. Catches a
//!   rerun for moved code, or a stop.
//! - `main_moved_a_file_the_branch_changed_rebases_clean_and_lands`: main edits a code file the branch also edits, in
//!   another hunk, so the rebase merges both and lands with no rerun. Catches a stop on a shared file.
//! - `main_moved_its_baseline_redoes_the_baseline_commit`: main changes the baseline while the branch carries the
//!   landing's baseline commit, so under the lock land.sh drops that commit, rebases, reruns the gate's rebaseline once
//!   and commits again, with no suites: one baseline commit, holding main's entry and the branch's. Catches a stop on
//!   the baseline as a shared file, a redo before the rebase, a suites rerun, or a push of the stale commit.
//! - `a_baseline_only_conflict_takes_mains_and_runs_the_gate_once`: the branch hand-edited the baseline in a commit of
//!   its own and main changed the same line, so the rebase conflicts in the baseline alone; land.sh takes main's,
//!   continues, runs the gate once (no suites) and lands one baseline commit holding main's entry.
//! - `a_baseline_conflict_whose_gate_fails_stops`: the same conflict, but the recomputed gate fails, so the landing
//!   stops at the gate with nothing pushed after main's commit.
//! - `a_conflict_in_another_file_stops_naming_it`: main adds the branch's own code file, so the rebase conflicts in it
//!   and the landing stops at step 4 naming it, with nothing pushed and no rerun.
//! - `main_moved_without_rust_reruns_no_rust_check`: a branch that touches tools/rs/ runs its Rust check (a check.sh
//!   stub the branch carries) once in step 3; main then gains a code file, so nothing reruns under the lock. Catches a
//!   check.sh rerun, and its machine slots held under the lock, whenever main moved at all.
//! - `an_outside_page_on_a_stamped_tree_runs_the_rust_check`: main carries the Rust check and its tools/rs tree has a
//!   stamp, and the branch changes only a page source that RUST_OUTSIDE lists, so step 3 runs the Rust check rather
//!   than skipping it as proved. Catches a stamp of the tools/rs tree taken as proof for a source outside it.
//! - `an_earlier_dry_runs_baseline_commit_is_redone`: a dry run leaves the landing's baseline commit on the branch; the
//!   landing after it finds the baseline unchanged, and when main then moves the baseline it still drops that commit
//!   and redoes it. Catches a baseline commit recognised only when this run made it, which stops as a shared file.
//! - `main_moved_a_shared_doc_rebases_and_lands`: main edits a docs/ .md the branch also edits, in another hunk, so
//!   land.sh rebases (the two edits merge) and pushes with no rerun.
//! - `main_moved_with_docs_only_reruns_nothing`: main gains a docs/ .md commit, so land.sh rebases and pushes with no
//!   gate or suite rerun. Catches a rerun for prose.
//! - `show_data_lands_with_a_note` and `deletes_and_adds_in_one_folder_land_with_a_note`: a range with a show manifest,
//!   and one that deletes a file and adds another in one folder, each print a `note:` line and land, not stop for the
//!   director. A folder that vanishes still stops (land_docs_test's `a_docs_folder_that_vanishes_needs_the_director`).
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
/// What the stubs record: the gate's arguments, one line per call, and the branch as the suites see it.
const GATE_CALLS: &str = "gate.calls";
const SUITES_SEEN: &str = "suites.seen";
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
const MOVE_SHARED_EDIT: &str = "shared-edit";
const MOVE_SHARED_CODE: &str = "shared-code";
/// A docs/ .md on main that the branch and main's MOVE_SHARED_DOC commit each edit in one line, far apart, and a code
/// file the same way for MOVE_SHARED_EDIT.
const SHARED_DOC: &str = "docs/shared.md";
const SHARED_CODE: &str = "studio/x/Shared.luau";
const SHARED_DOC_TEXT: &str = "a\nb\nc\nd\ne\nf\ng\n";
const BRANCH_DOC_TEXT: &str = "a branch\nb\nc\nd\ne\nf\ng\n";
const MERGED_DOC_TEXT: &str = "a branch\nb\nc\nd\ne\nf\ng main";
/// The branch's hand edit of the baseline, which main's MOVE_BASELINE commit changes on the same line.
const BRANCH_BASELINE_TEXT: &str = "{\"studio/x/Old.luau\": 1}\n";
const BASELINE_EDIT_SUBJECT: &str = "feature: baseline edit";
/// A show manifest (land.sh's SHOW_TOOLS folder) the branch adds, and a folder the branch deletes from and adds to.
const SHOW_MANIFEST: &str = "docs/detail-notes/45-precomputed-shows/tools/x_manifest.json";
/// main's own file in MOVE_CODE and MOVE_BASELINE, and the subject of its moving commit (`main: <move>`).
const MAIN_FILE: &str = "studio/y/Main.luau";
const MOVE_SUBJECT: &str = "main: ";
/// land.sh's Rust check as the branch carries it (land.sh runs `./tools/rs/check.sh`): a stub that records `rust` in
/// the order file beside the worktree.
const RUST_CHECK: &str = "tools/rs/check.sh";
const RUST_CHECK_STUB: &str = "#!/bin/zsh\nprint -r -- rust >> ${0:A:h:h:h:h}/order\n";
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
# late-rise: passes until main's file is in the tree (after the catch-up's rebase), then fails like a rise
[[ $FIXTURE_CASE == late-rise && -e studio/y/Main.luau ]] && FIXTURE_CASE=rise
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
  same|ends|late-rise)
    print -r -- '{"studio/x/Old.luau": 2}' > $b
    print -r -- "wrote $b"
    print -r -- "RATCHET DOWN ONLY: no count rose and no new file carries debt; 0 entries lowered"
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

/// which_suites' stub: one listed suite, run through the suites stub beside it.
const WHICH_STUB: &str = r#"#!/bin/zsh
print -r -- which >> ${0:h:h}/order
print -r -- "${0:h}/suites --only fixture/tests/run.luau"
"#;
/// The suites stub: records the branch's last subject and the tree's status, then passes.
const SUITES_STUB: &str = r#"#!/bin/zsh
print -r -- suites >> ${0:h:h}/order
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
  shared-edit) print -l a b c d e f "g main" > studio/x/Shared.luau ;;
  shared-code) print -r -- "return 9" > studio/x/New.luau ;;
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
    stub(&stubs.join("which"), WHICH_STUB);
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
        let stubs = self.dir.join("stubs");
        let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
        let out = isolated("zsh", &self.wt)
            .env("PATH", path)
            .env(CASE_ENV, case)
            .env(QUEUE_ENV, QUEUE_LINE)
            .env(MOVE_ENV, what)
            .env(MOVE_AT_ENV, at)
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

    /// A branch commit that edits the baseline by hand, so main's baseline change conflicts with it.
    fn add_baseline_edit(&self) {
        write(&self.wt.join(BASELINE), BRANCH_BASELINE_TEXT);
        git(&self.wt, &["add", "-A"]);
        git(&self.wt, &["commit", "-q", "-m", BASELINE_EDIT_SUBJECT]);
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

/// No stub ran after main's move beyond the order given: the landing rebased and pushed with no rerun.
#[test]
fn main_moved_with_disjoint_code_reruns_nothing() {
    let f = fixture("moved-code");
    let landing = f.land_moving("same", MOVE_CODE, "suites", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_CODE);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", "move", &f.holder_line()],
        "{}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"], "no gate rerun");
    f.done();
}

#[test]
fn main_moved_a_file_the_branch_changed_rebases_clean_and_lands() {
    let f = shared_fixture("moved-shared-edit", SHARED_CODE);
    let landing = f.land_moving("same", MOVE_SHARED_EDIT, "suites", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_SHARED_EDIT);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", "move", &f.holder_line()],
        "no rerun after the move: {}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline"], "no gate rerun");
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{SHARED_CODE}")]),
        MERGED_DOC_TEXT,
        "both edits"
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
        ["which", "gate", "suites", &f.holder_line(), "move", "gate"],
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
fn main_moved_without_rust_reruns_no_rust_check() {
    let f = fixture("moved-no-rust");
    f.add_rust_check();
    let landing = f.land_moving("same", MOVE_CODE, "suites", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_CODE);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", "move", "rust", &f.holder_line()],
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
        &format!("{proved_sha} fixture\n"),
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
    git(&f.wt, &["commit", "-q", "-m", "feature: shared edit"]);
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
fn a_baseline_only_conflict_takes_mains_and_runs_the_gate_once() {
    let f = fixture("conflict-baseline");
    f.add_baseline_edit();
    let landing = f.land_moving("enter", MOVE_BASELINE, "holder", &[BRANCH]);
    assert_landed_on_the_moved_main(&f, &landing, MOVE_BASELINE);
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move", "gate"],
        "one gate call after the move, no suites: {}",
        landing.out
    );
    assert_eq!(f.gate_calls(), ["--rebaseline", "--rebaseline"]);
    assert_eq!(
        git(&f.origin, &["show", &format!("main:{BASELINE}")]),
        format!("{{\"{NEW_FILE}\": 0, \"{OLD_FILE}\": 1, \"{MAIN_FILE}\": 0}}"),
        "main's entry and the branch's, from the one gate run on the rebased tip"
    );
    assert!(
        landing
            .out
            .contains(&format!("main moved the baseline {BASELINE}: redoing the gate")),
        "{}",
        landing.out
    );
    f.done();
}

#[test]
fn a_baseline_conflict_whose_gate_fails_stops() {
    let f = fixture("conflict-baseline-fails");
    f.add_baseline_edit();
    let landing = f.land_moving("late-rise", MOVE_BASELINE, "holder", &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(
        landing
            .out
            .contains("STOPPED at step 3: code-quality gate failed: 1 FAIL lines, exit 1"),
        "{}",
        landing.out
    );
    assert_eq!(
        f.order(),
        ["which", "gate", "suites", &f.holder_line(), "move", "gate"],
        "{}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["log", "-1", "--format=%s", "main"]),
        format!("{MOVE_SUBJECT}{MOVE_BASELINE}"),
        "nothing pushed after main's commit"
    );
    f.done();
}

#[test]
fn a_conflict_in_another_file_stops_naming_it() {
    let f = fixture("moved-shared-code");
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

/// The landing printed `note:` lines containing `needle` and landed without a stop.
fn assert_noted_and_landed(f: &Fixture, landing: &Landing, needle: &str) {
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing
            .out
            .lines()
            .any(|l| l.starts_with("note: ") && l.contains(needle)),
        "{}",
        landing.out
    );
    assert!(!landing.out.contains("needs the director"), "{}", landing.out);
    assert!(
        landing.out.contains(&format!("LANDED {BRANCH} on main")),
        "{}",
        landing.out
    );
    assert_eq!(
        git(&f.origin, &["rev-parse", "main"]),
        git(&f.wt, &["rev-parse", "HEAD"])
    );
}

#[test]
fn show_data_lands_with_a_note() {
    let f = fixture("show-data");
    write(&f.wt.join(SHOW_MANIFEST), "{}\n");
    git(&f.wt, &["add", "-A"]);
    git(&f.wt, &["commit", "-q", "-m", "feature: show manifest"]);
    let landing = f.land("same", &[BRANCH]);
    assert_noted_and_landed(&f, &landing, &format!("show data: {SHOW_MANIFEST}"));
    f.done();
}

#[test]
fn deletes_and_adds_in_one_folder_land_with_a_note() {
    let f = fixture("delete-add");
    git(&f.wt, &["rm", "-q", OLD_FILE]);
    git(&f.wt, &["commit", "-q", "-m", "feature: delete"]);
    let landing = f.land("same", &[BRANCH]);
    let folder = Path::new(NEW_FILE).parent().unwrap().display().to_string();
    assert_noted_and_landed(&f, &landing, &format!("deletes and adds in {folder}"));
    f.done();
}
