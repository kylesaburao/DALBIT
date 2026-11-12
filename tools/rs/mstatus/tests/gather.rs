//! The gatherers against temp sources (never the machine's jobs root, pool or places): job states from meta and
//! status files, a missing jobs root, the pool and full-suite probes, places.sh's lines and failure, and branches from
//! a temp repo with an `origin/main` ref and a worktree.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

use common::jobs::{JobMeta, JobPaths};
use common::machine_lock::{Pool, hold_full_suite};
use common::status::{Status, unix_now};
use mstatus::gather::{self, Sources, jobs, places, pool};
use mstatus::model::JobState;

fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("mstatus-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn git(dir: &Path, args: &[&str]) -> String {
    let output = Command::new("git")
        .arg("-C")
        .arg(dir)
        .args([
            "-c",
            "user.name=t",
            "-c",
            "user.email=t@t",
            "-c",
            "commit.gpgsign=false",
        ])
        .args(["-c", "core.hooksPath=/dev/null"])
        .args(args)
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8(output.stdout).unwrap().trim().to_owned()
}

/// A job folder named `id` with a meta file (pid `pid`, started `started`) and, when given, a status.
fn job(root: &Path, id: &str, pid: u32, started: u64, status: Option<Status>) {
    let paths = JobPaths::new(&root.join(id));
    fs::create_dir_all(&paths.dir).unwrap();
    let meta = JobMeta {
        id: id.to_owned(),
        sha: "c40071b26aaaabbbbccccdddd".to_owned(),
        reference: "HEAD".to_owned(),
        check: "gate".to_owned(),
        args: Vec::new(),
        repo: "/r".to_owned(),
        cwd: "/r".to_owned(),
        pid,
        started,
    };
    fs::write(&paths.meta, meta.to_string()).unwrap();
    if let Some(status) = status {
        fs::write(&paths.status, format!("{status}\n")).unwrap();
    }
}

fn status(pid: u32, started: u64, elapsed: u64, done: Option<i32>) -> Status {
    Status {
        pid,
        stage: "run".to_owned(),
        step: 3,
        steps: 5,
        started,
        elapsed,
        sources_loaded: true,
        done,
    }
}

/// The pid of a process that has ended.
fn dead_pid() -> u32 {
    let mut child = Command::new("true").spawn().unwrap();
    let pid = child.id();
    child.wait().unwrap();
    pid
}

#[test]
fn job_states_and_order() {
    let root = test_dir("job_states_and_order");
    let now = unix_now().unwrap();
    let me = std::process::id();
    let gone = dead_pid();
    job(&root, "a-running", me, now - 100, Some(status(me, now - 100, 5, None)));
    job(&root, "b-done", me, now - 50, Some(status(me, now - 50, 7, Some(1))));
    job(&root, "c-dead", gone, now - 30, Some(status(gone, now - 30, 9, None)));
    job(
        &root,
        "d-old",
        me,
        now - 90_000,
        Some(status(me, now - 90_000, 9, Some(0))),
    );
    job(&root, "e-no-status", gone, now - 10, None);
    job(
        &root,
        "g-old-dead",
        gone,
        now - 90_000,
        Some(status(gone, now - 90_000, 9, None)),
    );
    fs::create_dir_all(root.join("f-no-meta")).unwrap();

    let found = jobs::gather(&root, now, 24, jobs::pid_alive).unwrap();
    let shown: Vec<(&str, &JobState)> = found.rows.iter().map(|row| (row.id.as_str(), &row.state)).collect();
    assert_eq!(shown[0], ("a-running", &JobState::Running));
    assert_eq!(found.rows[0].elapsed, 100, "live elapsed while running");
    let ids: Vec<&str> = shown.iter().map(|(id, _)| *id).collect();
    assert_eq!(ids, vec!["a-running", "f-no-meta", "e-no-status", "c-dead", "b-done"]);
    assert_eq!(found.rows[4].state, JobState::Done(1));
    assert_eq!(found.rows[4].elapsed, 7);
    assert_eq!(found.rows[3].state, JobState::Dead);
    assert_eq!(
        found.rows[3].elapsed, 9,
        "a dead job's elapsed is its status's last write"
    );
    assert_eq!(found.rows[2].state, JobState::Dead);
    assert!(found.rows[2].stage.is_err());
    assert!(matches!(found.rows[1].state, JobState::Unreadable(_)));
    assert_eq!(found.rows[0].short, "c40071b26");
}

#[test]
fn missing_jobs_root_is_empty_and_not_created() {
    let root = test_dir("missing_jobs_root_is_empty_and_not_created").join("jobs");
    let found = jobs::gather(&root, 0, 24, |_| true).unwrap();
    assert!(found.rows.is_empty() && found.more == 0);
    assert!(!root.exists());
}

#[test]
fn pool_and_full_suite_probes() {
    let dir = test_dir("pool_and_full_suite_probes");
    let pool_path = dir.join("pool.lock");
    let full_suite = dir.join("pool.lock.fullsuite");
    let holder = Pool::new(&pool_path, Some(3), 0).unwrap();
    let slot = holder.take().unwrap();
    let found = pool::gather(&pool_path, Some(3), &full_suite).unwrap();
    assert_eq!((found.free, found.size, found.full_suite), (2, 3, Ok(None)));
    let held = hold_full_suite(&full_suite).unwrap();
    let found = pool::gather(&pool_path, Some(3), &full_suite).unwrap();
    let text = found.full_suite.unwrap().unwrap();
    assert!(text.starts_with(&format!("pid {} in ", std::process::id())), "{text}");
    drop(held);
    holder.release(slot).unwrap();
}

fn script(main: &Path, text: &str) {
    let path = main.join(places::PLACES_SCRIPT);
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(&path, text).unwrap();
    fs::set_permissions(&path, fs::Permissions::from_mode(0o755)).unwrap();
}

#[test]
fn places_lines_and_failure() {
    let main = test_dir("places_lines_and_failure");
    script(&main, "#!/bin/sh\necho \"$1 from $(basename \"$PWD\")\"\n");
    let found = places::gather(&main, places::PLACES_SCRIPT);
    assert_eq!(found.lines, vec!["status from places_lines_and_failure"]);
    assert_eq!(found.failure, None);

    script(&main, "#!/bin/sh\necho one\necho broke >&2\nexit 3\n");
    let found = places::gather(&main, places::PLACES_SCRIPT);
    assert_eq!(found.lines, vec!["one", "broke"]);
    assert!(found.failure.unwrap().contains('3'));

    let found = places::gather(&main.join("nowhere"), places::PLACES_SCRIPT);
    assert!(found.failure.unwrap().contains("did not start"));
}

#[test]
fn one_screen_from_a_temp_repo() {
    let dir = test_dir("one_screen_from_a_temp_repo");
    let repo = dir.join("repo");
    fs::create_dir_all(&repo).unwrap();
    git(&repo, &["init", "-q", "-b", "main"]);
    assert_eq!(
        Path::new(&git(&repo, &["rev-parse", "--show-toplevel"]))
            .canonicalize()
            .unwrap(),
        repo.canonicalize().unwrap()
    );
    script(&repo, "#!/bin/sh\necho places ok\n");
    git(&repo, &["add", "-A"]);
    git(&repo, &["commit", "-q", "-m", "first"]);
    git(&repo, &["update-ref", "refs/remotes/origin/main", "HEAD"]);
    git(&repo, &["branch", "landed"]);
    let feature = dir.join("feature-wt");
    git(
        &repo,
        &["worktree", "add", "-q", "-b", "feature", &feature.to_string_lossy()],
    );
    for message in ["one", "two"] {
        git(&feature, &["commit", "-q", "--allow-empty", "-m", message]);
    }
    let progress = dir.join("progress-wt");
    git(
        &repo,
        &[
            "worktree",
            "add",
            "-q",
            "--orphan",
            "-b",
            "progress",
            &progress.to_string_lossy(),
        ],
    );
    git(
        &progress,
        &["commit", "-q", "--allow-empty", "-m", "progress: 1 events, b4"],
    );
    git(&repo, &["commit", "-q", "--allow-empty", "-m", "main moves"]);
    git(&repo, &["update-ref", "refs/remotes/origin/main", "HEAD"]);

    let sources = Sources {
        cwd: repo.clone(),
        upstream: "origin/main".to_owned(),
        jobs_root: dir.join("jobs"),
        pool_path: dir.join("pool.lock"),
        pool_size: Some(2),
        full_suite_path: dir.join("pool.lock.fullsuite"),
        places_script: places::PLACES_SCRIPT.to_owned(),
    };
    let now = unix_now().unwrap();
    let screen = gather::gather(&sources, now, 24);
    let branches = screen.branches.unwrap();
    assert_eq!(
        branches.rows.len(),
        1,
        "main and the landed branch are on origin/main, and progress is never listed"
    );
    let row = &branches.rows[0];
    assert_eq!((row.name.as_str(), row.counts.clone()), ("feature", Ok((2, 1))));
    let worktree = Path::new(row.worktree.as_deref().unwrap()).canonicalize().unwrap();
    assert_eq!(worktree, feature.canonicalize().unwrap());
    assert_eq!(screen.places.lines, vec!["places ok"]);
    assert_eq!(screen.pool.unwrap().free, 2);
    assert!(screen.jobs.unwrap().rows.is_empty());

    let later = gather::gather(&sources, now + 2 * 86_400, 24);
    assert!(later.branches.unwrap().rows.is_empty(), "outside the window");
}
