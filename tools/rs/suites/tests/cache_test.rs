//! The result cache, the known reds and the times on a temporary repo (its own `cache/`, as its git common dir is its
//! own). Like run_suites_test.rs, the binary runs under `MOONLIGHT_LOCK_HELD`, `MOONLIGHT_FULL_SUITE_HELD` and
//! `MOONLIGHT_POOL_FILE`, so no machine lock file is touched. Its check-ins (`--log` runs check in) go to a root of the
//! test's own outside the repo, with a refused notify address, a test flush lock and no inherited writer or parent
//! task, so no test event reaches the machine's journals or dashboard and the repo stays clean for the cache.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::net::TcpListener;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

use common::machine_lock::{FULL_SUITE_HELD_ENV, LOCK_HELD_ENV};
use mcheck::call::WRITER_ENV;
use mcheck::checkin::PARENT_TASK_ENV;
use mcheck::flush::FLUSH_LOCK_ENV;
use mcheck::flush::due::FLUSH_INTERVAL_ENV;
use mcheck::notify::{NOTIFY_BUDGET_ENV, SERVER_ADDR_ENV};
use mcheck::root::ROOT_ENV;
use suites::app::POOL_FILE_ENV;
use suites::checkin::DEFAULT_WRITER;
use suites::summary::masked_line;

const BIN: &str = env!("CARGO_BIN_EXE_run_suites");
const PASS: &str = "x/tests/a_pass.sh";
const FAIL: &str = "x/tests/b_fail.sh";
const CLOCK: &str = "x/tests/c_clock.sh";
/// The test check-ins' flush interval: short, so a self-flush started by the way ends soon.
const TEST_FLUSH_INTERVAL_MS: &str = "200";

struct Repo {
    dir: PathBuf,
    out: PathBuf,
    /// The check-ins' root.
    status: PathBuf,
}

/// A loopback address nothing listens on (a port bound and released).
fn refused_addr() -> String {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    listener.local_addr().unwrap().to_string()
}

fn git(dir: &Path, args: &[&str]) {
    let out = Command::new("git").args(args).current_dir(dir).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
}

impl Repo {
    fn new(name: &str) -> Self {
        let base = std::env::temp_dir().join(format!("suites-cache-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let dir = base.join("repo");
        let out = base.join("out");
        let status = base.join("mcheck");
        fs::create_dir_all(dir.join("studio/x/tests")).unwrap();
        fs::create_dir_all(&out).unwrap();
        git(&dir, &["init", "-q", "-b", "main"]);
        git(&dir, &["config", "user.email", "t@t"]);
        git(&dir, &["config", "user.name", "t"]);
        fs::write(dir.join(".gitignore"), "/cache/\n").unwrap();
        fs::write(
            dir.join("studio/x/tests/a_pass.sh"),
            "# sh studio/x/tests/a_pass.sh\necho ok 1\n",
        )
        .unwrap();
        fs::write(
            dir.join("studio/x/tests/b_fail.sh"),
            "# sh studio/x/tests/b_fail.sh\necho FAIL b\nexit 1\n",
        )
        .unwrap();
        fs::write(
            dir.join("studio/x/tests/c_clock.sh"),
            "# sh studio/x/tests/c_clock.sh\nnow=$(date +%s)\necho t\n",
        )
        .unwrap();
        git(&dir, &["add", "."]);
        git(&dir, &["commit", "-q", "-m", "suites"]);
        Self { dir, out, status }
    }

    fn run(&self, args: &[&str], log: &str) -> (Output, String) {
        self.run_under(args, log, None)
    }

    /// [`Repo::run`] with the parent task `parent` in the environment.
    fn run_under(&self, args: &[&str], log: &str, parent: Option<&str>) -> (Output, String) {
        let log = self.out.join(log);
        let mut command = Command::new(BIN);
        command
            .env_remove(PARENT_TASK_ENV)
            .env_remove(WRITER_ENV)
            .env_remove(NOTIFY_BUDGET_ENV);
        if let Some(parent) = parent {
            command.env(PARENT_TASK_ENV, parent);
        }
        if self.out.join("sh").is_file() || self.out.join("git").is_file() {
            command.env(
                "PATH",
                format!("{}:{}", self.out.display(), std::env::var("PATH").unwrap()),
            );
        }
        let out = command
            .args(args)
            .arg("--log")
            .arg(&log)
            .current_dir(&self.dir)
            .env(ROOT_ENV, &self.status)
            .env(SERVER_ADDR_ENV, refused_addr())
            .env(FLUSH_LOCK_ENV, self.out.join("flush.lock"))
            .env(FLUSH_INTERVAL_ENV, TEST_FLUSH_INTERVAL_MS)
            .env(LOCK_HELD_ENV, std::process::id().to_string())
            .env(FULL_SUITE_HELD_ENV, std::process::id().to_string())
            .env(POOL_FILE_ENV, self.out.join("pool"))
            .output()
            .unwrap();
        let times = fs::read_to_string(format!("{}.times", log.display())).unwrap_or_default();
        (out, times)
    }
}

/// The run's stdout without the pool's waiting and taken lines (two workers of one run can queue behind each other)
/// and the DONE line's cache counts ([`done_line`] reads those).
fn stdout(out: &Output) -> String {
    suites::parity::mask(&String::from_utf8_lossy(&out.stdout))
}

/// A run's stdout after its first line, which must be the masked first line of `count` suites.
fn ran(out: &Output, count: usize) -> String {
    let text = stdout(out);
    let (first, rest) = text.split_once('\n').unwrap();
    assert_eq!(first, masked_line(count), "{text}");
    rest.to_owned()
}

/// The run's DONE line as printed, the cache counts included.
fn done_line(out: &Output) -> String {
    let text = String::from_utf8_lossy(&out.stdout).into_owned();
    text.lines()
        .rfind(|l| l.starts_with("DONE "))
        .unwrap_or_default()
        .to_owned()
}

/// Each suite's source in the times file, sorted (the file is in finish order).
fn sources(times: &str) -> Vec<String> {
    let mut found: Vec<String> = times
        .lines()
        .skip(1)
        .map(|l| {
            let f: Vec<&str> = l.split('\t').collect();
            format!("{} {}", f[0], f[1])
        })
        .collect();
    found.sort();
    found
}

/// Catches: the cache off by default, `--cache` (callers still pass it) changing a run, `--no-cache` reusing a
/// result, or a suite the scan marks (`c_clock` reads the time) reused.
#[test]
fn warm_runs_replay_the_cold_lines() {
    let repo = Repo::new("warm");
    let (cold, times) = repo.run(&["--only", "x/tests/"], "cold.log");
    assert_eq!(
        ran(&cold, 3),
        "PASS x/tests/a_pass.sh (ok 1)\nFAIL x/tests/b_fail.sh (exit 1)\n     FAIL b\nPASS x/tests/c_clock.sh (t)\nDONE 2 \
         passed, 1 failed\n"
    );
    assert_eq!(
        sources(&times),
        [format!("{PASS} run"), format!("{FAIL} run"), format!("{CLOCK} run")]
    );
    assert_eq!(done_line(&cold), "DONE 2 passed, 1 failed, 0 cached, 3 run");
    let (warm, times) = repo.run(&["--only", "x/tests/"], "warm.log");
    assert_eq!(stdout(&warm), stdout(&cold));
    assert_eq!(done_line(&warm), "DONE 2 passed, 1 failed, 2 cached, 1 run");
    assert_eq!(warm.status.code(), cold.status.code());
    assert_eq!(
        sources(&times),
        [format!("{PASS} hit"), format!("{FAIL} hit"), format!("{CLOCK} run")]
    );
    let status = fs::read_to_string(repo.out.join("warm.log.status")).unwrap();
    assert!(
        status.contains("step 3 of 3") && status.ends_with("done exit 1\n"),
        "{status}"
    );
    let (flagged, times) = repo.run(&["--only", "x/tests/", "--cache"], "flagged.log");
    assert_eq!(stdout(&flagged), stdout(&cold));
    assert_eq!(done_line(&flagged), "DONE 2 passed, 1 failed, 2 cached, 1 run");
    assert_eq!(
        sources(&times),
        [format!("{PASS} hit"), format!("{FAIL} hit"), format!("{CLOCK} run")]
    );
    let (fresh, times) = repo.run(&["--only", "x/tests/", "--no-cache"], "fresh.log");
    assert_eq!(stdout(&fresh), stdout(&cold));
    assert_eq!(done_line(&fresh), "DONE 2 passed, 1 failed");
    assert!(sources(&times).iter().all(|s| s.ends_with(" run")));
}

#[test]
fn a_changed_closure_file_is_a_miss() {
    let repo = Repo::new("miss");
    repo.run(&["--only", "a_pass"], "one.log");
    fs::write(
        repo.dir.join("studio/x/tests/a_pass.sh"),
        "# sh studio/x/tests/a_pass.sh\necho ok 2\n",
    )
    .unwrap();
    let (out, times) = repo.run(&["--only", "a_pass"], "two.log");
    assert_eq!(ran(&out, 1), "PASS x/tests/a_pass.sh (ok 2)\nDONE 1 passed, 0 failed\n");
    assert_eq!(sources(&times), [format!("{PASS} run")]);
}

#[test]
fn a_fail_stored_on_main_is_a_known_red() {
    let repo = Repo::new("red");
    repo.run(&["--only", "b_fail"], "main.log");
    git(&repo.dir, &["checkout", "-q", "-b", "topic"]);
    let sha = String::from_utf8(
        Command::new("git")
            .args(["rev-parse", "--short=9", "main"])
            .current_dir(&repo.dir)
            .output()
            .unwrap()
            .stdout,
    )
    .unwrap();
    // The suite runs (`--no-cache`), then its stored result is a hit (the default): both judge it alike.
    for (extra, source) in [(&["--no-cache"][..], "run"), (&[][..], "hit")] {
        let (out, times) = repo.run(&[&["--only", "b_fail", "--known-red"][..], extra].concat(), "topic.log");
        assert_eq!(
            ran(&out, 1),
            format!(
                "KNOWN RED on main {}: {FAIL}\n     FAIL b\nDONE 0 passed, 0 failed, 1 known red on main\n",
                sha.trim()
            )
        );
        assert_eq!(out.status.code(), Some(0));
        assert_eq!(sources(&times), [format!("{FAIL} {source}")]);
        let (plain, _) = repo.run(&[&["--only", "b_fail"][..], extra].concat(), "plain.log");
        assert_eq!(
            ran(&plain, 1),
            "FAIL x/tests/b_fail.sh (exit 1)\n     FAIL b\nDONE 0 passed, 1 failed\n"
        );
    }
}

/// The run's check-in lines.
fn checkins(repo: &Repo) -> Vec<String> {
    let path = repo
        .status
        .join("status/journal")
        .join(format!("{DEFAULT_WRITER}.jsonl"));
    fs::read_to_string(path).unwrap().lines().map(str::to_owned).collect()
}

/// Catches: a `--log` run that doesn't check in, checks in out of order, loses its start, a suite's step or its done
/// with the commit, or prints anything of it (the stdout is the parity lines).
#[test]
fn a_logged_run_checks_in_its_stages_and_ends_with_the_commit() {
    let repo = Repo::new("checkin");
    let (out, _) = repo.run(&["--only", "x/tests/"], "run.log");
    assert_eq!(
        ran(&out, 3),
        "PASS x/tests/a_pass.sh (ok 1)\nFAIL x/tests/b_fail.sh (exit 1)\n     FAIL b\nPASS x/tests/c_clock.sh (t)\nDONE 2 \
         passed, 1 failed\n"
    );
    assert!(out.stderr.is_empty(), "{}", String::from_utf8_lossy(&out.stderr));
    let lines = checkins(&repo);
    let kinds: Vec<&str> = lines
        .iter()
        .map(|line| line.split("\"kind\":\"").nth(1).unwrap().split('"').next().unwrap())
        .collect();
    assert_eq!(kinds, ["start", "step", "step", "step", "step", "done"], "{lines:?}");
    assert!(lines[0].contains("\"task\":\"suites:") && lines[0].contains("\"title\":\"run_suites, 3 suites\""));
    assert!(
        lines[1].contains("\"stage\":\"lock\",\"n\":0,\"total\":3"),
        "{}",
        lines[1]
    );
    assert!(lines[4].contains("\"n\":3,\"total\":3"), "{}", lines[4]);
    let head = String::from_utf8(
        Command::new("git")
            .args(["rev-parse", "HEAD"])
            .current_dir(&repo.dir)
            .output()
            .unwrap()
            .stdout,
    )
    .unwrap();
    assert!(
        lines[5].ends_with(&format!("\"result\":\"fail\",\"sha\":\"{}\"}}", head.trim())),
        "{}",
        lines[5]
    );
}

/// Catches: a run under a parent task (land.sh's, mjob's) that opens a task of its own instead of stepping the
/// parent's.
#[test]
fn under_a_parent_task_the_run_writes_only_labelled_steps() {
    let repo = Repo::new("checkin-parent");
    let (out, _) = repo.run_under(&["--only", "a_pass"], "run.log", Some("land:b4-x"));
    assert_eq!(ran(&out, 1), "PASS x/tests/a_pass.sh (ok 1)\nDONE 1 passed, 0 failed\n");
    let lines = checkins(&repo);
    assert_eq!(lines.len(), 3, "{lines:?}");
    assert!(
        lines
            .iter()
            .all(|line| line.contains("\"task\":\"land:b4-x\",\"kind\":\"step\"")),
        "{lines:?}"
    );
    assert!(lines[0].contains("\"stage\":\"run_suites: lock\""), "{}", lines[0]);
    assert!(
        lines[2].contains("\"stage\":\"run_suites: done pass\",\"n\":1,\"total\":1"),
        "{}",
        lines[2]
    );
}

#[test]
fn changing_and_restoring_a_queued_script_cannot_seed_a_false_pass() {
    let repo = Repo::new("queued");
    let shell = repo.out.join("sh");
    let original = repo.dir.join("studio").join(FAIL);
    // The shell starts only after cache lookup. Change the checkout before it opens the script
    // and restore it before the runner can recheck even a single byte.
    fs::write(
        &shell,
        format!(
            r#"#!/bin/sh
if [ "$1" != -c ]; then exec /bin/sh "$@"; fi
file={original:?}
cp "$file" "$file.saved" || exit 2
printf 'echo ok 1\n' > "$file"
/bin/sh "$@"
code=$?
mv "$file.saved" "$file"
exit "$code"
"#
        ),
    )
    .unwrap();
    assert!(Command::new("chmod").arg("+x").arg(shell).status().unwrap().success());
    let (cold, _) = repo.run(&["--only", FAIL], "queued.log");
    let (warm, times) = repo.run(&["--only", FAIL], "warm.log");
    assert!(!cold.status.success(), "{cold:?}");
    assert!(!warm.status.success(), "{warm:?}");
    assert_eq!(sources(&times), [format!("{FAIL} hit")]);
    assert!(ran(&warm, 1).contains("FAIL b"));
    fs::remove_dir_all(repo.dir).unwrap();
}

#[test]
fn directory_links_and_unrelated_files_do_not_disable_cache() {
    use std::os::unix::fs::symlink;
    let repo = Repo::new("links");
    fs::create_dir_all(repo.dir.join("studio/library")).unwrap();
    fs::write(repo.dir.join("studio/library/input"), "ok").unwrap();
    symlink("library", repo.dir.join("studio/link")).unwrap();
    symlink("absent", repo.dir.join("unrelated")).unwrap();
    fs::write(
        repo.dir.join("studio").join(PASS),
        "# sh studio/x/tests/a_pass.sh\ncat studio/link/input\n",
    )
    .unwrap();
    let (cold, _) = repo.run(&["--only", PASS], "links.log");
    let (warm, times) = repo.run(&["--only", PASS], "links-warm.log");
    assert!(cold.status.success() && warm.status.success(), "{cold:?} {warm:?}");
    assert_eq!(sources(&times), [format!("{PASS} hit")]);
    fs::remove_dir_all(repo.dir).unwrap();
}

#[test]
fn restoring_main_after_snapshot_does_not_certify_a_dirty_failure() {
    let repo = Repo::new("dirty-red");
    let file = repo.dir.join("studio").join(PASS);
    let clean = fs::read(&file).unwrap();
    let failing = "# sh studio/x/tests/a_pass.sh\necho FAIL local\nexit 1\n";
    fs::write(&file, failing).unwrap();
    let stub = repo.out.join("git");
    let path = std::env::var("PATH").unwrap();
    let real = std::env::split_paths(&path)
        .map(|p| p.join("git"))
        .find(|p| p.is_file())
        .unwrap();
    fs::write(
        &stub,
        format!(
            r#"#!/bin/sh
case "$*" in
    *--ignored*) {real:?} show HEAD:studio/{PASS} > {file:?} ;;
esac
exec {real:?} "$@"
"#
        ),
    )
    .unwrap();
    assert!(Command::new("chmod").arg("+x").arg(&stub).status().unwrap().success());
    let (dirty, _) = repo.run(&["--only", PASS], "dirty.log");
    assert!(!dirty.status.success(), "{dirty:?}");
    assert_eq!(fs::read(&file).unwrap(), clean);
    fs::remove_file(stub).unwrap();
    fs::write(&file, failing).unwrap();
    let (again, times) = repo.run(&["--only", PASS, "--known-red"], "again.log");
    assert_eq!(sources(&times), [format!("{PASS} hit")]);
    assert!(!again.status.success(), "{again:?}");
    assert!(!stdout(&again).contains("KNOWN RED"));
}
