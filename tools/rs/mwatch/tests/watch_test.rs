//! The watcher's passes on a fixture: a bare origin, a main checkout cloned from it, and a pusher clone that lands
//! commits on origin's main, with stubs for which_suites, run_suites and mcheck (the pool hold is left out). The real
//! suites, pool and journals are never touched, and the state lives in the fixture's own git dir.
//!
//! - `the_first_pass_starts_and_an_unmoved_main_idles`, `a_last_sha_git_no_longer_has_starts_again`: no suite runs.
//! - `one_commit_runs_its_suites_from_the_previous_tip`: which_suites gets the previous tip as its base, run_suites
//!   the listed suite with `--known-red` and a log; a pass posts nothing and the state moves to the tip.
//! - `several_commits_are_one_range`: three pushed commits are one run over `<old tip>..<tip>`, and a failure lists
//!   all three.
//! - `a_failure_is_posted_for_the_owner_with_its_log`: the two mcheck calls' arguments (the owner name from the
//!   author, the one-line reason with the FAIL line, the log path and the commit), and the log file holds the run's
//!   output.
//! - `the_full_suite_is_refused_and_posted`: run_suites is never called, one start and one block say the full suite
//!   would be needed, and the state moves on.
//! - `a_force_moved_main_checks_from_its_fork` and `a_main_moved_back_has_nothing_new`.
//! - `no_suites_run_nothing`, `an_unreadable_answer_keeps_the_state`.
//!
//! Run: cargo test -p mwatch --test watch_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

use mwatch::error::WatchError;
use mwatch::pass::{self, Config, Outcome};
use mwatch::{STATE_FILE, short};

/// The file beside the stubs naming the case they play: `pass`, `fail`, `none`, `full` or `bad`.
const CASE_FILE: &str = "case";
/// The suite the which stub lists.
const SUITE: &str = "fixture/run.luau";
/// The failure line the run stub prints.
const FAIL_LINE: &str = "FAIL fixture/run.luau: 1 assertion";
/// which_suites' stub: records its arguments, then plays the case.
const WHICH_STUB: &str = r#"#!/bin/zsh
print -r -- "which $*" >> ${0:h:h}/order
case $(< ${0:h:h}/case) in
  none) print -r -- "no suites to run" ;;
  full) print -r -- "tools/rs/bin/run_suites"; print -r -- "run the full suite: a shared module changed" ;;
  bad) print -r -- "garbage" ;;
  *) print -r -- "tools/rs/bin/run_suites --only fixture/run.luau" ;;
esac
"#;
/// run_suites' stub: records its arguments, then fails in the `fail` case.
const RUN_STUB: &str = r#"#!/bin/zsh
print -r -- "run $*" >> ${0:h:h}/order
if [[ $(< ${0:h:h}/case) == fail ]]; then
  print -r -- "FAIL fixture/run.luau: 1 assertion"
  print -r -- "DONE 0 passed, 1 failed"
  exit 1
fi
print -r -- "DONE 1 passed, 0 failed"
"#;
/// mcheck's stub: records its arguments, one call per line, joined by `|`.
const MCHECK_STUB: &str = "#!/bin/zsh\nprint -r -- \"${(j:|:)@}\" >> ${0:h:h}/mcheck.calls\n";
/// The author of every fixture commit, and its mcheck name.
const AUTHOR: &str = "Fixture Author";
const OWNER: &str = "Fixture-Author";

struct Fixture {
    dir: PathBuf,
    main: PathBuf,
    pusher: PathBuf,
}

fn git(dir: &Path, args: &[&str]) -> String {
    let out = Command::new("git")
        .current_dir(dir)
        .env("GIT_CONFIG_GLOBAL", "/dev/null")
        .env("GIT_CONFIG_NOSYSTEM", "1")
        .env("GIT_AUTHOR_NAME", AUTHOR)
        .env("GIT_AUTHOR_EMAIL", "fixture@example.invalid")
        .env("GIT_COMMITTER_NAME", AUTHOR)
        .env("GIT_COMMITTER_EMAIL", "fixture@example.invalid")
        .args(args)
        .output()
        .unwrap();
    assert!(
        out.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    String::from_utf8(out.stdout).unwrap().trim().to_owned()
}

fn stub(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
    fs::set_permissions(path, fs::Permissions::from_mode(0o755)).unwrap();
}

fn fixture(name: &str) -> Fixture {
    let dir = std::env::temp_dir().join(format!("mwatch-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    let origin = dir.join("origin.git");
    let seed = dir.join("seed");
    fs::create_dir_all(&seed).unwrap();
    git(&seed, &["init", "-q", "-b", "main"]);
    fs::write(seed.join("a.luau"), "return 1\n").unwrap();
    git(&seed, &["add", "-A"]);
    git(&seed, &["commit", "-q", "-m", "base"]);
    let (origin_s, main_s, pusher_s) = (origin.to_str().unwrap(), dir.join("main"), dir.join("pusher"));
    git(&dir, &["clone", "-q", "--bare", seed.to_str().unwrap(), origin_s]);
    git(&dir, &["clone", "-q", origin_s, main_s.to_str().unwrap()]);
    git(&dir, &["clone", "-q", origin_s, pusher_s.to_str().unwrap()]);
    stub(&dir.join("stubs/which"), WHICH_STUB);
    stub(&dir.join("stubs/run"), RUN_STUB);
    stub(&dir.join("stubs/mcheck"), MCHECK_STUB);
    fs::write(dir.join(CASE_FILE), "pass").unwrap();
    Fixture {
        dir,
        main: main_s,
        pusher: pusher_s,
    }
}

impl Fixture {
    fn config(&self) -> Config {
        let stubs = self.dir.join("stubs");
        let tool = |name: &str| vec![stubs.join(name).display().to_string()];
        Config {
            repo: self.main.clone(),
            tree: self.dir.join("watch/tree"),
            state: self.main.join(".git").join(STATE_FILE),
            logs: self.dir.join("watch/logs"),
            which: tool("which"),
            run: tool("run"),
            hold: Vec::new(),
            mcheck: tool("mcheck"),
        }
    }

    /// Lands one commit on origin's main from the pusher: its sha.
    fn land(&self, subject: &str) -> String {
        fs::write(self.pusher.join("a.luau"), format!("return \"{subject}\"\n")).unwrap();
        git(&self.pusher, &["add", "-A"]);
        git(&self.pusher, &["commit", "-q", "-m", subject]);
        git(&self.pusher, &["push", "-q", "origin", "main"]);
        git(&self.pusher, &["rev-parse", "HEAD"])
    }

    /// Moves origin's main to `sha` from the pusher by a forced push.
    fn force_to(&self, sha: &str) {
        git(&self.pusher, &["reset", "-q", "--hard", sha]);
        git(&self.pusher, &["push", "-q", "-f", "origin", "main"]);
    }

    fn lines(&self, name: &str) -> Vec<String> {
        fs::read_to_string(self.dir.join(name))
            .unwrap_or_default()
            .lines()
            .map(str::to_owned)
            .collect()
    }

    fn state(&self) -> String {
        fs::read_to_string(self.main.join(".git").join(STATE_FILE))
            .unwrap()
            .trim()
            .to_owned()
    }

    /// One pass with the stubs playing `case`.
    fn pass_as(&self, case: &str) -> Result<Outcome, WatchError> {
        fs::write(self.dir.join(CASE_FILE), case).unwrap();
        pass::pass(&self.config())
    }

    /// Removes the fixture (the folder holds the watcher's worktree, when a pass made one).
    fn done(self) {
        fs::remove_dir_all(&self.dir).unwrap();
    }
}

/// A fixture whose first pass has recorded origin's main: it and that sha.
fn started(name: &str) -> (Fixture, String) {
    let f = fixture(name);
    let base = git(&f.main, &["rev-parse", "origin/main"]);
    assert_eq!(f.pass_as("pass").unwrap(), Outcome::Started(base.clone()));
    (f, base)
}

#[test]
fn the_first_pass_starts_and_an_unmoved_main_idles() {
    let (f, base) = started("start");
    assert_eq!(f.pass_as("pass").unwrap(), Outcome::Idle(base.clone()));
    assert_eq!(f.pass_as("pass").unwrap().line(), None);
    assert_eq!(f.state(), base);
    assert!(f.lines("order").is_empty());
    f.done();
}

#[test]
fn a_last_sha_git_no_longer_has_starts_again() {
    let (f, _) = started("gone");
    let sha = f.land("second");
    fs::write(f.main.join(".git").join(STATE_FILE), format!("{}\n", "ab".repeat(20))).unwrap();
    assert_eq!(f.pass_as("fail").unwrap(), Outcome::Started(sha.clone()));
    assert_eq!(f.state(), sha);
    assert!(f.lines("order").is_empty());
    f.done();
}

#[test]
fn one_commit_runs_its_suites_from_the_previous_tip() {
    let (f, base) = started("one");
    let sha = f.land("second");
    let range = format!("{}..{}", short(&base), short(&sha));
    assert_eq!(f.pass_as("pass").unwrap(), Outcome::Passed(range));
    let log = f.dir.join("watch/logs").join(format!("{}.run", short(&sha)));
    assert_eq!(
        f.lines("order"),
        [
            format!("which {base}"),
            format!("run --only {SUITE} --known-red --log {}", log.display())
        ]
    );
    assert!(f.lines("mcheck.calls").is_empty());
    assert_eq!(f.state(), sha);
    f.done();
}

#[test]
fn several_commits_are_one_range() {
    let (f, base) = started("several");
    f.land("first change");
    f.land("second change");
    let sha = f.land("third change");
    let outcome = f.pass_as("fail").unwrap();
    assert!(
        matches!(&outcome, Outcome::Failed { range, .. } if *range == format!("{}..{}", short(&base), short(&sha)))
    );
    let order = f.lines("order");
    assert_eq!(order.len(), 2, "{order:?}");
    assert_eq!(order[0], format!("which {base}"));
    let calls = f.lines("mcheck.calls");
    for subject in ["first change", "second change", "third change"] {
        assert!(calls[1].contains(subject), "{calls:?}");
    }
    assert_eq!(f.state(), sha);
    f.done();
}

#[test]
fn a_failure_is_posted_for_the_owner_with_its_log() {
    let (f, base) = started("fail");
    let sha = f.land("club tests: split a suite");
    let range = format!("{}..{}", short(&base), short(&sha));
    let outcome = f.pass_as("fail").unwrap();
    let log = f.dir.join("watch/logs").join(format!("{}.log", short(&sha)));
    assert_eq!(
        outcome,
        Outcome::Failed {
            range: range.clone(),
            owner: OWNER.to_owned(),
            log: log.clone()
        }
    );
    assert!(fs::read_to_string(&log).unwrap().contains(FAIL_LINE));
    let task = format!("watch:{}", short(&sha));
    let calls = f.lines("mcheck.calls");
    assert_eq!(calls.len(), 2, "{calls:?}");
    assert_eq!(
        calls[0],
        format!("start|{task}|--owner|{OWNER}|--title|main {range} fails after its push|--writer|watch")
    );
    let block: Vec<&str> = calls[1].split('|').collect();
    assert_eq!((block[0], block[1]), ("block", task.as_str()));
    assert_eq!(block[3..], ["--writer", "watch"]);
    let reason = block[2];
    assert!(reason.contains(FAIL_LINE), "{reason}");
    assert!(reason.contains(&log.display().to_string()), "{reason}");
    assert!(
        reason.contains(&format!("{} {AUTHOR}: club tests: split a suite", short(&sha))),
        "{reason}"
    );
    assert_eq!(f.state(), sha);
    f.done();
}

#[test]
fn the_full_suite_is_refused_and_posted() {
    let (f, base) = started("full");
    let sha = f.land("shared change");
    let range = format!("{}..{}", short(&base), short(&sha));
    assert_eq!(f.pass_as("full").unwrap(), Outcome::FullNeeded(range));
    assert_eq!(f.lines("order"), [format!("which {base}")]);
    let calls = f.lines("mcheck.calls");
    assert_eq!(calls.len(), 2, "{calls:?}");
    assert!(
        calls[0].starts_with(&format!("start|watch:{}|--owner|{OWNER}|", short(&sha))),
        "{calls:?}"
    );
    assert!(calls[1].contains("the full suite would be needed"), "{calls:?}");
    assert!(calls[1].contains("a shared module changed"), "{calls:?}");
    assert_eq!(f.state(), sha);
    f.done();
}

#[test]
fn a_force_moved_main_checks_from_its_fork() {
    let (f, base) = started("forced");
    let moved = f.land("second");
    assert!(matches!(f.pass_as("pass").unwrap(), Outcome::Passed(_)));
    fs::remove_file(f.dir.join("order")).unwrap();
    // main now runs from the old base on a different line: the old tip is no ancestor of the new one.
    f.force_to(&base);
    let other = f.land("other line");
    assert_ne!(other, moved);
    let range = format!("{}..{}", short(&base), short(&other));
    assert_eq!(f.pass_as("pass").unwrap(), Outcome::Passed(range));
    assert_eq!(f.lines("order")[0], format!("which {base}"));
    assert_eq!(f.state(), other);
    f.done();
}

#[test]
fn a_main_moved_back_has_nothing_new() {
    let (f, base) = started("back");
    f.land("second");
    assert!(matches!(f.pass_as("pass").unwrap(), Outcome::Passed(_)));
    fs::remove_file(f.dir.join("order")).unwrap();
    f.force_to(&base);
    assert_eq!(f.pass_as("pass").unwrap(), Outcome::Rewound(base.clone()));
    assert!(f.lines("order").is_empty());
    assert_eq!(f.state(), base);
    f.done();
}

#[test]
fn no_suites_run_nothing() {
    let (f, base) = started("none");
    let sha = f.land("second");
    let range = format!("{}..{}", short(&base), short(&sha));
    assert_eq!(f.pass_as("none").unwrap(), Outcome::NoSuites(range));
    assert_eq!(f.lines("order"), [format!("which {base}")]);
    assert!(f.lines("mcheck.calls").is_empty());
    assert_eq!(f.state(), sha);
    f.done();
}

#[test]
fn an_unreadable_answer_keeps_the_state() {
    let (f, base) = started("bad");
    f.land("second");
    let err = f.pass_as("bad").unwrap_err();
    assert!(
        matches!(err, WatchError::UnreadablePlan(ref first) if first == "garbage"),
        "{err}"
    );
    assert_eq!(f.state(), base);
    assert!(f.lines("mcheck.calls").is_empty());
    f.done();
}
