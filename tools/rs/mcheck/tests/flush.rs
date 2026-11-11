//! `mcheck flush` on a temp main checkout whose `origin` is a temp bare repository (never the real remote): one
//! commit for two flushes with nothing new, two writers on two days giving the expected files and bytes, an
//! interrupted flush recovering, a lost worktree and branch rebuilt from `origin/progress` without repeats, a
//! rejected push rebased and retried, `--if-due` skipping, and the detached self-flush when the server is down.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs::{self, File, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};
use std::thread;
use std::time::{Duration, Instant};

use mcheck::cli::Kind;
use mcheck::error::WRITTEN_EXIT;
use mcheck::event::render;
use mcheck::flush::due::{self, FLUSH_INTERVAL};
use mcheck::flush::{FLUSH_LOCK_ENV, STAMP_SUFFIX, copy, tree};
use support::{command, git, journal, repo, test_dir};

/// How long a test waits for a detached flush to finish.
const FLUSH_WAIT: Duration = Duration::from_secs(20);
/// How often it looks.
const FLUSH_POLL: Duration = Duration::from_millis(50);
/// A call's wall time with the server down stays under this, whatever the flush it starts takes.
const CALL_MAX: Duration = Duration::from_millis(800);

struct Setup {
    dir: PathBuf,
    root: PathBuf,
    origin: PathBuf,
    tree: PathBuf,
    lock: PathBuf,
}

impl Setup {
    fn new(name: &str) -> Self {
        let dir = test_dir(name);
        let origin = dir.join("origin.git");
        git(&dir, &["init", "-q", "--bare", "-b", "main", origin.to_str().unwrap()]);
        let root = dir.join("main");
        repo(&root);
        git(&root, &["remote", "add", "origin", origin.to_str().unwrap()]);
        for (key, value) in [
            ("user.name", "mcheck test"),
            ("user.email", "mcheck@test"),
            ("commit.gpgsign", "false"),
        ] {
            git(&root, &["config", key, value]);
        }
        Self {
            tree: dir.join("main-progress"),
            lock: dir.join("flush.lock"),
            dir,
            root,
            origin,
        }
    }

    fn stamp(&self) -> PathBuf {
        PathBuf::from(format!("{}{STAMP_SUFFIX}", self.lock.display()))
    }

    fn flush(&self, args: &[&str]) -> Output {
        let args: Vec<&str> = ["flush"].iter().chain(args).copied().collect();
        let output = command(&self.root, Some(&self.root), None, &args)
            .env(FLUSH_LOCK_ENV, &self.lock)
            .output()
            .unwrap();
        assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
        output
    }

    fn note(&self, text: &str) -> Duration {
        let began = Instant::now();
        let output = command(
            &self.root,
            Some(&self.root),
            None,
            &["note", "t", text, "--writer", "a"],
        )
        .env(FLUSH_LOCK_ENV, &self.lock)
        .output()
        .unwrap();
        assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
        began.elapsed()
    }

    fn commits(&self) -> usize {
        let output = Command::new("git")
            .arg("-C")
            .arg(&self.origin)
            .args(["rev-list", "--count", "progress", "--"])
            .output()
            .unwrap();
        String::from_utf8_lossy(&output.stdout).trim().parse().unwrap_or(0)
    }

    fn shown(&self, path: &str) -> String {
        git(&self.origin, &["show", &format!("progress:{path}")]) + "\n"
    }

    fn wait_for_commits(&self, count: usize) {
        let began = Instant::now();
        while self.commits() < count {
            assert!(began.elapsed() < FLUSH_WAIT, "no flush reached {count} commits");
            thread::sleep(FLUSH_POLL);
        }
    }
}

fn line(writer: &str, seq: u64, t: &str) -> String {
    render(
        writer,
        seq,
        t,
        Some("t"),
        &Kind::Note {
            text: format!("event {seq}"),
        },
    )
}

fn append(root: &Path, writer: &str, lines: &[String]) {
    let path = journal(root, writer);
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    let mut file = OpenOptions::new().append(true).create(true).open(path).unwrap();
    file.write_all(lines.concat().as_bytes()).unwrap();
}

fn stdout(output: &Output) -> String {
    String::from_utf8_lossy(&output.stdout).trim().to_owned()
}

#[test]
fn two_flushes_with_nothing_new_make_one_commit() {
    let s = Setup::new("flush-twice");
    append(&s.root, "a", &[line("a", 1, "2026-11-11T10:00:00.000Z")]);
    let first = stdout(&s.flush(&[]));
    assert!(
        first.starts_with("mcheck flush: copied 1 events; committed "),
        "{first}"
    );
    assert!(
        first.ends_with("\"progress: 1 events, a\"; pushed 1 commits to origin/progress"),
        "{first}"
    );
    let second = stdout(&s.flush(&[]));
    assert_eq!(second, "mcheck flush: nothing new; nothing to push");
    assert_eq!(s.commits(), 1);
}

#[test]
fn two_writers_on_two_days_give_the_expected_files_and_bytes() {
    let s = Setup::new("flush-days");
    let a = [
        line("a", 1, "2026-11-10T23:59:59.999Z"),
        line("a", 2, "2026-11-11T00:00:00.001Z"),
        line("a", 3, "2026-11-11T08:00:00.000Z"),
    ];
    let b = [line("b", 1, "2026-11-11T09:00:00.000Z")];
    let dotted = [line("a.b", 1, "2026-11-11T09:30:00.000Z")];
    append(&s.root, "a", &a);
    append(&s.root, "b", &b);
    append(&s.root, "a.b", &dotted);
    let out = stdout(&s.flush(&[]));
    assert!(out.contains("\"progress: 5 events, a, a.b, b\""), "{out}");
    assert_eq!(s.shown("progress/2026-11-10/a.jsonl"), a[0]);
    assert_eq!(
        s.shown("progress/2026-11-11/a.jsonl"),
        [a[1].clone(), a[2].clone()].concat()
    );
    assert_eq!(s.shown("progress/2026-11-11/b.jsonl"), b[0]);
    assert_eq!(s.shown("progress/2026-11-11/a.b.jsonl"), dotted[0]);
    let files = git(&s.origin, &["ls-tree", "-r", "--name-only", "progress"]);
    assert_eq!(
        files,
        "progress/2026-11-10/a.jsonl\nprogress/2026-11-11/a.b.jsonl\nprogress/2026-11-11/a.jsonl\n\
         progress/2026-11-11/b.jsonl"
    );
}

#[test]
fn an_interrupted_flush_is_completed_by_the_next() {
    let s = Setup::new("flush-interrupted");
    let a: Vec<String> = (1..=3).map(|seq| line("a", seq, "2026-11-11T10:00:00.000Z")).collect();
    append(&s.root, "a", &a);
    // A flush killed after its copy (and partway through writing the last line), before its commit.
    tree::ensure(&s.root, &s.tree).unwrap();
    assert_eq!(copy::copy(&s.root, &s.tree).unwrap().events, 3);
    let copied = s.tree.join("progress/2026-11-11/a.jsonl");
    let len = fs::metadata(&copied).unwrap().len();
    OpenOptions::new()
        .write(true)
        .open(&copied)
        .unwrap()
        .set_len(len - 10)
        .unwrap();
    let out = stdout(&s.flush(&[]));
    assert!(out.contains("\"progress: 3 events, a\""), "{out}");
    assert_eq!(s.shown("progress/2026-11-11/a.jsonl"), a.concat());
    assert_eq!(s.commits(), 1);
}

#[test]
fn a_lost_worktree_and_branch_are_rebuilt_from_origin_without_repeats() {
    let s = Setup::new("flush-rebuilt");
    append(&s.root, "a", &[line("a", 1, "2026-11-11T10:00:00.000Z")]);
    s.flush(&[]);
    fs::remove_dir_all(&s.tree).unwrap();
    git(&s.root, &["worktree", "prune"]);
    git(&s.root, &["branch", "-D", "progress"]);
    assert_eq!(stdout(&s.flush(&[])), "mcheck flush: nothing new; nothing to push");
    let upstream = git(&s.tree, &["rev-parse", "--abbrev-ref", "progress@{upstream}"]);
    assert_eq!(upstream, "origin/progress");
    append(&s.root, "a", &[line("a", 2, "2026-11-11T11:00:00.000Z")]);
    assert!(stdout(&s.flush(&[])).contains("\"progress: 1 events, a\""));
    assert_eq!(s.commits(), 2);
    let both = [
        line("a", 1, "2026-11-11T10:00:00.000Z"),
        line("a", 2, "2026-11-11T11:00:00.000Z"),
    ];
    assert_eq!(s.shown("progress/2026-11-11/a.jsonl"), both.concat());
}

#[test]
fn a_rejected_push_is_rebased_and_retried_never_forced() {
    let s = Setup::new("flush-rejected");
    append(&s.root, "a", &[line("a", 1, "2026-11-11T10:00:00.000Z")]);
    s.flush(&[]);
    let other = s.dir.join("other");
    git(
        &s.dir,
        &[
            "clone",
            "-q",
            "-b",
            "progress",
            s.origin.to_str().unwrap(),
            other.to_str().unwrap(),
        ],
    );
    let z = line("z", 1, "2026-11-11T10:30:00.000Z");
    fs::write(other.join("progress/2026-11-11/z.jsonl"), &z).unwrap();
    git(&other, &["add", "--all"]);
    git(&other, &["commit", "-q", "-m", "progress: 1 events, z"]);
    git(&other, &["push", "-q", "origin", "progress"]);
    append(&s.root, "a", &[line("a", 2, "2026-11-11T11:00:00.000Z")]);
    let out = stdout(&s.flush(&[]));
    assert!(out.ends_with("pushed 1 commits to origin/progress"), "{out}");
    assert_eq!(s.commits(), 3);
    assert_eq!(git(&s.origin, &["rev-list", "--merges", "--count", "progress"]), "0");
    assert_eq!(s.shown("progress/2026-11-11/z.jsonl"), z);
}

#[test]
fn if_due_skips_silently_while_the_lock_is_held_or_a_flush_is_recent() {
    let s = Setup::new("flush-if-due");
    append(&s.root, "a", &[line("a", 1, "2026-11-11T10:00:00.000Z")]);
    let held = File::create(&s.lock).unwrap();
    held.lock().unwrap();
    assert_eq!(stdout(&s.flush(&["--if-due"])), "");
    drop(held);
    due::write_stamp(&s.stamp(), due::now_ms()).unwrap();
    assert_eq!(stdout(&s.flush(&["--if-due"])), "");
    assert_eq!(s.commits(), 0);
    let old = due::now_ms() - FLUSH_INTERVAL.as_millis() as u64 - 1_000;
    due::write_stamp(&s.stamp(), old).unwrap();
    assert!(stdout(&s.flush(&["--if-due"])).contains("\"progress: 1 events, a\""));
    assert_eq!(s.commits(), 1);
    assert!(due::read_stamp(&s.stamp()).unwrap() > old);
}

#[test]
fn with_the_server_down_calls_start_at_most_one_flush_per_interval() {
    let s = Setup::new("flush-self");
    let first = s.note("one");
    s.wait_for_commits(1);
    let stamp = due::read_stamp(&s.stamp()).unwrap();
    thread::sleep(Duration::from_secs(1));
    let second = s.note("two");
    thread::sleep(Duration::from_secs(1));
    assert_eq!(s.commits(), 1, "a second flush started within the interval");
    assert_eq!(due::read_stamp(&s.stamp()), Some(stamp));
    // As if the last flush ran an interval and a second ago.
    let old = due::now_ms() - FLUSH_INTERVAL.as_millis() as u64 - 1_000;
    due::write_stamp(&s.stamp(), old).unwrap();
    let third = s.note("three");
    s.wait_for_commits(2);
    let journal_text = fs::read_to_string(journal(&s.root, "a")).unwrap();
    let files = git(&s.origin, &["ls-tree", "-r", "--name-only", "progress"]);
    let all: String = files.lines().map(|path| s.shown(path)).collect();
    assert_eq!(all, journal_text);
    for call in [first, second, third] {
        assert!(call < CALL_MAX, "{call:?}");
    }
}
