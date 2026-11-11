//! A job's check-ins (`mcheck::checkin` through `Config::checkin`), against the fixture's repo and a check-in root of
//! the test's own with a refused notify address and no self-flush: the job's own task, and a job under a parent task.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::net::TcpListener;
use std::path::Path;

use mcheck::checkin::{Delivery, PARENT_TASK_ENV, Settings};
use mjob::checks::{Check, Slots};
use mjob::runner::{self, CHECKIN_WRITER, Request, STEPS};
use support::{Fixture, assert_done, shell};

/// Prints the task the check's own check-ins would go under.
const TASK_ECHO: Check = shell("task-echo", &["sh", "-c", "echo task=$MCHECK_TASK"], Slots::Fixed(0));
const TABLE: &[Check] = &[TASK_ECHO];

fn settings(root: &Path, parent: Option<&str>) -> Settings {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let refused = listener.local_addr().unwrap().to_string();
    drop(listener);
    Settings {
        root: Some(root.as_os_str().to_owned()),
        writer: None,
        parent: parent.map(str::to_owned),
        delivery: Delivery {
            addr: Some(refused),
            budget: None,
            flush_lock: None,
            self_flush: None,
        },
    }
}

fn run(fixture: &Fixture, settings: Settings) -> (runner::Outcome, Vec<String>) {
    let mut config = fixture.config(TABLE, false);
    config.checkin = Some(settings.clone());
    let request = Request {
        reference: "HEAD".to_owned(),
        check: TASK_ECHO.name.to_owned(),
        args: Vec::new(),
    };
    let outcome = runner::run(&config, &request, &mut std::io::sink()).unwrap();
    let root = Path::new(settings.root.as_ref().unwrap());
    let journal = root.join("status/journal").join(format!("{CHECKIN_WRITER}.jsonl"));
    let lines = fs::read_to_string(journal)
        .unwrap()
        .lines()
        .map(str::to_owned)
        .collect();
    (outcome, lines)
}

/// Catches: a job that doesn't check in its start, each status stage in order or its done with the sha, or doesn't
/// hand its task to the check.
#[test]
fn a_job_checks_in_each_stage_and_hands_its_task_to_the_check() {
    let fixture = Fixture::new("checkin-own");
    let root = fixture.repo.parent().unwrap().join("mcheck");
    let (outcome, lines) = run(&fixture, settings(&root, None));
    let log = assert_done(&outcome, 0);
    let task = format!("mjob:{}", outcome.id);
    assert!(log.contains(&format!("task={task}\n")), "{log}");
    assert_eq!(lines.len(), 2 + STEPS as usize, "{lines:?}");
    assert!(
        lines[0].contains(&format!("\"task\":\"{task}\",\"kind\":\"start\",\"owner\":\"mjob\"")),
        "{}",
        lines[0]
    );
    assert!(
        lines[0].contains(&format!("\"log\":\"{}\"", outcome.paths.log.display())),
        "{}",
        lines[0]
    );
    for (index, stage) in ["worktree", "slots", "run", "report", "cleanup"].iter().enumerate() {
        let step = format!("\"stage\":\"{stage}\",\"n\":{},\"total\":{STEPS}", index + 1);
        assert!(lines[index + 1].contains(&step), "{}", lines[index + 1]);
    }
    let done = lines.last().unwrap();
    assert!(
        done.ends_with(&format!("\"result\":\"pass\",\"sha\":\"{}\"}}", fixture.first)),
        "{done}"
    );
}

/// Catches: a job under a parent task that opens a task of its own or hands the check its own task instead of the
/// parent's.
#[test]
fn under_a_parent_the_job_steps_the_parent_and_passes_it_on() {
    let fixture = Fixture::new("checkin-parent");
    let root = fixture.repo.parent().unwrap().join("mcheck");
    let (outcome, lines) = run(&fixture, settings(&root, Some("land:b4-x")));
    let log = assert_done(&outcome, 0);
    assert!(log.contains("task=land:b4-x\n"), "{log}");
    assert_eq!(lines.len(), 1 + STEPS as usize, "{lines:?}");
    assert!(
        lines
            .iter()
            .all(|line| line.contains("\"task\":\"land:b4-x\",\"kind\":\"step\"")),
        "{lines:?}"
    );
    assert!(lines[0].contains("\"stage\":\"mjob: worktree\""), "{}", lines[0]);
    assert!(
        lines.last().unwrap().contains("\"stage\":\"mjob: done pass\""),
        "{lines:?}"
    );
    assert_eq!(PARENT_TASK_ENV, "MCHECK_TASK");
}
