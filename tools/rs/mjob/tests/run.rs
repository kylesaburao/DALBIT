//! `mjob run` end to end against a temp git repo, a test jobs root and a test pool, with fake checks: the printed
//! lines, the meta, the report's grouping and order, DONE as the log's last line, the status stages and done field,
//! sources loaded after the worktree, worktree removal and --keep, a bad ref, slots held with the held env reaching
//! the child, the WORKERS_MAX read and its error, and usage errors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::path::Path;
use std::sync::mpsc;
use std::thread;
use std::time::{Duration, Instant};

use common::jobs::{UNRESOLVED_SHA, parse_meta};
use common::machine_lock::{LOCK_HELD_ENV, Pool};
use common::runlog::wait_command;
use common::status;
use mjob::checks::{Args, Check, Slots};
use mjob::runner::{
    self, PRINT_JOB, PRINT_LOG, PRINT_PID, PRINT_STATUS, PRINT_WAIT, RunError, STAGE_CLEANUP, STEP_FAILED_EXIT, STEPS,
    WAIT_DEADLINE, make_job_dir,
};
use support::{Fixture, POOL_SIZE, assert_done, git, log_text, shell};

const FAILING: Check = shell(
    "failing",
    &[
        "sh",
        "-c",
        "echo PASS a; echo FAIL x 1.5 y; echo FAIL b 7; echo FAIL x 2 y >&2; echo FAIL x 3 y; echo FAIL b 8; \
         echo FAILED c; exit 3",
    ],
    Slots::Fixed(0),
);
const PASSING: Check = shell(
    "passing",
    &["sh", "-c", "cat README; cat ../job.log.status"],
    Slots::Fixed(0),
);
/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it has hung.
const HANG_GUARD: Duration = Duration::from_secs(600);
/// How often a wait looks for its event.
const POLL: Duration = Duration::from_millis(10);
/// Holds its slots until the test writes `go` (with a hang guard of [`HANG_GUARD`]: 12000 looks 0.05 s apart, then a
/// `hang` line and exit 1), so the test sees the slots held whatever the load.
const HELD: Check = shell(
    "held",
    &[
        "sh",
        "-c",
        "echo ready; i=0; while [ ! -f ../go ]; do [ $i -ge 12000 ] && { echo hang: no go file; exit 1; }; \
         sleep 0.05; i=$((i+1)); done; echo held=$MOONLIGHT_LOCK_HELD",
    ],
    Slots::Fixed(2),
);
const TOO_MANY: Check = shell("too-many", &["sh", "-c", "true"], Slots::Fixed(POOL_SIZE + 2));
const WORKERS: Check = shell(
    "workers",
    &["sh", "-c", "echo held=$MOONLIGHT_LOCK_HELD"],
    Slots::FromFile {
        file: "studio/context/seoul_fork.py",
        name: "WORKERS_MAX",
    },
);
const IN_SUB: Check = Check {
    name: "in-sub",
    about: "a test check in a subfolder",
    argv: &["sh", "-c", "pwd; echo made > \"$0\"", "{jobdir}/out.txt"],
    arg_flag: None,
    workdir: "sub",
    slots: Slots::Fixed(0),
    args: Args::Optional,
};
const NEEDS_ARGS: Check = Check {
    name: "needs-args",
    about: "a test check with required arguments",
    argv: &["sh", "-c", "echo \"$@\"", "sh"],
    arg_flag: Some("--only"),
    workdir: "",
    slots: Slots::Fixed(0),
    args: Args::Required,
};
const TABLE: &[Check] = &[FAILING, PASSING, HELD, TOO_MANY, WORKERS, IN_SUB, NEEDS_ARGS];

#[test]
fn failing_check_report_log_and_status() {
    let fixture = Fixture::new("failing_check_report_log_and_status");
    let (outcome, printed) = fixture.run(TABLE, false, "HEAD", "failing", &[]);
    assert_eq!(outcome.exit, 3);

    let lines: Vec<&str> = printed.lines().collect();
    let pid = std::process::id();
    assert_eq!(
        lines,
        vec![
            format!("{PRINT_JOB} {}", outcome.id),
            format!("{PRINT_LOG} {}", outcome.paths.log.display()),
            format!("{PRINT_STATUS} {}", outcome.paths.status.display()),
            format!("{PRINT_PID} {pid}"),
            format!("{PRINT_WAIT} {}", wait_command(&outcome.paths.log, pid, WAIT_DEADLINE)),
        ]
    );
    let short = &fixture.first[..9];
    assert!(outcome.id.ends_with(&format!("-{short}-failing")), "{}", outcome.id);

    let meta = parse_meta(&fs::read_to_string(&outcome.paths.meta).unwrap()).unwrap();
    assert_eq!(
        (meta.sha.as_str(), meta.reference.as_str()),
        (fixture.first.as_str(), "HEAD")
    );
    assert_eq!((meta.check.as_str(), meta.pid), ("failing", pid));

    let log = assert_done(&outcome, 3);
    assert!(log.contains("FAIL x 2 y\n"), "stderr reaches the log: {log}");

    let report = fs::read_to_string(&outcome.paths.report).unwrap();
    let expected_tail = "total FAIL lines 6, distinct 3\n3 FAIL x # y\n2 FAIL b #\n1 FAILED c\n";
    assert!(report.ends_with(expected_tail), "{report}");
    let header: Vec<&str> = report.lines().take(5).collect();
    assert_eq!(header[0], format!("job {}", outcome.id));
    assert_eq!(header[1], "check failing");
    assert_eq!(header[2], format!("sha {}", fixture.first));
    assert_eq!(header[3], "exit 3");
    assert!(
        header[4].starts_with("elapsed ") && header[4].ends_with('s'),
        "{report}"
    );

    let done = status::read(&outcome.paths.log).unwrap();
    assert_eq!(done.done, Some(3));
    assert_eq!(
        (done.stage.as_str(), done.step, done.steps),
        (STAGE_CLEANUP, STEPS, STEPS)
    );
    assert!(done.sources_loaded);
    let status_text = fs::read_to_string(&outcome.paths.status).unwrap();
    assert!(
        status_text.ends_with("; sources loaded; done exit 3\n"),
        "{status_text}"
    );

    assert!(!outcome.paths.worktree.exists());
    assert!(!git(&fixture.repo, &["worktree", "list"]).contains("/wt"));
}

#[test]
fn stages_while_running_and_the_sha_checked_out() {
    let fixture = Fixture::new("stages_while_running_and_the_sha_checked_out");
    support::commit(&fixture.repo, "second", &[("README", "second\n")]);
    let (outcome, _) = fixture.run(TABLE, false, &fixture.first, "passing", &[]);
    assert_eq!(outcome.exit, 0);
    let log = assert_done(&outcome, 0);
    assert!(log.contains("\nfirst\n"), "the job runs at its sha: {log}");
    let pid = std::process::id();
    assert!(
        log.contains(&format!("pid {pid}; stage run; step 3 of 5; started ")),
        "the run stage while the check runs: {log}"
    );
    let running_status = log.lines().find(|line| line.starts_with("pid ")).unwrap();
    let running = status::parse(running_status).unwrap();
    assert!(running.sources_loaded && running.done.is_none(), "{running_status}");
    assert!(
        fs::read_to_string(&outcome.paths.report)
            .unwrap()
            .contains("total FAIL lines 0, distinct 0\n")
    );
}

#[test]
fn keep_leaves_the_worktree() {
    let fixture = Fixture::new("keep_leaves_the_worktree");
    let (outcome, _) = fixture.run(TABLE, true, "main", "passing", &[]);
    assert_eq!(outcome.exit, 0);
    let log = assert_done(&outcome, 0);
    assert!(log.contains("mjob: kept worktree "), "{log}");
    assert_eq!(
        fs::read_to_string(outcome.paths.worktree.join("README")).unwrap(),
        "first\n"
    );
    let listed = git(&fixture.repo, &["worktree", "list", "--porcelain"]);
    let worktree = outcome.paths.worktree.canonicalize().unwrap();
    assert!(listed.contains(&worktree.display().to_string()), "{listed}");
}

#[test]
fn bad_ref_ends_with_done_and_a_reason() {
    let fixture = Fixture::new("bad_ref_ends_with_done_and_a_reason");
    let (outcome, printed) = fixture.run(TABLE, false, "no-such-ref", "passing", &[]);
    assert_eq!(outcome.exit, STEP_FAILED_EXIT);
    assert!(
        outcome.id.contains(&format!("-{UNRESOLVED_SHA}-passing")),
        "{}",
        outcome.id
    );
    assert!(printed.starts_with(&format!("{PRINT_JOB} {}", outcome.id)));
    let log = assert_done(&outcome, STEP_FAILED_EXIT);
    assert!(
        log.contains("mjob: error: ref \"no-such-ref\" names no commit\n"),
        "{log}"
    );
    let done = status::read(&outcome.paths.log).unwrap();
    assert_eq!(done.done, Some(STEP_FAILED_EXIT));
    assert!(!done.sources_loaded);
    let meta = parse_meta(&fs::read_to_string(&outcome.paths.meta).unwrap()).unwrap();
    assert_eq!(meta.sha, UNRESOLVED_SHA);
    let report = fs::read_to_string(&outcome.paths.report).unwrap();
    assert!(report.contains(&format!("\nexit {STEP_FAILED_EXIT}\n")), "{report}");
    assert!(!outcome.paths.worktree.exists());
}

#[test]
fn held_slots_and_env_reach_the_child() {
    let fixture = Fixture::new("held_slots_and_env_reach_the_child");
    let (sender, finished) = mpsc::channel();
    let runner = {
        let fixture = fixture.clone();
        thread::spawn(move || {
            let result = fixture.run(TABLE, false, "HEAD", "held", &[]);
            sender.send(()).unwrap();
            result
        })
    };
    let log = wait_for_log_line(&fixture.jobs_root, "ready");
    let probe = Pool::new(&fixture.pool, Some(POOL_SIZE), 0).unwrap();
    assert_eq!(
        probe.probe_held().unwrap().len(),
        2,
        "mjob holds two slots while the check runs"
    );
    assert!(finished.try_recv().is_err());
    fs::write(log.parent().unwrap().join("go"), "").unwrap();
    let (outcome, _) = runner.join().unwrap();
    assert_eq!(outcome.exit, 0);
    let log = assert_done(&outcome, 0);
    assert!(
        log.contains(&format!("held={}\n", std::process::id())),
        "{LOCK_HELD_ENV}: {log}"
    );
    assert!(log.contains("mjob: holding slots: 2\n"), "{log}");
    assert!(
        probe.probe_held().unwrap().is_empty(),
        "the slots are freed after the run"
    );
}

/// Waits for a job log under `root` holding the line `line`, failing as a hang at [`HANG_GUARD`]; the log's path.
fn wait_for_log_line(root: &Path, line: &str) -> std::path::PathBuf {
    let start = Instant::now();
    loop {
        if let Ok(entries) = fs::read_dir(root) {
            for entry in entries.flatten() {
                let log = entry.path().join("job.log");
                if fs::read_to_string(&log).is_ok_and(|text| text.lines().any(|found| found == line)) {
                    return log;
                }
            }
        }
        assert!(
            start.elapsed() < HANG_GUARD,
            "hang: no {line} line within {HANG_GUARD:?}"
        );
        thread::sleep(POLL);
    }
}

#[test]
fn slots_past_the_pool_size_are_clamped() {
    let fixture = Fixture::new("slots_past_the_pool_size_are_clamped");
    let (outcome, _) = fixture.run(TABLE, false, "HEAD", "too-many", &[]);
    assert_eq!(outcome.exit, 0);
    let log = assert_done(&outcome, 0);
    assert!(log.contains(&format!("mjob: holding slots: {POOL_SIZE}\n")), "{log}");
    assert!(log.contains("exceed the pool's size"), "{log}");
}

#[test]
fn workers_max_is_read_from_the_job_worktree() {
    let fixture = Fixture::new("workers_max_is_read_from_the_job_worktree");
    let with = support::commit(
        &fixture.repo,
        "workers",
        &[(
            "studio/context/seoul_fork.py",
            "\"\"\"At most WORKERS_MAX children.\"\"\"\nWORKERS_MAX = 2         # children at once, at most\n",
        )],
    );
    let without = support::commit(
        &fixture.repo,
        "no workers",
        &[("studio/context/seoul_fork.py", "WORKERS = 2\n")],
    );

    let (outcome, _) = fixture.run(TABLE, false, &with, "workers", &[]);
    assert_eq!(outcome.exit, 0);
    let log = assert_done(&outcome, 0);
    assert!(log.contains("mjob: holding slots: 2\n"), "{log}");
    assert!(log.contains(&format!("held={}\n", std::process::id())), "{log}");

    let (outcome, _) = fixture.run(TABLE, false, &without, "workers", &[]);
    assert_eq!(outcome.exit, STEP_FAILED_EXIT);
    let log = assert_done(&outcome, STEP_FAILED_EXIT);
    assert!(
        log.contains("seoul_fork.py: no line `WORKERS_MAX = <n>` found"),
        "{log}"
    );
    assert!(!log.contains("held="), "the check does not run: {log}");
    assert!(!outcome.paths.worktree.exists(), "the worktree is still removed");
}

#[test]
fn workdir_and_jobdir_field() {
    let fixture = Fixture::new("workdir_and_jobdir_field");
    support::commit(&fixture.repo, "sub", &[("sub/file", "x\n")]);
    let (outcome, _) = fixture.run(TABLE, false, "HEAD", "in-sub", &[]);
    assert_eq!(outcome.exit, 0);
    let log = log_text(&outcome);
    assert!(log.lines().any(|line| line.ends_with("/wt/sub")), "{log}");
    assert_eq!(fs::read_to_string(outcome.paths.dir.join("out.txt")).unwrap(), "made\n");
}

#[test]
fn flagged_args_and_usage_errors() {
    let fixture = Fixture::new("flagged_args_and_usage_errors");
    let (outcome, _) = fixture.run(TABLE, false, "HEAD", "needs-args", &["a", "b"]);
    assert!(log_text(&outcome).contains("\n--only a --only b\n"));

    let config = fixture.config(TABLE, false);
    for (check, args) in [("needs-args", Vec::new()), ("nope", Vec::new())] {
        let request = runner::Request {
            reference: "HEAD".to_owned(),
            check: check.to_owned(),
            args,
        };
        let jobs_before = fs::read_dir(&fixture.jobs_root).unwrap().count();
        let result = runner::run(&config, &request, &mut Vec::new());
        assert!(matches!(result, Err(RunError::Usage(_))), "{check}");
        assert_eq!(
            fs::read_dir(&fixture.jobs_root).unwrap().count(),
            jobs_before,
            "no job folder"
        );
    }
}

#[test]
fn job_ids_of_one_second_get_a_suffix() {
    let root = support::test_dir("job_ids_of_one_second_get_a_suffix");
    let (first, _) = make_job_dir(&root, "20261111-140322-abc-gate").unwrap();
    let (second, dir) = make_job_dir(&root, "20261111-140322-abc-gate").unwrap();
    assert_eq!(first, "20261111-140322-abc-gate");
    assert_eq!(second, "20261111-140322-abc-gate-2");
    assert!(dir.is_dir());
}

/// A writer that always fails, standing for a closed stdout.
struct Broken;

impl std::io::Write for Broken {
    fn write(&mut self, _: &[u8]) -> std::io::Result<usize> {
        Err(std::io::Error::other("stdout closed"))
    }

    fn flush(&mut self) -> std::io::Result<()> {
        Ok(())
    }
}

#[test]
fn a_setup_failure_after_the_log_still_ends_it() {
    let fixture = Fixture::new("a_setup_failure_after_the_log_still_ends_it");
    let request = runner::Request {
        reference: "HEAD".to_owned(),
        check: "passing".to_owned(),
        args: Vec::new(),
    };
    let result = runner::run(&fixture.config(TABLE, false), &request, &mut Broken);
    assert!(matches!(result, Err(RunError::Setup(_))));
    let dir = fs::read_dir(&fixture.jobs_root)
        .unwrap()
        .next()
        .unwrap()
        .unwrap()
        .path();
    let log = fs::read_to_string(dir.join("job.log")).unwrap();
    assert_eq!(
        log,
        format!("mjob: error: stdout closed\nDONE exit {STEP_FAILED_EXIT}\n")
    );
    assert_eq!(status::read(&dir.join("job.log")).unwrap().done, Some(STEP_FAILED_EXIT));
}
