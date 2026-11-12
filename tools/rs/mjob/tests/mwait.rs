//! mwait's tests: each of its three exits on a fake run (a log written by the test, this process or a reaped child as
//! the pid), the queued and running states at a deadline, a job target under a test jobs root, and the binary's exit
//! codes. A deadline the run must reach is one second, the shortest a deadline can be; any other is [`HANG_GUARD`], so
//! no verdict depends on how fast the machine is. The library runs use a short poll, and the grace test acts inside
//! the wait's own pause.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs::{self, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};
use std::thread;
use std::time::Duration;

use common::deadline::Deadline;
use common::jobs::{JobMeta, JobPaths};
use common::machine_lock::{FULL_SUITE_TAKEN, FULL_SUITE_WAITING, LOCK_TAKEN, LOCK_WAITING, Lock, MULTI_WAITING};
use common::status::StatusFile;
use mjob::report::Group;
use mjob::runner::{LOG_PREFIX, STAGE_RUN, STAGE_SLOTS, STEPS};
use mjob::wait::args::{self, Resolved};
use mjob::wait::state::RunState;
use mjob::wait::tail::LogTail;
use mjob::wait::{self, DEADLINE_CODE, DONE_CODE, ENDED_CODE, Options, Outcome, USAGE_CODE, WaitError};

const FAST: Options = Options {
    poll: Duration::from_millis(50),
    ended_grace: Duration::from_millis(400),
};
/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it has hung.
const HANG_GUARD: &str = "10m";
/// The shortest deadline.
const SHORT: &str = "1s";

fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("mwait-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn log_with(name: &str, text: &str) -> PathBuf {
    let log = test_dir(name).join("run.log");
    fs::write(&log, text).unwrap();
    log
}

fn deadline(text: &str) -> Deadline {
    text.parse().unwrap()
}

fn me() -> u32 {
    std::process::id()
}

/// The pid of a child that has exited and been reaped, so `kill -0` finds nothing.
fn gone_pid() -> u32 {
    let mut child = Command::new("true").spawn().unwrap();
    let pid = child.id();
    child.wait().unwrap();
    pid
}

fn waiting_line() -> String {
    LOCK_WAITING
        .replace("{path}", "/p.lock")
        .replace("{free}", "0")
        .replace("{size}", "2")
        .replace("{holders}", "pid 9 in /x since now")
}

fn full_suite_line() -> String {
    FULL_SUITE_WAITING
        .replace("{path}", "/p.lock.fullsuite")
        .replace("{holder}", "pid 9 in /x since now")
}

fn multi_line() -> String {
    MULTI_WAITING
        .replace("{path}", "/p.lock.multi")
        .replace("{holder}", "pid 9 in /x since now")
}

fn mwait(args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_mwait")).args(args).output().unwrap()
}

fn stdout(output: &Output) -> String {
    String::from_utf8(output.stdout.clone()).unwrap()
}

#[test]
fn done_found() {
    let log = log_with("done_found", "working\nDONE exit 0\n");
    let outcome = wait::wait(&log, me(), deadline(HANG_GUARD), FAST).unwrap();
    assert_eq!(
        outcome,
        Outcome::Done {
            code: "0".to_owned(),
            groups: Vec::new()
        }
    );
    assert_eq!(outcome.exit_code(), DONE_CODE);
}

#[test]
fn done_with_a_nonzero_exit_shows_it_and_the_fail_groups() {
    let text = format!("FAIL a 1\nFAIL a 2\nFAIL b\n{LOG_PREFIX}FAIL not counted\nDONE exit 7\n");
    let log = log_with("done_nonzero", &text);
    let outcome = wait::wait(&log, me(), deadline(HANG_GUARD), FAST).unwrap();
    let groups = vec![
        Group {
            count: 2,
            line: "FAIL a #".to_owned(),
        },
        Group {
            count: 1,
            line: "FAIL b".to_owned(),
        },
    ];
    assert_eq!(
        outcome,
        Outcome::Done {
            code: "7".to_owned(),
            groups
        }
    );
    assert_eq!(outcome.exit_code(), DONE_CODE);

    let output = mwait(&[log.to_str().unwrap(), &me().to_string(), HANG_GUARD]);
    assert_eq!(output.status.code(), Some(DONE_CODE));
    let expected = format!(
        "mwait: DONE exit 7 ({})\ntotal FAIL lines 3, distinct 2\n2 FAIL a #\n1 FAIL b\n",
        log.display()
    );
    assert_eq!(stdout(&output), expected);
}

#[test]
fn done_is_anchored_at_the_line_start() {
    let log = log_with("anchored", " DONE exit 0\nsaw DONE exit 1\nDONE exit\n");
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome, Outcome::Deadline(RunState::Running(None)));
}

#[test]
fn a_pid_that_dies_without_done() {
    let log = log_with("dies", "started\n");
    let mut child = Command::new("sleep").arg("0.3").spawn().unwrap();
    let pid = child.id();
    let reaper = thread::spawn(move || child.wait().unwrap());
    let outcome = wait::wait(&log, pid, deadline(HANG_GUARD), FAST).unwrap();
    assert_eq!(outcome, Outcome::Ended);
    assert_eq!(outcome.exit_code(), ENDED_CODE);
    reaper.join().unwrap();

    let pid = gone_pid().to_string();
    let output = mwait(&[log.to_str().unwrap(), &pid, HANG_GUARD]);
    assert_eq!(output.status.code(), Some(ENDED_CODE));
    assert_eq!(
        stdout(&output),
        format!("mwait: ended without DONE: pid {pid} is gone ({})\n", log.display())
    );
}

#[test]
fn a_done_line_written_just_after_the_pid_ends_still_counts() {
    let log = log_with("late_done", "started\n");
    let mut paused = Vec::new();
    let outcome = wait::wait_with(&log, gone_pid(), deadline(HANG_GUARD), FAST, |pause| {
        paused.push(pause);
        fs::write(&log, "started\nDONE exit 1\n").unwrap();
    })
    .unwrap();
    assert_eq!(
        paused,
        [FAST.ended_grace],
        "the DONE line was written in other than the grace"
    );
    assert!(matches!(outcome, Outcome::Done { code, .. } if code == "1"));
}

#[test]
fn a_missing_log_is_waited_on_while_the_pid_lives() {
    let log = test_dir("missing").join("run.log");
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome, Outcome::Deadline(RunState::Running(None)));
}

#[test]
fn deadline_while_running() {
    let log = log_with("running", "working\n");
    let output = mwait(&[log.to_str().unwrap(), &me().to_string(), SHORT]);
    assert_eq!(output.status.code(), Some(DEADLINE_CODE));
    assert_eq!(
        stdout(&output),
        format!("mwait: deadline 1s passed; the run is running ({})\n", log.display())
    );

    let mut status = StatusFile::new(&log, STEPS).unwrap();
    status.stage(STAGE_RUN).unwrap();
    status.step(3).unwrap();
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome.exit_code(), DEADLINE_CODE);
    let Outcome::Deadline(state) = outcome else {
        panic!("{outcome:?}")
    };
    assert_eq!(state.to_string(), "running: stage run, step 3 of 5");
}

#[test]
fn deadline_while_queued_for_the_lock() {
    let log = log_with("queued", &format!("starting\n{}\n", waiting_line()));
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome, Outcome::Deadline(RunState::Queued(Lock::Machine)));
    let mut out = Vec::new();
    wait::print(&mut out, &outcome, &log, me(), deadline(SHORT)).unwrap();
    assert_eq!(
        String::from_utf8(out).unwrap(),
        format!(
            "mwait: deadline 1s passed; the run is queued for the machine lock ({})\n",
            log.display()
        )
    );

    let taken = log_with("taken", &format!("{}\n{LOCK_TAKEN}\nworking\n", waiting_line()));
    let outcome = wait::wait(&taken, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome, Outcome::Deadline(RunState::Running(None)));
}

#[test]
fn deadline_while_queued_by_the_status_stage() {
    let log = log_with("queued_status", "mjob: holding slots: 4\n");
    let mut status = StatusFile::new(&log, STEPS).unwrap();
    status.stage(STAGE_SLOTS).unwrap();
    status.step(2).unwrap();
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome, Outcome::Deadline(RunState::Queued(Lock::Machine)));
}

#[test]
fn deadline_while_queued_for_the_full_suite_lock() {
    let log = log_with("queued_full", &format!("{}\n{LOCK_TAKEN}\n", full_suite_line()));
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome, Outcome::Deadline(RunState::Queued(Lock::FullSuite)));
    let mut out = Vec::new();
    wait::print(&mut out, &outcome, &log, me(), deadline(SHORT)).unwrap();
    assert_eq!(
        String::from_utf8(out).unwrap(),
        format!(
            "mwait: deadline 1s passed; the run is queued for the full-suite lock ({})\n",
            log.display()
        )
    );
}

#[test]
fn deadline_while_queued_for_the_multi_slot_lock_until_the_next_stage() {
    let log = log_with("queued_multi", &format!("{}\n", multi_line()));
    let mut status = StatusFile::new(&log, STEPS).unwrap();
    status.stage(STAGE_SLOTS).unwrap();
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    assert_eq!(outcome, Outcome::Deadline(RunState::Queued(Lock::Multi)));
    assert_eq!(
        RunState::Queued(Lock::Multi).to_string(),
        "queued for the multi-slot lock"
    );

    status.stage(STAGE_RUN).unwrap();
    let outcome = wait::wait(&log, me(), deadline(SHORT), FAST).unwrap();
    let Outcome::Deadline(state) = outcome else {
        panic!("{outcome:?}")
    };
    assert_eq!(state.to_string(), "running: stage run, step 0 of 5");
}

#[test]
fn the_tail_follows_each_lock_until_its_taken_line() {
    let machine = waiting_line();
    let full = full_suite_line();
    let multi = multi_line();
    let cases: [(&str, &[&str], Option<Lock>); 7] = [
        ("full", &[&full], Some(Lock::FullSuite)),
        ("full_machine_taken", &[&full, LOCK_TAKEN], Some(Lock::FullSuite)),
        ("full_taken", &[&full, LOCK_TAKEN, FULL_SUITE_TAKEN], None),
        ("multi", &[&multi], Some(Lock::Multi)),
        ("multi_taken", &[&multi, LOCK_TAKEN], None),
        ("multi_then_machine", &[&multi, &machine], Some(Lock::Machine)),
        ("machine_full_taken", &[&machine, FULL_SUITE_TAKEN], Some(Lock::Machine)),
    ];
    for (name, lines, queued) in cases {
        let log = log_with(&format!("tail_lock_{name}"), &format!("{}\n", lines.join("\n")));
        let mut tail = LogTail::new(&log);
        tail.read_new().unwrap();
        assert_eq!(tail.queued(), queued, "{name}");
    }
}

fn write_job(root: &Path, id: &str, pid: u32, log: &str) -> JobPaths {
    let paths = JobPaths::new(&root.join(id));
    fs::create_dir_all(&paths.dir).unwrap();
    let meta = JobMeta {
        id: id.to_owned(),
        sha: "c40071b26aaaabbbbccccddddeeeeffff0000111".to_owned(),
        reference: "HEAD".to_owned(),
        check: "gate".to_owned(),
        args: Vec::new(),
        repo: "/r".to_owned(),
        cwd: "/r".to_owned(),
        pid,
        started: 1_762_900_000,
    };
    fs::write(&paths.meta, meta.to_string()).unwrap();
    fs::write(&paths.log, log).unwrap();
    paths
}

#[test]
fn a_job_target_by_id_or_folder() {
    let root = test_dir("jobs_root");
    let id = "20261111-140322-c40071b26-gate";
    let paths = write_job(&root, id, me(), "DONE exit 2\n");

    let request = args::parse(&["-".to_owned(), id.to_owned(), HANG_GUARD.to_owned()]).unwrap();
    let resolved = args::resolve(&request, &root).unwrap();
    assert_eq!(
        resolved,
        Resolved {
            log: paths.log.clone(),
            pid: me()
        }
    );
    let outcome = wait::wait(&resolved.log, resolved.pid, request.deadline, FAST).unwrap();
    assert!(matches!(outcome, Outcome::Done { code, .. } if code == "2"));

    let folder = paths.dir.to_str().unwrap().to_owned();
    let request = args::parse(&["-".to_owned(), folder, HANG_GUARD.to_owned()]).unwrap();
    assert_eq!(args::resolve(&request, Path::new("/none")).unwrap().log, paths.log);

    let request = args::parse(&["-".to_owned(), "no-such-job".to_owned(), HANG_GUARD.to_owned()]).unwrap();
    assert!(matches!(args::resolve(&request, &root), Err(WaitError::Usage(_))));
}

#[test]
fn bad_deadlines_and_command_lines_are_usage_errors() {
    let log = log_with("usage", "");
    let log = log.to_str().unwrap();
    for args in [
        &[log, "42", "0"][..],
        &[log, "42", "soon"],
        &[log, "42", "5d"],
        &[log, "42"],
        &["/no/such/folder/run.log", "42", "5s"],
    ] {
        let output = mwait(args);
        assert_eq!(output.status.code(), Some(USAGE_CODE), "{args:?}");
        let printed = stdout(&output);
        assert!(
            printed.starts_with("mwait: ") && printed.lines().count() == 1,
            "{printed}"
        );
    }
}

fn append(path: &Path, text: &str) {
    let mut file = OpenOptions::new().create(true).append(true).open(path).unwrap();
    file.write_all(text.as_bytes()).unwrap();
}

#[test]
fn the_tail_reads_only_complete_lines_and_only_new_bytes() {
    let path = test_dir("tail_partial").join("run.log");
    let mut tail = LogTail::new(&path);
    tail.read_new().unwrap();
    append(&path, "a FAIL 1\nDONE ex");
    tail.read_new().unwrap();
    assert_eq!((tail.done(), tail.fails().len()), (None, 1));
    append(&path, "it 7\n");
    tail.read_new().unwrap();
    assert_eq!((tail.done(), tail.fails().len()), (Some("7"), 1));
}

#[test]
fn the_tail_takes_the_unended_last_line_once_finished() {
    let path = log_with("tail_finish", "not DONE exit 0\nDONE exit 3");
    let mut tail = LogTail::new(&path);
    tail.read_new().unwrap();
    assert_eq!(tail.done(), None);
    tail.finish();
    assert_eq!(tail.done(), Some("3"));
}

#[test]
fn the_tail_reads_a_log_made_again_from_its_start() {
    let path = log_with("tail_again", "FAIL one\nFAIL two\n");
    let mut tail = LogTail::new(&path);
    tail.read_new().unwrap();
    fs::write(&path, "x\n").unwrap();
    tail.read_new().unwrap();
    assert!(tail.fails().is_empty());
}
