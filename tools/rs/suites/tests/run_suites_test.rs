//! The binary and the runner on a temporary repo of fake suites. No test touches the machine's lock files: the binary
//! runs one suite at a time under `MOONLIGHT_LOCK_HELD` (the inherited slot, no slot file) and `MOONLIGHT_FULL_SUITE_HELD`
//! (no full-suite lock) and `MOONLIGHT_POOL_FILE` (a pool under the temp folder), and the runner tests use a pool under the temp folder.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};
use std::sync::OnceLock;
use std::sync::atomic::{AtomicU64, Ordering};

use common::machine_lock::{FULL_SUITE_HELD_ENV, LOCK_HELD_ENV, Pool};
use suites::app::POOL_FILE_ENV;
use suites::consts::FAIL_EXIT;
use suites::outcome::Outcome;
use suites::patterns::Patterns;
use suites::printer::Printer;
use suites::procs::Processes;
use suites::runner::{NoHooks, Run};
use suites::select::Suite;
use suites::summary::{masked_line, plan_line};

const BIN: &str = env!("CARGO_BIN_EXE_run_suites");

/// Counts [`temp`]'s folders in this process.
static TEMPS: AtomicU64 = AtomicU64::new(0);

/// A fresh empty folder per call, named by the pid and the call's count: no two calls share one, and no entry named by
/// a pid alone stands in its way. A folder a failed run left under a recycled pid is cleared first.
fn temp(name: &str) -> PathBuf {
    let n = TEMPS.fetch_add(1, Ordering::Relaxed);
    let dir = std::env::temp_dir().join(format!("suites-test-{name}-{}-{n}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir(&dir).unwrap();
    dir
}

/// The binary's pool file for this process, in a [`temp`] folder of its own.
fn pool_file() -> &'static Path {
    static POOL: OnceLock<PathBuf> = OnceLock::new();
    POOL.get_or_init(|| temp("pool-file").join("pool"))
}

fn git(dir: &Path, args: &[&str]) {
    assert!(
        Command::new("git")
            .args(args)
            .current_dir(dir)
            .output()
            .unwrap()
            .status
            .success()
    );
}

/// A repo with a passing and a failing suite and a test with no command.
fn repo(name: &str) -> PathBuf {
    let dir = temp(name);
    git(&dir, &["init", "-q"]);
    let tests = dir.join("studio/x/tests");
    fs::create_dir_all(&tests).unwrap();
    fs::write(
        tests.join("a_pass.sh"),
        "# sh studio/x/tests/a_pass.sh\necho one\necho '  ok 2  '\n",
    )
    .unwrap();
    fs::write(
        tests.join("b_fail.sh"),
        "# sh studio/x/tests/b_fail.sh\necho 'FAIL it'\nexit 2\n",
    )
    .unwrap();
    fs::write(tests.join("helper.sh"), "echo no header\n").unwrap();
    git(&dir, &["add", "."]);
    dir
}

fn run(dir: &Path, args: &[&str], env: &[(&str, &str)]) -> Output {
    Command::new(BIN)
        .args(args)
        .current_dir(dir)
        .env(LOCK_HELD_ENV, std::process::id().to_string())
        .env(FULL_SUITE_HELD_ENV, std::process::id().to_string())
        .env(POOL_FILE_ENV, pool_file())
        .envs(env.iter().copied())
        .output()
        .unwrap()
}

/// The run's stdout without the pool's waiting and taken lines.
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

#[test]
fn lists_and_runs_suites() {
    let dir = repo("run");
    let out = run(&dir, &["--list"], &[]);
    assert_eq!(
        stdout(&out),
        "x/tests/a_pass.sh: sh studio/x/tests/a_pass.sh\nx/tests/b_fail.sh: sh studio/x/tests/b_fail.sh\n"
    );
    let out = run(&dir, &["--only", "a_pass"], &[]);
    assert_eq!(ran(&out, 1), "PASS x/tests/a_pass.sh (ok 2)\nDONE 1 passed, 0 failed\n");
    assert_eq!(out.status.code(), Some(0));
    let out = run(&dir, &["--only", "b_fail"], &[]);
    assert_eq!(
        ran(&out, 1),
        "FAIL x/tests/b_fail.sh (exit 2)\n     FAIL it\nDONE 0 passed, 1 failed\n"
    );
    assert_eq!(out.status.code(), Some(1));
    fs::remove_dir_all(&dir).unwrap();
}

/// Catches: `--plan` running a suite or printing more than the first line, a first line that misses a never-measured
/// suite, or one that doesn't come first.
#[test]
fn plan_prints_the_first_line_alone() {
    let dir = repo("plan");
    let out = run(&dir, &["--plan"], &[]);
    assert_eq!(
        String::from_utf8_lossy(&out.stdout),
        format!("{}\n", plan_line(&[None, None]))
    );
    assert_eq!(out.status.code(), Some(0));
    let out = run(&dir, &["--only", "a_pass"], &[]);
    assert_eq!(
        String::from_utf8_lossy(&out.stdout).lines().next(),
        Some(plan_line(&[None]).as_str())
    );
    let out = run(&dir, &["--plan"], &[]);
    let measured = String::from_utf8_lossy(&out.stdout).into_owned();
    assert_ne!(
        measured,
        format!("{}\n", plan_line(&[None, None])),
        "a_pass ran and was measured"
    );
    assert_eq!(stdout(&out), format!("{}\n", masked_line(2)));
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn a_hold_refuses_before_any_lock() {
    let dir = repo("hold");
    let hold = dir.join("hold.json");
    fs::write(
        &hold,
        r#"{"suites": ["b_fail"], "user": "u", "where": "w", "reason": "", "since": "s", "regen": null}"#,
    )
    .unwrap();
    let hold = hold.to_string_lossy().into_owned();
    let out = run(&dir, &["--skip", "nothing"], &[("MOONLIGHT_HOLD_FILE", &hold)]);
    assert_eq!(
        stdout(&out),
        "REFUSED by the hold: a full run runs every held suite; hold: b_fail (u in w, no reason given)\n"
    );
    assert_eq!(out.status.code(), Some(3));
    let out = run(&dir, &["--only", "b_fail"], &[("MOONLIGHT_HOLD_FILE", &hold)]);
    assert_eq!(
        stdout(&out),
        "REFUSED by the hold: x/tests/b_fail.sh is held; hold: b_fail (u in w, no reason given)\n"
    );
    assert_eq!(out.status.code(), Some(3));
    fs::write(
        dir.join("studio/x/tests/c_via.sh"),
        "# sh studio/x/tests/c_via.sh\nsh studio/x/tests/b_fail.sh\n",
    )
    .unwrap();
    git(&dir, &["add", "."]);
    let out = run(&dir, &["--only", "c_via"], &[("MOONLIGHT_HOLD_FILE", &hold)]);
    assert_eq!(
        stdout(&out),
        "REFUSED by the hold: x/tests/c_via.sh reaches held x/tests/b_fail.sh; hold: b_fail (u in w, no reason given)\n"
    );
    let out = run(&dir, &["--only", "a_pass"], &[("MOONLIGHT_HOLD_FILE", &hold)]);
    assert_eq!(out.status.code(), Some(0), "{}", stdout(&out));
    let out = run(&dir, &["--only", "a_pass", "--list"], &[("MOONLIGHT_HOLD_FILE", &hold)]);
    assert_eq!(out.status.code(), Some(0));
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn a_late_command_fails_the_run() {
    let dir = repo("late");
    let late = format!("{}-- luau studio/x/tests/late.luau\n", "-- pad\n".repeat(60));
    fs::write(dir.join("studio/x/tests/late.luau"), late).unwrap();
    git(&dir, &["add", "."]);
    let out = run(&dir, &["--list"], &[]);
    assert_eq!(
        stdout(&out),
        "FAIL studio/x/tests/late.luau:61 run command past line 60, move it into the header: -- luau \
         studio/x/tests/late.luau\n"
    );
    assert_eq!(out.status.code(), Some(1));
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn an_only_name_that_matches_no_suite_stops_the_run() {
    let dir = repo("onlymiss");
    fs::write(
        dir.join("studio/x/tests/c_new.sh"),
        "# sh studio/x/tests/c_new.sh\necho never\n",
    )
    .unwrap();
    let out = run(&dir, &["--only", "a_pass", "--only", "c_new", "--only", "typo"], &[]);
    assert_eq!(
        String::from_utf8_lossy(&out.stderr),
        "no suite: c_new; is it committed?\nno suite: typo; is it committed?\n"
    );
    assert_eq!(out.status.code(), Some(FAIL_EXIT));
    assert_eq!(stdout(&out), "");
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn bad_command_lines_match_argparse() {
    let dir = temp("cli");
    let out = run(&dir, &["--bogus"], &[]);
    assert_eq!(out.status.code(), Some(2));
    assert!(String::from_utf8_lossy(&out.stderr).ends_with("run_suites: error: unrecognized arguments: --bogus\n"));
    fs::remove_dir_all(&dir).unwrap();
}

#[test]
fn the_runner_prints_in_order_on_a_temp_pool() {
    let dir = temp("pool");
    let pool = Pool::new(dir.join("pool.lock"), Some(2), 0).unwrap();
    let suites: Vec<Suite> = [
        ("slow", "sleep 0.3; echo slow done"),
        ("fast", "echo fast done"),
        ("bad", "exit 1"),
    ]
    .iter()
    .map(|(n, c)| Suite {
        name: (*n).to_owned(),
        cmd: (*c).to_owned(),
    })
    .collect();
    let procs = Processes::new();
    let printer = Printer::new(suites.len());
    let patterns = Patterns::new().unwrap();
    let run = Run {
        suites: &suites,
        pool: &pool,
        procs: &procs,
        printer: &printer,
        patterns: &patterns,
        env: Vec::new(),
        hooks: &NoHooks,
    };
    let outcomes = run.run(vec![vec![0], vec![1, 2]]);
    assert_eq!(outcomes, [Outcome::Pass, Outcome::Pass, Outcome::Fail]);
    fs::remove_dir_all(&dir).unwrap();
}
