//! `tools/land.sh` for a code range, end to end on a fixture: a bare origin, a main checkout and a worktree on branch
//! `feature` holding one commit, with stubs for the gate, which_suites, the suites and mcheck. The driver sources
//! land.sh's functions (every line before its trap loop) and points its tool constants at the stubs; the gate keeps
//! land.sh's own arguments, so the stub fails unless it is given `--base <the merge-base>`. The real gate, suites and
//! journal are never run or touched. which_suites, the gate, the suites and the Rust check each append a line to one
//! order file as they start. The move stub, called by the suites stub, pushes one commit of main's (MOVE_ENV) to
//! origin once, as another landing would during the checks.
//!
//! - `a_clean_range_checks_once_then_lands`: which_suites, the gate (given `--base` and the merge-base) and the suites
//!   run once each, the push makes origin's main the branch head, and mcheck records the landing (LAND_TASK and the
//!   pushed sha, under the branch's owner).
//! - `main_moved_rebases_and_lands_with_no_rerun`: main gains a code file of its own during the suites, so land.sh
//!   rebases onto it and pushes with no check run again. Catches a rerun after the rebase.
//! - `a_conflict_stops_with_nothing_pushed`: main changes the branch's own file during the suites, so the rebase
//!   conflicts and the landing stops at step 4 naming the file, the rebase aborted and origin's main left as main made it.
//! - `a_rejected_push_fetches_rebases_and_retries`: origin rejects the first push (a pre-receive hook), so land.sh
//!   fetches, rebases and pushes again, and lands.
//! - `a_gate_failure_stops_before_the_suites`: the gate fails, so land.sh prints its FAIL line and stops at step 3
//!   with no suite run and nothing pushed.
//! - `a_dry_run_checks_and_stops_before_the_push`: the checks run and origin's main stays where it was.
//! - `a_rust_range_runs_the_rust_check_once`: a branch that touches tools/rs/ runs its check.sh stub once, after the
//!   suites.
//!
//! Run: cargo test -p suites --test land_flow_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

/// land.sh's names for the texts the test reads: the landing event's task prefix.
const LAND_TASK_KEY: &str = "LAND_TASK=";
const OLD_FILE: &str = "studio/x/Old.luau";
const NEW_FILE: &str = "studio/x/New.luau";
const BRANCH: &str = "feature";
/// What the stubs record: the gate's arguments, mcheck's arguments, one line per call.
const GATE_CALLS: &str = "gate.calls";
const MCHECK_CALLS: &str = "mcheck.calls";
/// The stubs' start lines, in order: which_suites, the gate, the suites and the Rust check.
const ORDER: &str = "order";
/// The case the gate stub plays: `pass` or `rise`.
const CASE_ENV: &str = "FIXTURE_CASE";
/// What main's moving commit changes, made by the suites stub: MOVE_CODE or MOVE_SHARED.
const MOVE_ENV: &str = "FIXTURE_MOVE";
const MOVE_CODE: &str = "code";
const MOVE_SHARED: &str = "shared";
/// main's own file in MOVE_CODE.
const MAIN_FILE: &str = "studio/y/Main.luau";
/// land.sh's Rust check as the branch carries it (land.sh runs `./tools/rs/check.sh`): a stub that records `rust` in
/// the order file beside the worktree.
const RUST_CHECK: &str = "tools/rs/check.sh";
const RUST_CHECK_STUB: &str = "#!/bin/zsh\nprint -r -- rust >> ${0:A:h:h:h:h}/order\n";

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
CHECK=($stubs/mcheck)
PLACES=$stubs/places.sh
SHOW_GENERATOR=$stubs/generate.py
RUST_OUTSIDE=$stubs/outside.txt
land "$@"
"#;

/// The gate stub: records its arguments, fails unless given `--base` and a commit, then plays FIXTURE_CASE in the
/// gate's own lines.
const GATE_STUB: &str = r#"#!/bin/zsh
print -r -- gate >> ${0:h:h}/order
print -r -- "$*" >> ${0:h:h}/gate.calls
[[ $# == 2 && $1 == --base ]] && git cat-file -e "$2^{commit}" || { print -r -- "FAIL stub: given '$*'"; exit 2 }
if [[ $FIXTURE_CASE == rise ]]; then
  print -r -- "FAIL literals studio/x/Old.luau: literals 3 > base 2"
  print -r -- "totals: fixture"
  print -r -- "1 failures"
  exit 1
fi
print -r -- "totals: fixture"
print -r -- "ALL PASS"
"#;
/// which_suites' stub: one listed suite, run through the suites stub beside it.
const WHICH_STUB: &str = r#"#!/bin/zsh
print -r -- which >> ${0:h:h}/order
print -r -- "${0:h}/suites --only fixture/tests/run.luau"
"#;
/// The suites stub: moves main when asked, then passes.
const SUITES_STUB: &str = r#"#!/bin/zsh
print -r -- suites >> ${0:h:h}/order
${0:h}/move
print -r -- "PASS fixture/tests/run.luau"
print -r -- "DONE 1 passed, 0 failed"
"#;
/// mcheck's stub: records its arguments.
const MCHECK_STUB: &str = "#!/bin/zsh\nprint -r -- \"$*\" >> ${0:h:h}/mcheck.calls\n";
/// Moves origin's main once: one commit from the fixture's main checkout, of a code file of main's own or of the
/// branch's own file.
const MOVE_STUB: &str = r#"#!/bin/zsh
root=${0:h:h}
[[ -n ${FIXTURE_MOVE:-} && ! -e $root/moved ]] || exit 0
: > $root/moved
cd $root/main
case $FIXTURE_MOVE in
  code) mkdir -p studio/y; print -r -- "return 3" > studio/y/Main.luau ;;
  shared) print -r -- "return 9" > studio/x/New.luau ;;
esac
{ git add -A && git commit -q -m "main: $FIXTURE_MOVE" && git push -q origin main } > /dev/null 2>&1
"#;
/// origin's pre-receive hook that rejects the first push to it and accepts every later one.
const REJECT_ONCE_HOOK: &str =
    "#!/bin/sh\n[ -e rejected-once ] && exit 0\n: > rejected-once\necho 'fixture: rejected once' >&2\nexit 1\n";
/// places.sh's DIR table with no served checkout.
const PLACES_STUB: &str = "DIR=(\n)\n";

/// One fixture: its folder, the worktree land.sh runs in, the main checkout, the bare origin and main's first commit.
struct Fixture {
    dir: PathBuf,
    wt: PathBuf,
    main: PathBuf,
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
/// commit or a rebase.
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
    let dir = std::env::temp_dir().join(format!("land-flow-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    let main = dir.join("main");
    let origin = dir.join("origin.git");
    let wt = dir.join("wt");
    fs::create_dir_all(&main).unwrap();
    git(&main, &["init", "-q", "-b", "main"]);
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
    git(&wt, &["commit", "-q", "-m", "feature: New"]);
    let stubs = dir.join("stubs");
    stub(&stubs.join("gate"), GATE_STUB);
    stub(&stubs.join("which"), WHICH_STUB);
    stub(&stubs.join("suites"), SUITES_STUB);
    stub(&stubs.join("mcheck"), MCHECK_STUB);
    stub(&stubs.join("move"), MOVE_STUB);
    write(&stubs.join("places.sh"), PLACES_STUB);
    write(&stubs.join("generate.py"), "");
    // land.sh's list of the page sources outside tools/rs that its Rust check reads: none in the fixture.
    write(&stubs.join("outside.txt"), "");
    Fixture {
        dir,
        wt,
        main,
        origin,
        base,
    }
}

impl Fixture {
    fn land(&self, case: &str, args: &[&str]) -> Landing {
        self.land_moving(case, "", args)
    }

    /// A landing during which main moves once, from the suites stub: `what` (a MOVE_ value).
    fn land_moving(&self, case: &str, what: &str, args: &[&str]) -> Landing {
        let stubs = self.dir.join("stubs");
        let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
        let out = isolated("zsh", &self.wt)
            .env("PATH", path)
            .env(CASE_ENV, case)
            .env(MOVE_ENV, what)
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

    /// The lines a stub recorded in `name`, none when it wrote nothing.
    fn lines(&self, name: &str) -> Vec<String> {
        fs::read_to_string(self.dir.join(name))
            .unwrap_or_default()
            .lines()
            .map(str::to_owned)
            .collect()
    }

    fn order(&self) -> Vec<String> {
        self.lines(ORDER)
    }

    fn origin_main(&self) -> String {
        git(&self.origin, &["rev-parse", "main"])
    }

    fn head(&self) -> String {
        git(&self.wt, &["rev-parse", "HEAD"])
    }

    /// Whether origin's main holds `path`.
    fn origin_has(&self, path: &str) -> bool {
        isolated("git", &self.origin)
            .args(["cat-file", "-e", &format!("main:{path}")])
            .status()
            .unwrap()
            .success()
    }

    /// A second branch commit that touches tools/rs/: the Rust check's stub.
    fn add_rust_check(&self) {
        stub(&self.wt.join(RUST_CHECK), RUST_CHECK_STUB);
        git(&self.wt, &["add", "-A"]);
        git(&self.wt, &["commit", "-q", "-m", "feature: rust check"]);
    }

    fn done(self) {
        fs::remove_dir_all(&self.dir).unwrap();
    }
}

fn strings(words: &[&str]) -> Vec<String> {
    words.iter().map(|w| (*w).to_owned()).collect()
}

#[test]
fn a_clean_range_checks_once_then_lands() {
    let f = fixture("clean");
    let landing = f.land("pass", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing.out.contains(&format!("LANDED {BRANCH} on main")),
        "{}",
        landing.out
    );
    assert_eq!(f.order(), strings(&["which", "gate", "suites"]), "{}", landing.out);
    assert_eq!(f.lines(GATE_CALLS), vec![format!("--base {}", f.base)]);
    assert!(landing.out.lines().any(|l| l == "gate: ALL PASS"), "{}", landing.out);
    let head = f.head();
    assert_eq!(f.origin_main(), head);
    let task = format!("{}{head}", constant(LAND_TASK_KEY));
    assert_eq!(
        f.lines(MCHECK_CALLS),
        vec![
            format!("start {task} --owner {BRANCH} --title landed {BRANCH} --writer {BRANCH}"),
            format!("done {task} pass --sha {head} --writer {BRANCH}"),
        ]
    );
    f.done();
}

#[test]
fn main_moved_rebases_and_lands_with_no_rerun() {
    let f = fixture("moved");
    let landing = f.land_moving("pass", MOVE_CODE, &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(f.order(), strings(&["which", "gate", "suites"]), "{}", landing.out);
    assert_eq!(f.origin_main(), f.head());
    assert!(f.origin_has(MAIN_FILE) && f.origin_has(NEW_FILE), "{}", landing.out);
    f.done();
}

#[test]
fn a_conflict_stops_with_nothing_pushed() {
    let f = fixture("conflict");
    let before = f.head();
    let landing = f.land_moving("pass", MOVE_SHARED, &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(
        landing
            .out
            .lines()
            .any(|l| l.starts_with("STOPPED at step 4: rebasing ") && l.contains(NEW_FILE)),
        "{}",
        landing.out
    );
    assert_eq!(f.head(), before, "the rebase is aborted");
    assert_eq!(
        f.origin_main(),
        git(&f.main, &["rev-parse", "HEAD"]),
        "origin's main is main's own"
    );
    assert!(f.lines(MCHECK_CALLS).is_empty());
    f.done();
}

#[test]
fn a_rejected_push_fetches_rebases_and_retries() {
    let f = fixture("retry");
    stub(&f.origin.join("hooks/pre-receive"), REJECT_ONCE_HOOK);
    let landing = f.land("pass", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(f.origin.join("rejected-once").exists(), "the first push was rejected");
    assert_eq!(f.origin_main(), f.head());
    assert_eq!(f.order(), strings(&["which", "gate", "suites"]), "{}", landing.out);
    f.done();
}

#[test]
fn a_gate_failure_stops_before_the_suites() {
    let f = fixture("rise");
    let before = f.origin_main();
    let landing = f.land("rise", &[BRANCH]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(
        landing.out.contains("FAIL literals studio/x/Old.luau"),
        "{}",
        landing.out
    );
    assert!(
        landing
            .out
            .contains("STOPPED at step 3: code-quality gate failed: 1 FAIL lines"),
        "{}",
        landing.out
    );
    assert_eq!(f.order(), strings(&["which", "gate"]));
    assert_eq!(f.origin_main(), before);
    f.done();
}

#[test]
fn a_dry_run_checks_and_stops_before_the_push() {
    let f = fixture("dry");
    let before = f.origin_main();
    let landing = f.land("pass", &["--dry-run", BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing
            .out
            .contains(&format!("DRY RUN {BRANCH}: stopped before the push")),
        "{}",
        landing.out
    );
    assert_eq!(f.order(), strings(&["which", "gate", "suites"]));
    assert_eq!(f.origin_main(), before);
    assert!(f.lines(MCHECK_CALLS).is_empty());
    f.done();
}

#[test]
fn a_rust_range_runs_the_rust_check_once() {
    let f = fixture("rust");
    f.add_rust_check();
    let landing = f.land("pass", &[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(
        f.order(),
        strings(&["which", "gate", "suites", "rust"]),
        "{}",
        landing.out
    );
    assert!(landing.out.contains("tools/rs/check.sh: passed"), "{}", landing.out);
    f.done();
}
