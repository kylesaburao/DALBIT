//! `mcheck flush` on a temp main checkout whose `origin` is a temp bare repository (never the real remote): one
//! commit for two flushes with nothing new, two writers on two days giving the expected files and bytes, an
//! interrupted flush recovering, a lost worktree and branch rebuilt from `origin/progress` without repeats, a
//! rejected push rebased and retried, `--if-due` skipping, and the detached self-flush when the server is down: calls
//! that return while their flush waits, at once when due, one waiter, and the waiter's flush at the interval's end on
//! a test clock. Runs use the real flush interval unless a test sets its own through `MCHECK_FLUSH_INTERVAL_MS`. Every
//! wait is on an event (an exit, a lock, a commit, a clock's sleep); the only deadline is [`HANG_GUARD`].
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs::{self, File, OpenOptions};
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Output, Stdio};
use std::sync::Mutex;
use std::sync::mpsc::{self, Receiver, Sender};
use std::thread;
use std::time::{Duration, Instant};

use mcheck::cli::Kind;
use mcheck::error::WRITTEN_EXIT;
use mcheck::event::render;
use mcheck::flush::due::{self, FLUSH_INTERVAL, FLUSH_INTERVAL_ENV};
use mcheck::flush::when::{self, Clock};
use mcheck::flush::{FLUSH_LOCK_ENV, FlushPaths, Flushed, PENDING_SUFFIX, STAMP_SUFFIX, copy, lock, tree};
use support::{command, git, journal, repo, test_dir};

/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it is reported as a hang.
const HANG_GUARD: Duration = Duration::from_secs(600);
/// How often a wait looks for its event.
const FLUSH_POLL: Duration = Duration::from_millis(50);
/// A flush interval longer than [`HANG_GUARD`], so a self-flush that waited a whole one would end the test's wait at
/// the guard, and a stamp written during the test stays recent.
const LONG_INTERVAL: Duration = Duration::from_secs(3600);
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
        self.flush_on(args, FLUSH_INTERVAL)
    }

    /// `mcheck flush` with `args` and the flush interval `interval`, exiting 0.
    fn flush_on(&self, args: &[&str], interval: Duration) -> Output {
        let args: Vec<&str> = ["flush"].iter().chain(args).copied().collect();
        let output = self.mcheck(&args, interval).output().unwrap();
        assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
        output
    }

    /// A `note` call from writer `a` with the flush interval `interval`, waited on until it exits, which must be 0.
    fn note(&self, text: &str, interval: Duration) {
        let call = self
            .mcheck(&["note", "t", text, "--writer", "a"], interval)
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .unwrap();
        let output = exited(call, "the note call exiting");
        assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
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

/// `child`'s output once it exits, waited on as `what` under [`HANG_GUARD`].
fn exited(mut child: Child, what: &str) -> Output {
    wait_until(what, || child.try_wait().unwrap().is_some());
    child.wait_with_output().unwrap()
}

/// A clock the test drives: `now_ms` is the time it holds, and `sleep` sends the duration asked for, waits for the
/// test's word, then moves the time on by that duration.
struct TestClock {
    now: Mutex<u64>,
    asked: Sender<Duration>,
    resume: Mutex<Receiver<()>>,
}

impl Clock for TestClock {
    fn now_ms(&self) -> u64 {
        *self.now.lock().unwrap()
    }

    fn sleep(&self, duration: Duration) {
        self.asked.send(duration).unwrap();
        self.resume.lock().unwrap().recv().unwrap();
        *self.now.lock().unwrap() += due::millis(duration);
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
    let if_due = || s.flush_on(&["--if-due"], LONG_INTERVAL);
    let held = File::create(&s.lock).unwrap();
    held.lock().unwrap();
    assert_eq!(stdout(&if_due()), "");
    drop(held);
    due::write_stamp(&s.stamp(), due::now_ms()).unwrap();
    assert_eq!(stdout(&if_due()), "");
    assert_eq!(s.commits(), 0);
    let old = due::now_ms() - due::millis(LONG_INTERVAL) - 1_000;
    due::write_stamp(&s.stamp(), old).unwrap();
    assert!(stdout(&if_due()).contains("\"progress: 1 events, a\""));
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

/// Catches a due call that starts no self-flush, or whose self-flush waits an interval first: the interval is longer
/// than the hang guard, so only a flush at once ends the wait for the commit.
#[test]
fn with_the_server_down_a_due_call_flushes_at_once() {
    let s = Setup::new("flush-self-due");
    // As if the last flush ran an interval and a second ago.
    let old = due::now_ms() - due::millis(LONG_INTERVAL) - 1_000;
    due::write_stamp(&s.stamp(), old).unwrap();
    s.note("one", LONG_INTERVAL);
    s.wait_for_commits(1);
    all_flushed(&s);
}

/// Catches a call that waits for the self-flush it starts, and calls whose events aren't flushed, together and once,
/// when the flush lock comes free. The test holds the flush lock, so every call must exit while no flush can run (one
/// that waited would end the wait at the hang guard), and the first flush after the test lets go copies both events.
#[test]
fn with_the_server_down_calls_return_while_their_flush_waits_and_are_flushed_together() {
    let s = Setup::new("flush-self-wait");
    append(&s.root, "a", &[line("a", 1, "2026-01-01T00:00:00.000Z")]);
    s.flush(&[]);
    let flush_lock = lock::open(&s.lock).unwrap();
    lock::take(&flush_lock).unwrap();
    s.note("two", NO_WAIT_INTERVAL);
    s.note("three", NO_WAIT_INTERVAL);
    assert_eq!(s.commits(), 1, "a flush ran while the test held the flush lock");
    drop(flush_lock);
    s.wait_for_commits(2);
    all_flushed(&s);
    assert_eq!(s.commits(), 2, "the two calls' events took more than one commit");
}

/// Catches a waiter that flushes before the interval's end, sleeps other than the rest of the interval, lets go of
/// the pending lock while it sleeps, misses the events written meanwhile, or is left holding the pending lock after
/// its flush. The waiter runs in-process on a [`TestClock`], so its sleep ends when the test says, never when a loaded
/// machine gets to it.
#[test]
fn a_waiter_flushes_at_the_interval_end_on_a_test_clock() {
    let s = Setup::new("flush-waiter-clock");
    append(&s.root, "a", &[line("a", 1, "2026-11-11T10:00:00.000Z")]);
    s.flush(&[]);
    let last = due::read_stamp(&s.stamp()).unwrap();
    let into = FLUSH_INTERVAL / 3;
    let started = last + due::millis(into);
    let paths = FlushPaths::new(&s.root, Some(s.lock.clone().into_os_string())).unwrap();
    let (asked_sender, asked) = mpsc::channel();
    let (resume, resume_receiver) = mpsc::channel();
    let clock = TestClock {
        now: Mutex::new(started),
        asked: asked_sender,
        resume: Mutex::new(resume_receiver),
    };
    let (done_sender, done) = mpsc::channel();
    thread::spawn(move || {
        done_sender
            .send(when::when_due(&paths, started, FLUSH_INTERVAL, &clock))
            .unwrap();
    });
    let slept = asked.recv_timeout(HANG_GUARD).expect("hang: the waiter never slept");
    assert_eq!(slept, FLUSH_INTERVAL - into);
    assert_eq!(s.commits(), 1, "a flush ran before the interval's end");
    assert!(
        lock::held(&s.pending()),
        "the waiter let go of the pending lock while it slept"
    );
    append(&s.root, "a", &[line("a", 2, "2026-11-11T11:00:00.000Z")]);
    s.flush(&[]);
    due::write_stamp(&s.stamp(), started + 1).unwrap();
    append(&s.root, "a", &[line("a", 3, "2026-11-11T11:00:01.000Z")]);
    resume.send(()).unwrap();
    let flushed = done
        .recv_timeout(HANG_GUARD)
        .expect("hang: the waiter never returned")
        .unwrap();
    assert!(matches!(flushed, Flushed::Ran { copied: 1, .. }), "{flushed:?}");
    assert_eq!(
        due::read_stamp(&s.stamp()),
        Some(last + due::millis(FLUSH_INTERVAL)),
        "the flush ran at other than the interval's end"
    );
    assert!(!lock::held(&s.pending()), "a waiter is left");
    assert_eq!(s.commits(), 3);
    all_flushed(&s);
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
    let mut ended = None;
    wait_until("--when-due exiting while the test holds the flush lock", || {
        ended = runs.iter_mut().position(|run| run.try_wait().unwrap().is_some());
        ended.is_some()
    });
    let second = runs.remove(ended.unwrap()).wait_with_output().unwrap();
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
    let first = exited(waiter, "the waiter's flush ending");
    assert!(stdout(&first).contains("\"progress: 1 events, a\""), "{first:?}");
    assert_eq!(s.commits(), 2);
}
