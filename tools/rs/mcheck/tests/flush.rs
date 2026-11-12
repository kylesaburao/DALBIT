//! `mcheck flush` on a temp main checkout whose `origin` is a temp bare repository (never the real remote): one
//! commit for two flushes with nothing new, two writers on two days giving the expected files and bytes, an
//! interrupted flush recovering, a lost worktree and branch rebuilt from `origin/progress` without repeats, a
//! rejected push rebased and retried, `--if-due` skipping, and the detached self-flush when the server is down: at
//! once when due, else at the interval's end by one waiter. Runs use the real flush interval unless a test shortens
//! it through `MCHECK_FLUSH_INTERVAL_MS`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs::{self, File, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Output, Stdio};
use std::thread;
use std::time::{Duration, Instant};

use mcheck::cli::Kind;
use mcheck::error::WRITTEN_EXIT;
use mcheck::event::render;
use mcheck::flush::due::{self, FLUSH_INTERVAL, FLUSH_INTERVAL_ENV};
use mcheck::flush::{FLUSH_LOCK_ENV, PENDING_SUFFIX, STAMP_SUFFIX, copy, lock, tree};
use support::{command, git, journal, repo, test_dir};

/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it is reported as a hang.
const HANG_GUARD: Duration = Duration::from_secs(600);
/// How often a wait looks for its event.
const FLUSH_POLL: Duration = Duration::from_millis(50);
/// A call's wall time with the server down stays under this, whatever the flush it starts takes.
const CALL_MAX: Duration = Duration::from_millis(800);
/// The shortened flush interval of the waiting tests.
const SHORT_INTERVAL: Duration = Duration::from_millis(1500);
/// The shortest flush interval (a zero one means the default), so a waiter goes straight on to the flush lock.
const NO_WAIT_INTERVAL: Duration = Duration::from_millis(1);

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

    fn pending(&self) -> PathBuf {
        PathBuf::from(format!("{}{PENDING_SUFFIX}", self.lock.display()))
    }

    /// mcheck with this setup's root and lock and the flush interval `interval`.
    fn mcheck(&self, args: &[&str], interval: Duration) -> Command {
        let mut command = command(&self.root, Some(&self.root), None, args);
        command
            .env(FLUSH_LOCK_ENV, &self.lock)
            .env(FLUSH_INTERVAL_ENV, due::millis(interval).to_string());
        command
    }

    fn flush(&self, args: &[&str]) -> Output {
        let args: Vec<&str> = ["flush"].iter().chain(args).copied().collect();
        let output = self.mcheck(&args, FLUSH_INTERVAL).output().unwrap();
        assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
        output
    }

    fn note(&self, text: &str, interval: Duration) -> Duration {
        let began = Instant::now();
        let output = self
            .mcheck(&["note", "t", text, "--writer", "a"], interval)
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
        wait_until(&format!("a flush reaching {count} commits"), || self.commits() >= count);
    }
}

/// Waits for `ready`, looking every [`FLUSH_POLL`]; reaching [`HANG_GUARD`] fails the test as a hang in waiting for
/// `what`.
fn wait_until(what: &str, mut ready: impl FnMut() -> bool) {
    let began = Instant::now();
    while !ready() {
        assert!(began.elapsed() < HANG_GUARD, "hang: no {what} within {HANG_GUARD:?}");
        thread::sleep(FLUSH_POLL);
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
    let old = due::now_ms() - due::millis(FLUSH_INTERVAL) - 1_000;
    due::write_stamp(&s.stamp(), old).unwrap();
    assert!(stdout(&s.flush(&["--if-due"])).contains("\"progress: 1 events, a\""));
    assert_eq!(s.commits(), 1);
    assert!(due::read_stamp(&s.stamp()).unwrap() > old);
}

/// Every journal line of `a` is on the branch, in order.
fn all_flushed(s: &Setup) {
    let journal_text = fs::read_to_string(journal(&s.root, "a")).unwrap();
    let files = git(&s.origin, &["ls-tree", "-r", "--name-only", "progress"]);
    let all: String = files.lines().map(|path| s.shown(path)).collect();
    assert_eq!(all, journal_text);
}

#[test]
fn with_the_server_down_a_due_call_flushes_at_once() {
    let s = Setup::new("flush-self-due");
    // As if the last flush ran an interval and a second ago (the real interval).
    let old = due::now_ms() - due::millis(FLUSH_INTERVAL) - 1_000;
    due::write_stamp(&s.stamp(), old).unwrap();
    let began = Instant::now();
    let call = s.note("one", FLUSH_INTERVAL);
    s.wait_for_commits(1);
    assert!(began.elapsed() < FLUSH_INTERVAL, "the flush waited");
    assert!(call < CALL_MAX, "{call:?}");
    all_flushed(&s);
}

#[test]
fn with_the_server_down_calls_inside_the_interval_are_flushed_at_its_end_by_one_waiter() {
    let s = Setup::new("flush-self-wait");
    let first = s.note("one", SHORT_INTERVAL);
    s.wait_for_commits(1);
    let stamp = due::read_stamp(&s.stamp()).unwrap();
    let second = s.note("two", SHORT_INTERVAL);
    let third = s.note("three", SHORT_INTERVAL);
    if due::now_ms() + due::millis(FLUSH_POLL) * 2 < stamp + due::millis(SHORT_INTERVAL) {
        assert_eq!(s.commits(), 1, "a flush ran before the interval's end");
    }
    s.wait_for_commits(2);
    assert!(due::read_stamp(&s.stamp()).unwrap() >= stamp + due::millis(SHORT_INTERVAL));
    thread::sleep(SHORT_INTERVAL * 2);
    assert_eq!(s.commits(), 2, "more than one waiter flushed");
    assert!(!lock::held(&s.pending()), "a waiter is left");
    all_flushed(&s);
    for call in [first, second, third] {
        assert!(call < CALL_MAX, "{call:?}");
    }
}

/// Catches: a second `--when-due` that waits on a lock instead of exiting at once (silently, exit 0) while a waiter
/// holds the pending lock; a waiter that lets go of the pending lock before it holds the flush lock; and a waiter that
/// doesn't flush, once, the event written while it waited. Synchronised on the locks and exit statuses, never on time
/// or on a probe of the pending lock (a probe takes it for a moment, which would turn a waiter away): the test holds
/// the flush lock, so neither of two `--when-due` runs can flush at once, whichever takes the pending lock first is the
/// waiter, and the other must exit while both locks are still held (one that waited on either would never exit before
/// the test lets go, and the wait would end at the hang guard).
#[test]
fn a_second_when_due_exits_at_once_while_one_waits() {
    let s = Setup::new("flush-one-waiter");
    append(&s.root, "a", &[line("a", 1, "2026-11-11T10:00:00.000Z")]);
    s.flush(&[]);
    let flush_lock = lock::open(&s.lock).unwrap();
    lock::take(&flush_lock).unwrap();
    let mut runs: Vec<Child> = (0..2)
        .map(|_| {
            s.mcheck(&["flush", "--when-due"], NO_WAIT_INTERVAL)
                .stdout(Stdio::piped())
                .spawn()
                .unwrap()
        })
        .collect();
    let mut exited = None;
    wait_until("--when-due exiting while the test holds the flush lock", || {
        exited = runs.iter_mut().position(|run| run.try_wait().unwrap().is_some());
        exited.is_some()
    });
    let second = runs.remove(exited.unwrap()).wait_with_output().unwrap();
    let mut waiter = runs.remove(0);
    assert_eq!(second.status.code(), Some(WRITTEN_EXIT), "{second:?}");
    assert_eq!(stdout(&second), "");
    assert!(
        waiter.try_wait().unwrap().is_none(),
        "the waiter ended while the flush lock was held"
    );
    assert!(
        lock::held(&s.pending()),
        "the waiter let go of the pending lock before it held the flush lock"
    );
    append(&s.root, "a", &[line("a", 2, "2026-11-11T11:00:00.000Z")]);
    drop(flush_lock);
    wait_until("the waiter's flush ending", || waiter.try_wait().unwrap().is_some());
    let first = waiter.wait_with_output().unwrap();
    assert!(stdout(&first).contains("\"progress: 1 events, a\""), "{first:?}");
    assert_eq!(s.commits(), 2);
}
