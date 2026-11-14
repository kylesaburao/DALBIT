//! `tools/land.sh`'s docs-only landing, end to end on a fixture: a bare origin, a main checkout and a worktree on branch
//! `feature` holding one commit, with stubs for the gate, which_suites, the suites, the hold reader, check.sh's
//! `--touches` question and the landing lock's holder, the recorded ones each recording its calls (the holder prints land.sh's own LANDING_TAKEN and holds until its stdin
//! ends, so the real mhold and the machine's landing queue are never touched). The driver sources land.sh's functions
//! (every line before its trap loop) and points its tool constants at the stubs, as `land_rebaseline_test` does; the
//! real gate and baseline are never run or touched. The summary's two docs-only lines are read from land.sh rather
//! than copied.
//!
//! - `a_docs_only_range_lands_with_no_gate_or_suites`: a range of docs/ .md files lands (origin's main is the branch
//!   head) with no stub called (the landing lock's holder included), and the summary's suites and gate lines say the
//!   range is docs-only.
//! - `a_design_render_range_lands_with_no_gate_or_suites`: a range of only .svg and .png renders under docs/, and one
//!   of a docs/ .md beside a .png render, each lands the same way.
//! - `a_docs_only_dry_run_stops_before_the_push`: the dry run leaves origin's main where it was and calls no stub.
//! - `a_mixed_range_runs_the_gate_and_suites`: one path that is not a docs/ .md, .svg or .png (a docs/ CSV, JSON, HTML
//!   page, tool or script, the root README, a .png at the root or a .svg outside docs/) beside a docs/ .md takes the
//!   full path: the hold reader, which_suites, the gate and the suites run; the dry run takes no landing lock, which
//!   guards only the push.
//! - `a_docs_folder_that_vanishes_needs_the_director`: deleting a docs folder's last file stops at step 2 with
//!   "needs the director", with no stub called and nothing pushed.
//!
//! Run: cargo test -p suites --test land_docs_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

/// land.sh's names for the summary's docs-only lines, whose values the test reads.
const SUITES_KEY: &str = "DOCS_SUITES_LINE=";
const GATE_KEY: &str = "DOCS_GATE_LINE=";
/// The fixture's baseline: a path of the fixture's own, never the gate's.
const BASELINE: &str = "gates/fixture_baseline.json";
const BASELINE_TEXT: &str = "{\"studio/x/Old.luau\": 2}\n";
const OLD_FILE: &str = "studio/x/Old.luau";
/// A docs folder of one file on main, and one that keeps another file.
const LONE_DOC: &str = "docs/lone/only.md";
const KEPT_DOC: &str = "docs/kept/notes.md";
const NEW_DOC: &str = "docs/kept/more.md";
/// A plan's design renders under docs/.
const RENDER_SVG: &str = "docs/detail-notes/fitout/plan.svg";
const RENDER_PNG: &str = "docs/detail-notes/fitout/plan.png";
const BRANCH: &str = "feature";
/// The stubs that record their calls, each to `<name>.calls` in the fixture's folder.
const RECORDED: [&str; 5] = ["gate", "which", "suites", "hold", "landing"];
/// The stubs a code range's dry run calls: every recorded one but the landing lock's holder.
const CHECKS: [&str; 4] = ["gate", "which", "suites", "hold"];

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
LANDING_HOLDER=($stubs/landing)
export LANDING_TAKEN
PLACES=$stubs/places.sh
SHOW_GENERATOR=$stubs/generate.py
RUST_ASK=($stubs/touches)
land "$@"
"#;

/// Each stub's first line: its arguments appended to `<its name>.calls` beside the stubs folder.
const RECORD: &str = "#!/bin/zsh\nprint -r -- \"$*\" >> ${0:h:h}/${0:t}.calls\n";
/// The gate: rewrites the baseline's same bytes and passes, in the gate's own lines.
const GATE_BODY: &str = r#"b=gates/fixture_baseline.json
print -r -- '{"studio/x/Old.luau": 2}' > $b
print -r -- "wrote $b"
print -r -- "RATCHET DOWN ONLY: no count rose and no new file carries debt; 0 entries lowered"
print -r -- "totals: fixture"
print -r -- "ALL PASS"
"#;
/// which_suites: one listed suite, run through the suites stub beside it.
const WHICH_BODY: &str = "print -r -- \"${0:h}/suites --only fixture/tests/run.luau\"\n";
const SUITES_BODY: &str = "print -r -- \"PASS fixture/tests/run.luau\"\nprint -r -- \"DONE 1 passed, 0 failed\"\n";
/// The landing lock's holder: says it holds the lock, and holds it until land.sh ends.
const LANDING_BODY: &str = "print -r -- \"$LANDING_TAKEN\"\ncat > /dev/null\n";
/// No hold.
const HOLD_BODY: &str = "exit 0\n";
/// places.sh's DIR table with no served checkout.
const PLACES_STUB: &str = "DIR=(\n)\n";
/// land.sh's question to check.sh (RUST_ASK, `<from> <to>`): a line when the range changes the fixture's `tools/rs`,
/// as checkset answers for a range with no data map source outside it.
const TOUCHES_STUB: &str = "#!/bin/zsh\ngit diff --name-only $1 $2 -- tools/rs\n";

/// One file the branch's commit changes: written with its text, or deleted.
enum Change<'a> {
    Write(&'a str),
    Delete(&'a str),
}

/// One fixture: its folder, the worktree land.sh runs in and the bare origin.
struct Fixture {
    dir: PathBuf,
    wt: PathBuf,
    origin: PathBuf,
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
/// commit.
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

/// Main holds the baseline, a code file and two docs folders; the branch's one commit makes `changes`.
fn fixture(name: &str, changes: &[Change]) -> Fixture {
    let dir = std::env::temp_dir().join(format!("land-docs-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    let main = dir.join("main");
    let origin = dir.join("origin.git");
    let wt = dir.join("wt");
    fs::create_dir_all(&main).unwrap();
    git(&main, &["init", "-q", "-b", "main"]);
    write(&main.join(BASELINE), BASELINE_TEXT);
    write(&main.join(OLD_FILE), "--!strict\nreturn 1\n");
    write(&main.join(LONE_DOC), "# Lone\n");
    write(&main.join(KEPT_DOC), "# Kept\n");
    git(&main, &["add", "-A"]);
    git(&main, &["commit", "-q", "-m", "base"]);
    git(&dir, &["init", "-q", "--bare", "-b", "main", origin.to_str().unwrap()]);
    git(&main, &["remote", "add", "origin", origin.to_str().unwrap()]);
    git(&main, &["push", "-q", "origin", "main"]);
    git(&main, &["fetch", "-q", "origin"]);
    git(&main, &["worktree", "add", "-q", "-b", BRANCH, wt.to_str().unwrap()]);
    for change in changes {
        match change {
            Change::Write(path) => write(&wt.join(path), "changed\n"),
            Change::Delete(path) => fs::remove_file(wt.join(path)).unwrap(),
        }
    }
    git(&wt, &["add", "-A"]);
    git(&wt, &["commit", "-q", "-m", "feature"]);
    let stubs = dir.join("stubs");
    stub(&stubs.join("gate"), &format!("{RECORD}{GATE_BODY}"));
    stub(&stubs.join("which"), &format!("{RECORD}{WHICH_BODY}"));
    stub(&stubs.join("suites"), &format!("{RECORD}{SUITES_BODY}"));
    stub(&stubs.join("hold"), &format!("{RECORD}{HOLD_BODY}"));
    stub(&stubs.join("landing"), &format!("{RECORD}{LANDING_BODY}"));
    write(&stubs.join("places.sh"), PLACES_STUB);
    write(&stubs.join("generate.py"), "");
    stub(&stubs.join("touches"), TOUCHES_STUB);
    Fixture { dir, wt, origin }
}

impl Fixture {
    fn land(&self, args: &[&str]) -> Landing {
        let stubs = self.dir.join("stubs");
        let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
        let out = isolated("zsh", &self.wt)
            .env("PATH", path)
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

    /// The recording stubs that were called.
    fn called(&self) -> Vec<&'static str> {
        RECORDED
            .into_iter()
            .filter(|name| self.dir.join(format!("{name}.calls")).exists())
            .collect()
    }

    fn origin_main(&self) -> String {
        git(&self.origin, &["rev-parse", "main"])
    }

    fn head(&self) -> String {
        git(&self.wt, &["rev-parse", "HEAD"])
    }

    fn done(self) {
        fs::remove_dir_all(&self.dir).unwrap();
    }
}

/// The summary's suites and gate lines are land.sh's docs-only texts.
fn assert_docs_only_summary(landing: &Landing) {
    let lines: Vec<&str> = landing.out.lines().collect();
    assert!(lines.contains(&constant(SUITES_KEY).as_str()), "{}", landing.out);
    assert!(lines.contains(&constant(GATE_KEY).as_str()), "{}", landing.out);
}

#[test]
fn a_docs_only_range_lands_with_no_gate_or_suites() {
    let f = fixture("lands", &[Change::Write(KEPT_DOC), Change::Write(NEW_DOC)]);
    let landing = f.land(&[BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing.out.contains(&format!("LANDED {BRANCH} on main")),
        "{}",
        landing.out
    );
    assert_docs_only_summary(&landing);
    assert_eq!(landing.out.lines().count(), 5, "five summary lines: {}", landing.out);
    assert!(f.called().is_empty(), "stubs called: {:?}", f.called());
    assert_eq!(f.origin_main(), f.head());
    f.done();
}

#[test]
fn a_design_render_range_lands_with_no_gate_or_suites() {
    let ranges: [(&str, &[&str]); 2] = [
        ("renders", &[RENDER_SVG, RENDER_PNG]),
        ("doc-and-render", &[NEW_DOC, RENDER_PNG]),
    ];
    for (name, paths) in ranges {
        let changes: Vec<Change> = paths.iter().map(|&p| Change::Write(p)).collect();
        let f = fixture(name, &changes);
        let landing = f.land(&[BRANCH]);
        assert_eq!(landing.code, 0, "{name}: {}", landing.out);
        assert!(
            landing.out.contains(&format!("LANDED {BRANCH} on main")),
            "{name}: {}",
            landing.out
        );
        assert_docs_only_summary(&landing);
        assert!(f.called().is_empty(), "{name}: stubs called: {:?}", f.called());
        assert_eq!(f.origin_main(), f.head(), "{name}");
        f.done();
    }
}

#[test]
fn a_docs_only_dry_run_stops_before_the_push() {
    let f = fixture("dry", &[Change::Write(NEW_DOC)]);
    let origin_before = f.origin_main();
    let landing = f.land(&["--dry-run", BRANCH]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing
            .out
            .contains(&format!("DRY RUN {BRANCH}: stopped before the push")),
        "{}",
        landing.out
    );
    assert_docs_only_summary(&landing);
    assert!(f.called().is_empty(), "stubs called: {:?}", f.called());
    assert_eq!(f.origin_main(), origin_before);
    f.done();
}

#[test]
fn a_mixed_range_runs_the_gate_and_suites() {
    let others = [
        ("csv", "docs/x.csv"),
        ("json", "docs/x.json"),
        ("html", "docs/x.html"),
        ("tool", "docs/detail-notes/45-precomputed-shows/tools/generate.py"),
        ("script", "docs/detail-notes/fitout/render.py"),
        ("readme", "README.md"),
        ("root-png", "art.png"),
        ("outside-svg", "studio/x/icon.svg"),
    ];
    for (name, other) in others {
        let f = fixture(
            &format!("mixed-{name}"),
            &[Change::Write(NEW_DOC), Change::Write(other)],
        );
        let landing = f.land(&["--dry-run", BRANCH]);
        assert_eq!(landing.code, 0, "{other}: {}", landing.out);
        assert_eq!(f.called(), CHECKS, "{other}: {}", landing.out);
        assert!(
            landing.out.contains("gate: ALL PASS (baseline unchanged)"),
            "{other}: {}",
            landing.out
        );
        assert!(
            landing.out.contains("suites: 1 passed, 0 failed"),
            "{other}: {}",
            landing.out
        );
        f.done();
    }
}

#[test]
fn a_docs_folder_that_vanishes_needs_the_director() {
    let f = fixture("vanish", &[Change::Delete(LONE_DOC)]);
    let origin_before = f.origin_main();
    let landing = f.land(&[BRANCH]);
    assert_eq!(landing.code, 3, "{}", landing.out);
    assert!(
        landing
            .out
            .lines()
            .any(|l| l.starts_with("needs the director: ") && l.contains("folders vanish: docs/lone")),
        "{}",
        landing.out
    );
    assert!(f.called().is_empty(), "stubs called: {:?}", f.called());
    assert_eq!(f.origin_main(), origin_before);
    f.done();
}
