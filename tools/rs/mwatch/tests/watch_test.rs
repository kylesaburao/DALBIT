//! The watcher's passes on a fixture: a bare origin, a main checkout cloned from it (its journals under
//! status/journal), and a pusher clone that lands commits on origin's main, with stubs for which_suites, run_suites and
//! mcheck (the pool hold is left out). The real suites, pool and journals are never touched.
//!
//! - `the_first_pass_starts_and_an_unmoved_main_idles`: the first pass records origin's main and runs nothing; the
//!   next, with no push, is idle.
//! - `a_failing_push_is_reported_to_its_owner`: a push whose suites fail checks in one `watch:<sha>` task under the
//!   watch writer, owned by the landing's writer from the journal and naming its branch, the FAIL line and the log;
//!   the state moves to the pushed sha.
//! - `a_passing_push_reports_nothing` and `a_push_no_suite_reads_runs_nothing`: no check-in, and no suites run when
//!   which_suites lists none.
//!
//! Run: cargo test -p mwatch --test watch_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

use mwatch::pass::{self, Config, JOURNALS, Outcome};

/// The file beside the stubs naming the case they play: `pass`, `fail` or `none`.
const CASE_FILE: &str = "case";
/// which_suites' stub: none in the `none` case, else one suite through the run stub.
const WHICH_STUB: &str = r#"#!/bin/zsh
print -r -- which >> ${0:h:h}/order
if [[ $(< ${0:h:h}/case) == none ]]; then print -r -- "no suites to run"; exit 0; fi
print -r -- "tools/rs/bin/run_suites --only fixture/run.luau"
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
/// mcheck's stub: records its arguments, one call per line.
const MCHECK_STUB: &str = "#!/bin/zsh\nprint -r -- \"$*\" >> ${0:h:h}/mcheck.calls\n";
const OWNER: &str = "b4";
const BRANCH: &str = "b4-thing";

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
        .env("GIT_AUTHOR_NAME", "fixture")
        .env("GIT_AUTHOR_EMAIL", "fixture@example.invalid")
        .env("GIT_COMMITTER_NAME", "fixture")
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
    git(
        &dir,
        &[
            "clone",
            "-q",
            "--bare",
            seed.to_str().unwrap(),
            origin.to_str().unwrap(),
        ],
    );
    let main = dir.join("main");
    let pusher = dir.join("pusher");
    git(&dir, &["clone", "-q", origin.to_str().unwrap(), main.to_str().unwrap()]);
    git(
        &dir,
        &["clone", "-q", origin.to_str().unwrap(), pusher.to_str().unwrap()],
    );
    stub(&dir.join("stubs/which"), WHICH_STUB);
    stub(&dir.join("stubs/run"), RUN_STUB);
    stub(&dir.join("stubs/mcheck"), MCHECK_STUB);
    Fixture { dir, main, pusher }
}

impl Fixture {
    fn config(&self) -> Config {
        let stubs = self.dir.join("stubs");
        Config {
            repo: self.main.clone(),
            tree: self.dir.join("watch/tree"),
            state: self.dir.join("last"),
            logs: self.dir.join("watch/logs"),
            which: vec![stubs.join("which").display().to_string()],
            run: vec![stubs.join("run").display().to_string()],
            hold: Vec::new(),
            mcheck: vec![stubs.join("mcheck").display().to_string()],
        }
    }

    /// Lands one commit on origin's main from the pusher, with the landing's journal events in the main checkout
    /// (as land.sh writes them through mcheck): its sha.
    fn land(&self, file: &str) -> String {
        fs::write(self.pusher.join(file), "return 2\n").unwrap();
        git(&self.pusher, &["add", "-A"]);
        git(&self.pusher, &["commit", "-q", "-m", "land"]);
        git(&self.pusher, &["push", "-q", "origin", "main"]);
        let sha = git(&self.pusher, &["rev-parse", "HEAD"]);
        let journal = self.main.join(JOURNALS).join(format!("{OWNER}.jsonl"));
        fs::create_dir_all(journal.parent().unwrap()).unwrap();
        let lines = format!(
            "{{\"writer\":\"{OWNER}\",\"task\":\"land:{sha}\",\"kind\":\"start\",\"owner\":\"{OWNER}\",\"branch\":\"{BRANCH}\"}}\n\
             {{\"writer\":\"{OWNER}\",\"task\":\"land:{sha}\",\"kind\":\"done\",\"result\":\"pass\",\"sha\":\"{sha}\"}}\n"
        );
        let mut text = fs::read_to_string(&journal).unwrap_or_default();
        text.push_str(&lines);
        fs::write(&journal, text).unwrap();
        sha
    }

    fn lines(&self, name: &str) -> Vec<String> {
        fs::read_to_string(self.dir.join(name))
            .unwrap_or_default()
            .lines()
            .map(str::to_owned)
            .collect()
    }

    fn state(&self) -> String {
        fs::read_to_string(self.dir.join("last")).unwrap().trim().to_owned()
    }

    /// Removes the fixture (the folder holds the watcher's worktree, when a pass made one).
    fn done(self) {
        fs::remove_dir_all(&self.dir).unwrap();
    }
}

/// One pass with the stubs playing `case` (CASE_FILE beside the stubs: `pass`, `fail` or `none`).
fn pass_as(f: &Fixture, case: &str) -> Outcome {
    fs::write(f.dir.join(CASE_FILE), case).unwrap();
    pass::pass(&f.config()).unwrap()
}

#[test]
fn the_first_pass_starts_and_an_unmoved_main_idles() {
    let f = fixture("start");
    let head = git(&f.main, &["rev-parse", "origin/main"]);
    assert_eq!(pass_as(&f, "pass"), Outcome::Started(head.clone()));
    assert_eq!(pass_as(&f, "pass"), Outcome::Idle(head.clone()));
    assert_eq!(f.state(), head);
    assert!(f.lines("order").is_empty());
    f.done();
}

#[test]
fn a_failing_push_is_reported_to_its_owner() {
    let f = fixture("fail");
    pass_as(&f, "pass");
    let sha = f.land("b.luau");
    let outcome = pass_as(&f, "fail");
    let Outcome::Failed { owners, log, .. } = &outcome else {
        panic!("{outcome:?}");
    };
    assert_eq!(owners.len(), 1);
    assert_eq!(
        (owners[0].owner.as_str(), owners[0].branch.as_deref()),
        (OWNER, Some(BRANCH))
    );
    assert_eq!(f.state(), sha);
    let short = &sha[..12];
    let calls = f.lines("mcheck.calls");
    assert_eq!(calls.len(), 2, "{calls:?}");
    assert!(
        calls[0].starts_with(&format!("start watch:{short} --owner {OWNER} --title main ")),
        "{calls:?}"
    );
    assert!(
        calls[0].ends_with(&format!("{OWNER} ({BRANCH}) --writer watch")),
        "{calls:?}"
    );
    assert!(
        calls[1].starts_with(&format!("block watch:{short} suites failed on main ")),
        "{calls:?}"
    );
    assert!(calls[1].contains("FAIL fixture/run.luau: 1 assertion"), "{calls:?}");
    assert!(calls[1].contains(&log.display().to_string()), "{calls:?}");
    let order = f.lines("order");
    assert_eq!(order[0], "which");
    assert!(
        order[1].starts_with("run --only fixture/run.luau --known-red --log "),
        "{order:?}"
    );
    f.done();
}

#[test]
fn a_passing_push_reports_nothing() {
    let f = fixture("pass");
    pass_as(&f, "pass");
    let sha = f.land("b.luau");
    assert!(matches!(pass_as(&f, "pass"), Outcome::Passed(_)));
    assert!(f.lines("mcheck.calls").is_empty());
    assert_eq!(f.state(), sha);
    f.done();
}

#[test]
fn a_push_no_suite_reads_runs_nothing() {
    let f = fixture("none");
    pass_as(&f, "pass");
    f.land("b.luau");
    assert!(matches!(pass_as(&f, "none"), Outcome::NoSuites(_)));
    assert_eq!(f.lines("order"), ["which"]);
    assert!(f.lines("mcheck.calls").is_empty());
    f.done();
}
