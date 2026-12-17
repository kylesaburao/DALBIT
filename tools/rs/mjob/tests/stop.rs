//! A stop takes the whole tree (docs/BUILDER.md "Heavy runs" item 4). A fake mjob (this test binary run again on the
//! ignored test [`fake_mjob`], with the stop trapped as `mjob` traps it) runs a check that starts two sleeps and waits:
//! SIGTERM to the fake mjob ends the check's group, so neither sleep survives. A fake mjob waiting for a slot of a full
//! pool stops on SIGTERM too, and never starts its check. Each ends the log on `DONE exit <128 + SIGTERM>` and the
//! status on that done field, writes the report with that exit, and removes the worktree.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, ExitStatus, Stdio};
use std::thread;
use std::time::{Duration, Instant};

use common::jobs::{JobPaths, LOG_FILE};
use common::machine_lock::Pool;
use common::runlog::DONE_PREFIX;
use common::status;
use mjob::checks::{Check, Slots};
use mjob::runner::{self, Request, SIGNAL_EXIT_BASE, STAGE_SLOTS};
use mjob::stop::Stop;
use signal_hook::consts::SIGTERM;
use support::{Fixture, POOL_SIZE, git, shell};

/// The fake check: two sleeps longer than [`HANG_GUARD`], so only the stop ends them, then `ready <its pid, its group>
/// <sleep> <sleep>`.
const SLEEPS: Check = shell(
    "sleeps",
    &[
        "sh",
        "-c",
        "sleep 900 & a=$!; sleep 900 & b=$!; echo ready $$ $a $b; wait",
    ],
    Slots::Fixed(0),
);
/// The same check holding one slot of the pool.
const SLOT_SLEEPS: Check = Check {
    name: "slot-sleeps",
    slots: Slots::Fixed(1),
    ..SLEEPS
};
const TABLE: &[Check] = &[SLEEPS, SLOT_SLEEPS];
/// The fake mjob's test, and the environment that hands it the fixture's folders.
const FAKE: &str = "fake_mjob";
const ENV_REPO: &str = "MJOB_STOP_TEST_REPO";
const ENV_JOBS: &str = "MJOB_STOP_TEST_JOBS";
const ENV_POOL: &str = "MJOB_STOP_TEST_POOL";
const ENV_CHECK: &str = "MJOB_STOP_TEST_CHECK";
/// The first word of the fake check's line.
const READY: &str = "ready";
/// A hang guard, not a verdict: far beyond any load, so a wait for the check to start or the fake mjob to end that
/// reaches it has hung.
const HANG_GUARD: Duration = Duration::from_secs(600);
const POLL: Duration = Duration::from_millis(20);

/// The fake mjob, run only by the tests below: the runner on the fixture and check it is handed, with the stop
/// trapped, exiting with the job's code.
#[test]
#[ignore = "run by the stop tests as a fake mjob"]
fn fake_mjob() {
    let path = |name| PathBuf::from(std::env::var_os(name).unwrap());
    let stop = Stop::new();
    stop.trap().unwrap();
    let config = runner::Config {
        cwd: path(ENV_REPO),
        jobs_root: path(ENV_JOBS),
        pool_path: path(ENV_POOL),
        pool_size: Some(POOL_SIZE),
        inherited_slots: 0,
        checks: TABLE,
        keep: false,
        stop,
        checkin: None,
    };
    let request = Request {
        reference: "HEAD".to_owned(),
        check: std::env::var(ENV_CHECK).unwrap(),
        args: Vec::new(),
    };
    let outcome = runner::run(&config, &request, &mut std::io::sink()).unwrap();
    std::process::exit(outcome.exit);
}

/// The job folder under `root` whose log holds the check's ready line, and that line's numbers.
fn ready_line(root: &Path) -> Option<(PathBuf, Vec<u32>)> {
    for entry in fs::read_dir(root).ok()?.flatten() {
        let text = fs::read_to_string(entry.path().join(LOG_FILE)).unwrap_or_default();
        if let Some(line) = text.lines().find(|line| line.starts_with(READY)) {
            let numbers = line
                .split_whitespace()
                .skip(1)
                .map(|word| word.parse().unwrap())
                .collect();
            return Some((entry.path(), numbers));
        }
    }
    None
}

/// Whether `kill -0 <target>` finds a process (`-<n>` for a group).
fn alive(target: &str) -> bool {
    Command::new("kill")
        .args(["-0", "--", target])
        .stderr(Stdio::null())
        .status()
        .unwrap()
        .success()
}

/// Starts the fake mjob on `fixture` running `check`.
fn start_fake(fixture: &Fixture, check: &Check) -> Child {
    Command::new(std::env::current_exe().unwrap())
        .args(["--exact", FAKE, "--ignored", "--nocapture", "--test-threads=1"])
        .env(ENV_REPO, &fixture.repo)
        .env(ENV_JOBS, &fixture.jobs_root)
        .env(ENV_POOL, &fixture.pool)
        .env(ENV_CHECK, check.name)
        .stdout(Stdio::null())
        .spawn()
        .unwrap()
}

/// Waits for `found` to return something, failing as a hang at [`HANG_GUARD`].
fn wait_for<T>(what: &str, mut found: impl FnMut() -> Option<T>) -> T {
    let start = Instant::now();
    loop {
        if let Some(value) = found() {
            return value;
        }
        assert!(start.elapsed() < HANG_GUARD, "hang: no {what} within {HANG_GUARD:?}");
        thread::sleep(POLL);
    }
}

/// Sends SIGTERM to the fake mjob and waits for it to end, failing as a hang at [`HANG_GUARD`].
fn terminate(fake: &mut Child) -> ExitStatus {
    let pid = fake.id().to_string();
    assert!(Command::new("kill").args(["-TERM", &pid]).status().unwrap().success());
    let start = Instant::now();
    loop {
        if let Some(status) = fake.try_wait().unwrap() {
            return status;
        }
        if start.elapsed() > HANG_GUARD {
            fake.kill().unwrap();
            panic!("hang: the fake mjob did not end within {HANG_GUARD:?} of SIGTERM");
        }
        thread::sleep(POLL);
    }
}

/// Checks a stopped job's exit, log, status, report and worktree; returns the log.
fn assert_stopped(fixture: &Fixture, folder: &Path, exit: ExitStatus) -> String {
    let code = SIGNAL_EXIT_BASE + SIGTERM;
    assert_eq!(exit.code(), Some(code), "the fake mjob exits {code}");
    let paths = JobPaths::new(folder);
    let log = fs::read_to_string(&paths.log).unwrap();
    assert_eq!(
        log.lines().last(),
        Some(format!("{DONE_PREFIX}{code}").as_str()),
        "{log}"
    );
    assert!(log.contains(&format!("mjob: stopped by signal {SIGTERM}")), "{log}");
    assert_eq!(status::read(&paths.log).unwrap().done, Some(code));
    let report = fs::read_to_string(&paths.report).unwrap();
    assert!(report.contains(&format!("\nexit {code}\n")), "{report}");
    assert!(!paths.worktree.exists(), "the worktree is removed");
    assert!(!git(&fixture.repo, &["worktree", "list"]).contains("/wt"));
    log
}

#[test]
fn sigterm_ends_the_check_tree() {
    let fixture = Fixture::new("sigterm_ends_the_check_tree");
    let mut fake = start_fake(&fixture, &SLEEPS);
    let (folder, numbers) = wait_for("the check's ready line", || ready_line(&fixture.jobs_root));
    let (group, sleeps) = (numbers[0], &numbers[1..]);
    assert_eq!(sleeps.len(), 2, "{numbers:?}");
    assert!(sleeps.iter().all(|pid| alive(&pid.to_string())), "the sleeps run");

    let exit = terminate(&mut fake);
    let left: Vec<&u32> = sleeps.iter().filter(|pid| alive(&pid.to_string())).collect();
    assert!(left.is_empty(), "sleeps survive the stop: {left:?}");
    assert!(!alive(&format!("-{group}")), "the check's group {group} is gone");
    assert_stopped(&fixture, &folder, exit);
}

#[test]
fn sigterm_while_waiting_for_slots() {
    let fixture = Fixture::new("sigterm_while_waiting_for_slots");
    let holder = Pool::new(&fixture.pool, Some(POOL_SIZE), 0).unwrap();
    let held = holder.take_many(POOL_SIZE).unwrap();
    let mut fake = start_fake(&fixture, &SLOT_SLEEPS);
    let folder = wait_for("the slots stage", || {
        let entry = fs::read_dir(&fixture.jobs_root).ok()?.flatten().next()?;
        let stage = status::read(&entry.path().join(LOG_FILE)).ok()?.stage;
        (stage == STAGE_SLOTS).then(|| entry.path())
    });

    let paths = JobPaths::new(&folder);
    assert!(!paths.worktree.exists());
    assert!(!status::read(&paths.log).unwrap().sources_loaded);
    let exit = terminate(&mut fake);
    let log = assert_stopped(&fixture, &folder, exit);
    assert!(
        !log.lines().any(|line| line.starts_with(READY)),
        "the check never starts: {log}"
    );
    for slot in held {
        holder.release(slot).unwrap();
    }
}

#[test]
fn broken_status_does_not_skip_cleanup() {
    let fixture = Fixture::new("broken-status");
    let mut fake = start_fake(&fixture, &SLEEPS);
    let (folder, _) = wait_for("ready", || ready_line(&fixture.jobs_root));
    let paths = JobPaths::new(&folder);
    fs::remove_file(&paths.status).unwrap();
    fs::create_dir(&paths.status).unwrap();
    assert!(!terminate(&mut fake).success());
    assert!(!paths.worktree.exists());
    assert!(!git(&fixture.repo, &["worktree", "list"]).contains("/wt"));
    let log = fs::read_to_string(paths.log).unwrap();
    assert!(
        log.contains("mjob: error:") && log.contains("removed worktree"),
        "{log}"
    );
}
