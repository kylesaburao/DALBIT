//! `tools/land.sh --sha <commit or a..b>` end to end on a fixture: a bare origin, a main checkout (where land.sh runs,
//! as the director would) and a worktree on branch `builder` holding three commits (two code files, then a regenerated
//! page), with main moved past the builder's fork point by one commit of its own. Stubs for the gate, which_suites and
//! the suites record their calls and the folder they ran in. The driver sources land.sh's functions (every line before
//! its trap loop) and points its tool constants at the stubs and its landing folder (LAND_SHA_DIR) at the fixture's
//! own, as `land_docs_test` does; the real gate is never run.
//!
//! - `a_single_sha_lands_on_main`: one commit of the builder's branch is cherry-picked onto the moved main and pushed
//!   (origin's main is a new sha holding main's own commit, the picked one and nothing else of the branch), the checks
//!   run once each, and the caller's checkout is as it was.
//! - `a_range_lands_in_order`: `base..second` lands both commits, oldest first.
//! - `a_cherry_pick_conflict_stops_naming_the_files`: main already adds the picked commit's file, so the pick conflicts
//!   and stops at step 1 naming it, with no check run and nothing pushed.
//! - `a_dry_run_pushes_nothing`: the checks run and origin's main stays where it was.
//! - `a_commit_main_already_holds_has_nothing_to_land`: a commit already on origin's main picks to nothing and stops.
//! - `a_generated_page_needs_the_director_unless_cleared`: the same step 2 stop as a branch landing, and `--director`
//!   clears it.
//! - `a_bad_command_line_or_commit_stops`: `--sha` with no value or beside a branch exits 2; a name that is no commit
//!   stops at step 1.
//!
//! Detached verification, interrupted landings, retries and invalid paths preserve caller state and unrelated refs.
//! Run: cargo test -p suites --test land_sha_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

const OLD_FILE: &str = "studio/x/Old.luau";
/// The fixture's .gitignore holds this name: a file only the landing worktree has, which a landing must keep.
const IGNORED_FILE: &str = "cache.ignored";
const UNTRACKED_FILE: &str = "stray.txt";
/// The fixture's landing folder, in its folder, as the driver's LAND_SHA_DIR names it (and the lock and tree in it).
const LAND_DIR: &str = "land-sha";
const LAND_TREE: &str = "tree";
const LAND_LOCK: &str = "lock";
/// How long a test holds the landing lock, and how long it waits for a holder to have taken it.
const LOCK_HOLD_S: &str = "3";
const LOCK_WAIT: Duration = Duration::from_secs(30);
const WAITING_LINE: &str = "waiting: another --sha landing holds ";
/// land.sh's note when the landing worktree lost its git record.
const LOST_NOTE: &str = "cannot verify or reset landing worktree";
const ONE_FILE: &str = "studio/x/One.luau";
const TWO_FILE: &str = "studio/x/Two.luau";
const GENERATED_FILE: &str = "studio/z/Page.luau";
const MAIN_FILE: &str = "studio/y/Main.luau";
const BUILDER: &str = "builder";
const SUBJECT_ONE: &str = "builder: One";
const SUBJECT_TWO: &str = "builder: Two";
const SUBJECT_GENERATED: &str = "builder: Page";
const SUBJECT_MAIN: &str = "main: Main";
const BYSTANDER: &str = "land-sha-999";
/// The stubs that record their calls, each to `<name>.calls` (arguments) and `<name>.pwd` (its folder) in the fixture's
/// folder.
const RECORDED: [&str; 3] = ["gate", "which", "suites"];
/// A TERM during the gate ends a landing with 128 plus the signal's number.
const TERM_EXIT: i32 = 143;
const SIGNAL_WAIT: Duration = Duration::from_secs(60);

/// Sources land.sh's functions, points its tools at the stubs in `$2`, then lands: `zsh -c DRIVER land <land.sh>
/// <stubs> <trap: 0 or 1> <land.sh's arguments>`. With the trap flag the driver installs land.sh's own signal traps.
const DRIVER: &str = r#"
set -u
land_sh=$1 stubs=$2 trapped=$3
shift 3
source =(sed '/^for sig in \$STOP_SIGNALS/,$d' $land_sh)
GATE[1]=$stubs/gate
WHICH=($stubs/which)
RUN_LINE=$stubs/suites
LAND_SHA_DIR=${stubs:h}/land-sha
PLACES=$stubs/places.sh
SHOW_GENERATOR=$stubs/generate.py
RUST_OUTSIDE=$stubs/outside.txt
(( trapped )) && for sig in $STOP_SIGNALS; do trap "on_signal $sig" $sig; done
land "$@"
"#;

/// Each stub's first lines: its arguments appended to `<its name>.calls` and its folder to `<its name>.pwd`.
const RECORD: &str =
    "#!/bin/zsh\nprint -r -- \"$*\" >> ${0:h:h}/${0:t}.calls\nprint -r -- $PWD >> ${0:h:h}/${0:t}.pwd\n";
const GATE_BODY: &str = "print -r -- \"totals: fixture\"\nprint -r -- \"ALL PASS\"\n";
/// A gate that never ends on its own, for the signal test.
const GATE_HANG: &str = "sleep 60\n";
const WHICH_BODY: &str = "print -r -- \"${0:h}/suites --only fixture/tests/run.luau\"\n";
const SUITES_BODY: &str = "print -r -- \"PASS fixture/tests/run.luau\"\nprint -r -- \"DONE 1 passed, 0 failed\"\n";
const PLACES_STUB: &str = "DIR=(\n)\n";

/// One fixture: its folder, the main checkout land.sh runs in, the bare origin, the builder's worktree and the shas.
struct Fixture {
    dir: PathBuf,
    main: PathBuf,
    origin: PathBuf,
    base: String,
    one: String,
    two: String,
    generated: String,
    moved: String,
    state: Vec<String>,
}

/// What a landing printed and how it ended.
struct Landing {
    out: String,
    code: i32,
}

fn land_sh() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../land.sh")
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
        .env("GIT_COMMITTER_EMAIL", "fixture@example.invalid")
        .env_remove("MCHECK_TASK")
        .env_remove("MCHECK_WRITER");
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

/// Commits `path` with `text` in `dir`, as `subject`; its sha.
fn commit(dir: &Path, path: &str, text: &str, subject: &str) -> String {
    write(&dir.join(path), text);
    git(dir, &["add", "-A"]);
    git(dir, &["commit", "-q", "-m", subject]);
    git(dir, &["rev-parse", "HEAD"])
}

/// Main holds one code file; the builder's branch forks there and gains three commits; main then gains one of its own
/// (`moved_path`, with `moved_text`) and pushes it to origin.
fn fixture(name: &str, moved_path: &str, moved_text: &str) -> Fixture {
    let dir = std::env::temp_dir().join(format!("land-sha-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    let main = dir.join("main");
    let origin = dir.join("origin.git");
    let builder = dir.join("builder");
    fs::create_dir_all(&main).unwrap();
    git(&main, &["init", "-q", "-b", "main"]);
    write(&main.join(".gitignore"), &format!("{IGNORED_FILE}\n"));
    let base = commit(&main, OLD_FILE, "--!strict\nreturn 1\n", "base");
    git(&dir, &["init", "-q", "--bare", "-b", "main", origin.to_str().unwrap()]);
    git(&main, &["remote", "add", "origin", origin.to_str().unwrap()]);
    git(&main, &["push", "-q", "origin", "main"]);
    git(&main, &["fetch", "-q", "origin"]);
    git(
        &main,
        &["worktree", "add", "-q", "-b", BUILDER, builder.to_str().unwrap()],
    );
    let one = commit(&builder, ONE_FILE, "--!strict\nreturn 2\n", SUBJECT_ONE);
    let two = commit(&builder, TWO_FILE, "--!strict\nreturn 3\n", SUBJECT_TWO);
    let generated = commit(
        &builder,
        GENERATED_FILE,
        "-- Generated by fixture.py\nreturn {}\n",
        SUBJECT_GENERATED,
    );
    let moved = commit(&main, moved_path, moved_text, SUBJECT_MAIN);
    git(&main, &["push", "-q", "origin", "main"]);
    let stubs = dir.join("stubs");
    stub(&stubs.join("gate"), &format!("{RECORD}{GATE_BODY}"));
    stub(&stubs.join("which"), &format!("{RECORD}{WHICH_BODY}"));
    stub(&stubs.join("suites"), &format!("{RECORD}{SUITES_BODY}"));
    write(&stubs.join("places.sh"), PLACES_STUB);
    write(&stubs.join("generate.py"), "");
    // land.sh's list of the page sources outside tools/rs that its Rust check reads: none in the fixture.
    write(&stubs.join("outside.txt"), "");
    git(&main, &["branch", BYSTANDER, &moved]);
    git(&main, &["branch", "land-sha-unmerged", &generated]);
    write(&main.join(OLD_FILE), "staged");
    git(&main, &["add", OLD_FILE]);
    write(&main.join(OLD_FILE), "unstaged");
    let mut fixture = Fixture {
        state: vec![],
        dir,
        main,
        origin,
        base,
        one,
        two,
        generated,
        moved,
    };
    fixture.state = fixture.caller_state();
    fixture
}

/// A fixture whose main moved by a file of its own.
fn plain(name: &str) -> Fixture {
    fixture(name, MAIN_FILE, "--!strict\nreturn 4\n")
}

impl Fixture {
    fn driver_command(&self, trapped: bool, args: &[&str]) -> Command {
        let stubs = self.dir.join("stubs");
        let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
        let mut cmd = isolated("zsh", &self.main);
        cmd.env("PATH", path)
            .args(["-c", DRIVER, "land"])
            .arg(land_sh())
            .arg(&stubs)
            .arg(if trapped { "1" } else { "0" })
            .args(args);
        cmd
    }

    /// Lands in the main checkout, as the director would.
    fn land(&self, args: &[&str]) -> Landing {
        let out = self.driver_command(false, args).output().unwrap();
        Landing {
            out: String::from_utf8_lossy(&out.stdout).into_owned(),
            code: out.status.code().unwrap_or(-1),
        }
    }

    /// The caller's checkout as a landing must leave it: its branch, HEAD and status.
    fn caller_state(&self) -> Vec<String> {
        vec![
            git(&self.main, &["branch", "--show-current"]),
            git(&self.main, &["rev-parse", "HEAD"]),
            git(&self.main, &["status", "--porcelain"]),
            git(&self.main, &["ls-files", "--stage"]),
            git(&self.main, &["diff"]),
            git(
                &self.main,
                &["for-each-ref", "--format=%(refname) %(objectname)", "refs/heads"],
            ),
        ]
    }

    /// The landing worktree's folder.
    fn tree(&self) -> PathBuf {
        self.dir.join(LAND_DIR).join(LAND_TREE)
    }

    /// The repo's record of the landing worktree.
    fn record(&self) -> PathBuf {
        let common = git(&self.main, &["rev-parse", "--path-format=absolute", "--git-common-dir"]);
        PathBuf::from(common).join("worktrees").join(LAND_TREE)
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

    /// Origin's main subjects, newest first, down to the fixture's first commit.
    fn subjects(&self) -> Vec<String> {
        git(&self.origin, &["log", "--format=%s", &format!("{}..main", self.base)])
            .lines()
            .map(str::to_owned)
            .collect()
    }

    fn origin_has(&self, path: &str) -> bool {
        isolated("git", &self.origin)
            .args(["cat-file", "-e", &format!("main:{path}")])
            .stderr(Stdio::null())
            .status()
            .unwrap()
            .success()
    }

    /// The landing worktree after a landing: every folder a stub ran in is it, its HEAD is detached at origin's main
    /// before the landing (`moved`), it has no change and the repo retains all local branches.
    fn assert_tree_idle(&self, context: &str) {
        let tree = fs::canonicalize(self.tree()).unwrap();
        assert_eq!(self.caller_state(), self.state, "{context}");
        assert_eq!(git(&tree, &["rev-parse", "HEAD"]), self.moved, "{context}: HEAD");
        let attached = isolated("git", &tree)
            .args(["symbolic-ref", "-q", "HEAD"])
            .stdout(Stdio::null())
            .status()
            .unwrap()
            .success();
        assert!(!attached, "{context}: HEAD is on a branch");
        assert_eq!(git(&tree, &["status", "--porcelain"]), "", "{context}: not clean");
        for name in RECORDED {
            let Ok(pwds) = fs::read_to_string(self.dir.join(format!("{name}.pwd"))) else {
                continue;
            };
            for folder in pwds.lines() {
                assert_eq!(
                    fs::canonicalize(folder).unwrap(),
                    tree,
                    "{context}: {name} ran elsewhere"
                );
            }
        }
    }

    fn done(self) {
        assert_eq!(self.caller_state(), self.state);
        fs::remove_dir_all(&self.dir).unwrap();
    }
}

#[test]
fn a_single_sha_lands_on_main() {
    let f = plain("single");
    let before = f.caller_state();
    let origin_before = f.origin_main();
    let landing = f.land(&["--sha", &f.two]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing.out.contains(&format!("LANDED {} on main", f.two)),
        "{}",
        landing.out
    );
    assert_eq!(f.called(), RECORDED, "{}", landing.out);
    assert_eq!(f.subjects(), [SUBJECT_TWO, SUBJECT_MAIN]);
    assert_eq!(git(&f.origin, &["rev-parse", "main^"]), origin_before);
    assert_ne!(f.origin_main(), f.two, "a cherry-pick has a sha of its own");
    assert!(f.origin_has(TWO_FILE) && f.origin_has(MAIN_FILE));
    assert!(!f.origin_has(ONE_FILE), "only the named commit lands");
    assert_eq!(f.caller_state(), before);
    f.assert_tree_idle("single");
    f.done();
}

#[test]
fn a_range_lands_in_order() {
    let f = plain("range");
    let before = f.caller_state();
    let range = format!("{}..{}", f.base, f.two);
    let landing = f.land(&["--sha", &range]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing.out.contains(&format!("LANDED {range} on main")),
        "{}",
        landing.out
    );
    assert_eq!(f.subjects(), [SUBJECT_TWO, SUBJECT_ONE, SUBJECT_MAIN]);
    assert!(f.origin_has(ONE_FILE) && f.origin_has(TWO_FILE) && f.origin_has(MAIN_FILE));
    assert!(!f.origin_has(GENERATED_FILE));
    assert_eq!(
        f.called(),
        RECORDED,
        "the checks run once for the range: {}",
        landing.out
    );
    assert_eq!(f.caller_state(), before);
    f.assert_tree_idle("range");
    f.done();
}

#[test]
fn a_cherry_pick_conflict_stops_naming_the_files() {
    let f = fixture("conflict", ONE_FILE, "--!strict\nreturn 9\n");
    let before = f.caller_state();
    let origin_before = f.origin_main();
    let landing = f.land(&["--sha", &f.one]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(
        landing
            .out
            .lines()
            .any(|l| l.starts_with("STOPPED at step 1: cherry-picking")
                && l.contains(&format!("conflicts in {ONE_FILE}"))),
        "{}",
        landing.out
    );
    assert!(f.called().is_empty(), "stubs called: {:?}", f.called());
    assert_eq!(f.origin_main(), origin_before);
    assert_eq!(f.caller_state(), before);
    f.assert_tree_idle("conflict");
    f.done();
}

#[test]
fn a_dry_run_pushes_nothing() {
    let f = plain("dry");
    let before = f.caller_state();
    let origin_before = f.origin_main();
    let landing = f.land(&["--dry-run", "--sha", &f.two]);
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert!(
        landing
            .out
            .contains(&format!("DRY RUN {}: stopped before the push", f.two)),
        "{}",
        landing.out
    );
    assert_eq!(f.called(), RECORDED, "the checks run on a dry run: {}", landing.out);
    assert_eq!(f.origin_main(), origin_before);
    assert_eq!(f.caller_state(), before);
    f.assert_tree_idle("dry");
    f.done();
}

#[test]
fn a_commit_main_already_holds_has_nothing_to_land() {
    let f = plain("held");
    let origin_before = f.origin_main();
    let landing = f.land(&["--sha", &f.moved]);
    assert_eq!(landing.code, 1, "{}", landing.out);
    assert!(
        landing.out.contains("STOPPED at step 1: nothing to land"),
        "{}",
        landing.out
    );
    assert!(f.called().is_empty(), "stubs called: {:?}", f.called());
    assert_eq!(f.origin_main(), origin_before);
    f.assert_tree_idle("held");
    f.done();
}

#[test]
fn a_generated_page_needs_the_director_unless_cleared() {
    let f = plain("generated");
    let origin_before = f.origin_main();
    let stopped = f.land(&["--sha", &f.generated]);
    assert_eq!(stopped.code, 3, "{}", stopped.out);
    assert!(
        stopped
            .out
            .lines()
            .any(|l| l.starts_with("needs the director: ") && l.contains(GENERATED_FILE)),
        "{}",
        stopped.out
    );
    assert!(f.called().is_empty(), "stubs called: {:?}", f.called());
    assert_eq!(f.origin_main(), origin_before);
    f.assert_tree_idle("stopped");
    let cleared = f.land(&["--director", "--sha", &f.generated]);
    assert_eq!(cleared.code, 0, "{}", cleared.out);
    assert!(cleared.out.contains("director cleared: "), "{}", cleared.out);
    assert_eq!(f.subjects(), [SUBJECT_GENERATED, SUBJECT_MAIN]);
    f.assert_tree_idle("cleared");
    f.done();
}

#[test]
fn a_bad_command_line_or_commit_stops() {
    let f = plain("usage");
    let origin_before = f.origin_main();
    for args in [
        vec!["--sha"],
        vec!["--sha", BUILDER, "other"],
        vec!["--sha", "x", "--bogus"],
    ] {
        let landing = f.land(&args);
        assert_eq!(landing.code, 2, "{args:?}: {}", landing.out);
        assert!(
            landing.out.starts_with("usage: tools/land.sh"),
            "{args:?}: {}",
            landing.out
        );
    }
    for spec in ["no-such-commit", "no-such..range"] {
        let landing = f.land(&["--sha", spec]);
        assert_eq!(landing.code, 1, "{spec}: {}", landing.out);
        assert!(landing.out.contains("STOPPED at step 1: "), "{spec}: {}", landing.out);
    }
    assert!(f.called().is_empty(), "stubs called: {:?}", f.called());
    assert_eq!(f.origin_main(), origin_before);
    assert!(!f.tree().exists(), "a stop before step 1 makes no landing worktree");
    f.done();
}

#[test]
fn a_signal_leaves_the_landing_tree_detached_and_clean() {
    let f = plain("signal");
    stub(&f.dir.join("stubs/gate"), &format!("{RECORD}{GATE_HANG}"));
    let origin_before = f.origin_main();
    let before = f.caller_state();
    let log = f.dir.join("signal.out");
    let mut child = f
        .driver_command(true, &["--sha", &f.two])
        .stdout(fs::File::create(&log).unwrap())
        .stderr(Stdio::null())
        .spawn()
        .unwrap();
    let started = Instant::now();
    while !f.dir.join("gate.pwd").exists() {
        assert!(started.elapsed() < SIGNAL_WAIT, "the gate never started");
        std::thread::sleep(Duration::from_millis(50));
    }
    let tree = fs::canonicalize(f.tree()).unwrap();
    assert_eq!(git(&tree, &["branch", "--show-current"]), "");
    assert!(tree.join(TWO_FILE).exists());
    Command::new("kill")
        .args(["-TERM", &child.id().to_string()])
        .status()
        .unwrap();
    let code = child.wait().unwrap().code().unwrap_or(-1);
    let out = fs::read_to_string(&log).unwrap();
    assert_eq!(code, TERM_EXIT, "{out}");
    assert!(out.contains("STOPPED by signal SIGTERM"), "{out}");
    assert_eq!(f.origin_main(), origin_before);
    assert_eq!(f.caller_state(), before);
    f.assert_tree_idle("signal");
    f.done();
}

#[test]
fn two_landings_reuse_the_landing_tree() {
    let f = plain("reuse");
    let first = f.land(&["--sha", &f.one]);
    assert_eq!(first.code, 0, "{}", first.out);
    f.assert_tree_idle("first");
    let tree = f.tree();
    write(&tree.join(IGNORED_FILE), "kept");
    write(&tree.join(UNTRACKED_FILE), "removed");
    write(&tree.join(OLD_FILE), "modified");
    git(&tree, &["checkout", "-q", BYSTANDER]);
    let before = f.origin_main();
    let second = f.land(&["--sha", &f.two]);
    assert_eq!(second.code, 0, "{}", second.out);
    assert!(!second.out.contains(WAITING_LINE), "{}", second.out);
    assert_eq!(fs::read_to_string(tree.join(IGNORED_FILE)).unwrap(), "kept");
    assert!(!tree.join(UNTRACKED_FILE).exists());
    assert_eq!(
        fs::read_to_string(tree.join(OLD_FILE)).unwrap(),
        "--!strict\nreturn 1\n"
    );
    assert_eq!(f.subjects(), [SUBJECT_TWO, SUBJECT_ONE, SUBJECT_MAIN]);
    let pwds = fs::read_to_string(f.dir.join("gate.pwd")).unwrap();
    let folders: Vec<_> = pwds.lines().map(|l| fs::canonicalize(l).unwrap()).collect();
    assert_eq!(folders.len(), 2, "{pwds}");
    assert_eq!(folders[0], folders[1], "both landings ran in one folder");
    // the tree is detached at the main the second landing tested, which the first landing pushed
    assert_eq!(git(&tree, &["rev-parse", "HEAD"]), before);
    assert_eq!(git(&tree, &["status", "--porcelain"]), "");
    f.done();
}

#[test]
fn refuses_unverified_paths() {
    for case in ["stray", "foreign", "link", "copied-link"] {
        let f = plain(case);
        let tree = f.tree();
        fs::create_dir_all(tree.parent().unwrap()).unwrap();
        let builder = f.dir.join("builder");
        if case == "link" {
            std::os::unix::fs::symlink(&builder, &tree).unwrap();
        } else {
            fs::create_dir(&tree).unwrap();
            if case == "foreign" {
                git(&tree, &["init", "-q"]);
            }
            if case == "copied-link" {
                fs::copy(builder.join(".git"), tree.join(".git")).unwrap();
            }
        }
        write(&tree.join("junk.txt"), "keep");
        let landing = f.land(&["--sha", &f.two]);
        assert_eq!(landing.code, 1, "{case}: {}", landing.out);
        assert_eq!(fs::read_to_string(tree.join("junk.txt")).unwrap(), "keep");
        assert_eq!(git(&builder, &["rev-parse", "HEAD"]), f.generated);
        assert_eq!(f.origin_main(), f.moved);
        assert!(f.called().is_empty());
        f.done();
    }
}

#[test]
fn rejected_push_retries_with_the_rebased_sha() {
    let f = plain("retry");
    let peer = f.dir.join("peer");
    git(
        &f.dir,
        &["clone", "-q", f.origin.to_str().unwrap(), peer.to_str().unwrap()],
    );
    commit(&peer, "peer.txt", "peer", "concurrent");
    stub(
        &f.main.join(".git/hooks/pre-push"),
        &format!(
            "#!/bin/zsh\nunset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE\ngit -C '{}' push -q origin main || exit 0\n",
            peer.display()
        ),
    );
    let result = f.land(&["--sha", &f.two]);
    assert_eq!(result.code, 0, "{}", result.out);
    assert_eq!(f.subjects(), [SUBJECT_TWO, "concurrent", SUBJECT_MAIN]);
    assert_eq!(fs::read_to_string(f.dir.join("gate.pwd")).unwrap().lines().count(), 1);
    f.assert_tree_idle("retry");
    f.done();
}

#[test]
fn a_second_landing_waits_for_the_lock() {
    let f = plain("wait");
    let land_dir = f.dir.join(LAND_DIR);
    let held = f.dir.join("held");
    let hold = format!(
        "zmodload zsh/system; mkdir -p {dir}; : >> {dir}/{LAND_LOCK}; zsystem flock -f fd {dir}/{LAND_LOCK}; : > {held}; sleep {LOCK_HOLD_S}",
        dir = land_dir.display(),
        held = held.display()
    );
    let mut holder = Command::new("zsh").args(["-c", &hold]).spawn().unwrap();
    let started = Instant::now();
    while !held.exists() {
        assert!(started.elapsed() < LOCK_WAIT, "the holder never took the lock");
        std::thread::sleep(Duration::from_millis(50));
    }
    let landing = f.land(&["--sha", &f.two]);
    holder.wait().unwrap();
    assert_eq!(landing.code, 0, "{}", landing.out);
    assert_eq!(landing.out.matches(WAITING_LINE).count(), 1, "{}", landing.out);
    assert_eq!(f.subjects(), [SUBJECT_TWO, SUBJECT_MAIN]);
    f.assert_tree_idle("wait");
    f.done();
}

#[test]
fn a_tree_that_lost_its_record_is_preserved() {
    let f = plain("record");
    assert_eq!(f.land(&["--sha", &f.one]).code, 0);
    fs::remove_dir_all(f.record()).unwrap();
    write(&f.tree().join(IGNORED_FILE), "keep");
    let second = f.land(&["--sha", &f.two]);
    assert_eq!(second.code, 1, "{}", second.out);
    assert_eq!(fs::read_to_string(f.tree().join(IGNORED_FILE)).unwrap(), "keep");
    assert_eq!(f.subjects(), [SUBJECT_ONE, SUBJECT_MAIN]);
    f.done();
}

#[test]
fn a_record_lost_during_a_landing_is_noted() {
    let f = plain("lost");
    // the gate stub deletes the repo's record of the landing worktree, as something outside the landing might
    stub(
        &f.dir.join("stubs/gate"),
        &format!("{RECORD}rm -rf {}\nprint -r -- \"ALL PASS\"\n", f.record().display()),
    );
    let landing = f.land(&["--dry-run", "--sha", &f.two]);
    assert_eq!(landing.out.matches(LOST_NOTE).count(), 1, "{}", landing.out);
    assert_ne!(landing.code, 0);
    f.done();
}

#[test]
fn refuses_caller_index_override() {
    let f = plain("index");
    let out = f
        .driver_command(false, &["--sha", &f.one])
        .env("GIT_INDEX_FILE", f.main.join(".git/index"))
        .output()
        .unwrap();
    assert!(!out.status.success());
    assert!(!f.tree().exists());
    assert_eq!(f.origin_main(), f.moved);
    f.done();
}
