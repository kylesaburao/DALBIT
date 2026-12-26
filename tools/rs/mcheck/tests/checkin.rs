//! Check-ins from inside another tool (`mcheck::checkin`): a run's own task, the parent scheme, dropped values, and
//! the delivery's self-flush program. Every test uses its own root, a refused notify address and no self-flush unless
//! it checks one.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::ffi::OsString;
use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::Path;
use std::time::{Duration, Instant};

use mcheck::call::Written;
use mcheck::checkin::{self, CheckIn, Delivery, Identity, PARENT_TASK_ENV, Settings};
use support::{lines, refused_addr, test_dir};

const WRITER: &str = "tool";
const TASK: &str = "suites:42-1";
const LABEL: &str = "run_suites";
const SHA: &str = "0123456789abcdef0123456789abcdef01234567";
/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it is reported as a hang.
const HANG_GUARD: Duration = Duration::from_secs(600);
/// How often the self-flush test looks for its fake program's output.
const SPAWN_POLL: Duration = Duration::from_millis(20);

fn settings(root: &Path, parent: Option<&str>) -> Settings {
    Settings {
        root: Some(root.as_os_str().to_owned()),
        writer: None,
        parent: parent.map(str::to_owned),
        delivery: Delivery {
            addr: Some(refused_addr()),
            budget: None,
            flush_lock: Some(root.join("flush.lock").into_os_string()),
            self_flush: None,
        },
    }
}

fn identity(root: &Path) -> Identity<'_> {
    Identity {
        default_writer: WRITER,
        label: LABEL,
        task: TASK,
        title: "run_suites, 2 suites",
        log: Some(Path::new("run.log")),
        cwd: root,
    }
}

/// Catches: a run with no parent that writes no start or done, writes them out of order, or loses its pid, log or sha.
#[test]
fn an_own_task_starts_steps_and_ends_with_the_sha_in_order() {
    let root = test_dir("checkin-own");
    let mut checkin = CheckIn::begin(settings(&root, None), &identity(&root)).unwrap();
    assert!(checkin.owns_task());
    assert_eq!(checkin.child_env(), (PARENT_TASK_ENV, TASK));
    checkin.step("lock", 0, 2);
    checkin.step("suites, last a 0.1s, slot wait 0.0s", 1, 2);
    checkin.done(false, Some(SHA));
    let lines = lines(&root, WRITER);
    assert_eq!(lines.len(), 4, "{lines:?}");
    let pid = std::process::id();
    let log = root.join("run.log");
    assert!(
        lines[0].contains(&format!(
            "\"task\":\"{TASK}\",\"kind\":\"start\",\"owner\":\"{WRITER}\",\"title\":\"run_suites, 2 suites\",\
             \"pid\":{pid},\"log\":\"{}\"",
            log.display()
        )),
        "{}",
        lines[0]
    );
    assert!(
        lines[1].ends_with("\"kind\":\"step\",\"stage\":\"lock\",\"n\":0,\"total\":2}"),
        "{}",
        lines[1]
    );
    assert!(
        lines[2].contains("\"stage\":\"suites, last a 0.1s, slot wait 0.0s\",\"n\":1"),
        "{}",
        lines[2]
    );
    assert!(
        lines[3].ends_with(&format!("\"kind\":\"done\",\"result\":\"fail\",\"sha\":\"{SHA}\"}}")),
        "{}",
        lines[3]
    );
}

/// Catches: a child run that opens or closes a task of its own under a parent, or whose steps can't be told from the
/// parent's own.
#[test]
fn under_a_parent_the_run_writes_labelled_steps_only() {
    let root = test_dir("checkin-parent");
    let mut checkin = CheckIn::begin(settings(&root, Some("land:b4-x")), &identity(&root)).unwrap();
    assert!(!checkin.owns_task());
    assert_eq!(checkin.child_env(), (PARENT_TASK_ENV, "land:b4-x"));
    checkin.step("lock", 0, 3);
    checkin.done(true, Some(SHA));
    let lines = lines(&root, WRITER);
    assert_eq!(lines.len(), 2, "{lines:?}");
    assert!(
        lines[0]
            .contains("\"task\":\"land:b4-x\",\"kind\":\"step\",\"stage\":\"run_suites: lock\",\"n\":0,\"total\":3")
    );
    assert!(
        lines[1].ends_with("\"stage\":\"run_suites: done pass\",\"n\":3,\"total\":3}"),
        "{}",
        lines[1]
    );
    assert!(
        !lines
            .iter()
            .any(|line| line.contains("\"kind\":\"start\"") || line.contains("\"kind\":\"done\""))
    );
}

/// Catches: a value mcheck's command line refuses (a zero step count, a non-hex sha, a bad writer or task) reaching the
/// journal, or a check-in that fails its tool instead of dropping it.
#[test]
fn values_mcheck_refuses_are_dropped() {
    let root = test_dir("checkin-dropped");
    let mut checkin = CheckIn::begin(settings(&root, None), &identity(&root)).unwrap();
    checkin.step("none", 0, 0);
    checkin.step("past", 3, 2);
    checkin.step("two\nlines", 1, 2);
    checkin.done(true, Some("unresolved"));
    checkin.done(true, None);
    let lines = lines(&root, WRITER);
    assert_eq!(lines.len(), 2, "{lines:?}");
    assert!(
        lines[1].ends_with("\"kind\":\"done\",\"result\":\"pass\"}"),
        "{}",
        lines[1]
    );
    let mut bad_writer = settings(&root, None);
    bad_writer.writer = Some("a b".to_owned());
    assert!(CheckIn::begin(bad_writer, &identity(&root)).is_none());
    let bad_task = Identity {
        task: "suites:a b",
        ..identity(&root)
    };
    assert!(CheckIn::begin(settings(&root, None), &bad_task).is_none());
}

/// Catches: a self-flush that starts the host tool instead of mcheck, or loses the flush lock a test or override set.
#[test]
fn a_failed_notify_starts_the_named_program_as_the_self_flush() {
    let root = test_dir("checkin-self-flush");
    let out = root.join("flush-args");
    let program = root.join("fake-mcheck");
    fs::write(
        &program,
        format!(
            "#!/bin/sh\necho \"$* $MCHECK_FLUSH_LOCK $MCHECK_ROOT\" > {}.tmp && mv {0}.tmp {0}\n",
            out.display()
        ),
    )
    .unwrap();
    fs::set_permissions(&program, fs::Permissions::from_mode(0o755)).unwrap();
    let mut delivery = settings(&root, None).delivery;
    delivery.self_flush = Some(OsString::from(&program));
    let written = Written {
        root: root.clone(),
        journal: root.join("j.jsonl"),
        line: "{}\n".to_owned(),
    };
    assert!(checkin::deliver(&written, &delivery).is_err());
    let began = Instant::now();
    while !out.exists() {
        assert!(
            began.elapsed() < HANG_GUARD,
            "hang: no self-flush output within {HANG_GUARD:?}"
        );
        std::thread::sleep(SPAWN_POLL);
    }
    let lock = root.join("flush.lock");
    assert_eq!(
        fs::read_to_string(&out).unwrap().trim_end(),
        format!("flush --when-due {} {}", lock.display(), root.display())
    );
}

#[test]
fn embedded_and_cli_writers_share_the_same_generation() {
    let root = test_dir("embedded-cli");
    let mut checkin = CheckIn::begin(settings(&root, None), &identity(&root)).unwrap();
    checkin.done(true, None);
    assert!(
        support::run(&root, &["note", TASK, "cli", "--writer", WRITER])
            .status
            .success()
    );
    let rows = lines(&root, WRITER);
    assert_eq!(rows.len(), 3);
    assert_eq!(support::int(&rows[2], "seq"), 3);
}
