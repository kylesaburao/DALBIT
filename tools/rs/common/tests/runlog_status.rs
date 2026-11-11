//! A run's log and its status file on disk: the log ends on its DONE line, a second handle's lines land in order,
//! and the status file round-trips through the writer and the parser with atomic writes.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::io::Write;

use common::runlog::{DONE_PREFIX, RunLog};
use common::status::{self, STAGE_START, StatusFile, TEMP_SUFFIX, status_path};
use support::test_dir;

#[test]
fn log_ends_on_done_line() {
    let path = test_dir("log_ends_on_done_line").join("run.log");
    let mut log = RunLog::create(&path).unwrap();
    log.line("step one").unwrap();
    log.line("step two").unwrap();
    log.finish(3).unwrap();
    let text = fs::read_to_string(&path).unwrap();
    assert_eq!(text, "step one\nstep two\nDONE exit 3\n");
    assert!(text.lines().last().unwrap().starts_with(DONE_PREFIX));
}

#[test]
fn writer_appends_in_order() {
    let path = test_dir("writer_appends_in_order").join("run.log");
    let mut log = RunLog::create(&path).unwrap();
    log.line("first").unwrap();
    let mut child = log.writer().unwrap();
    child.write_all(b"from the child\n").unwrap();
    drop(child);
    log.finish(0).unwrap();
    assert_eq!(
        fs::read_to_string(&path).unwrap(),
        "first\nfrom the child\nDONE exit 0\n"
    );
}

#[test]
fn status_file_round_trip() {
    let log = test_dir("status_file_round_trip").join("run.log");
    let mut file = StatusFile::new(&log, 6).unwrap();
    let first = status::read(&log).unwrap();
    assert_eq!(first.pid, std::process::id());
    assert_eq!((first.stage.as_str(), first.step, first.steps), (STAGE_START, 0, 6));
    assert!(!first.sources_loaded && first.done.is_none());

    file.stage("build").unwrap();
    file.step(2).unwrap();
    file.sources_loaded().unwrap();
    let running = status::read(&log).unwrap();
    assert_eq!(&running, file.status());
    assert_eq!(
        (running.stage.as_str(), running.step, running.sources_loaded),
        ("build", 2, true)
    );

    assert!(file.stage("a; b").is_err());
    assert!(file.step(7).is_err());
    file.done(0).unwrap();
    let done = status::read(&log).unwrap();
    assert_eq!(done.done, Some(0));
    let text = fs::read_to_string(status_path(&log)).unwrap();
    assert_eq!(text.lines().count(), 1);
    assert!(text.ends_with("; sources loaded; done exit 0\n"), "{text}");

    let mut temp = status_path(&log).into_os_string();
    temp.push(TEMP_SUFFIX);
    assert!(!std::path::Path::new(&temp).exists());
}
