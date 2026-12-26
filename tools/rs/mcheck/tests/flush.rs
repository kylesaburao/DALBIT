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
use mcheck::flush::{FLUSH_LOCK_ENV, FlushPaths, Flushed, lock, tree};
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

    fn paths(&self) -> FlushPaths {
        FlushPaths::new(&self.root, Some(self.lock.clone().into_os_string())).unwrap()
    }

    fn stamp(&self) -> PathBuf {
        self.paths().stamp
    }

    fn pending(&self) -> PathBuf {
        self.paths().pending
    }

    fn refuse(&self) {
        let output = self.mcheck(&["flush"], FLUSH_INTERVAL).output().unwrap();
        assert!(!output.status.success(), "{output:?}");
        assert!(self.stamp().exists());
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

    let copied = s.tree.join("progress/2026-11-11/a.jsonl");
    fs::create_dir_all(copied.parent().unwrap()).unwrap();
    fs::write(&copied, a.concat()).unwrap();
    git(&s.tree, &["add", "--all"]);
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

/// Each journal's complete rows appear byte-for-byte in the matching progress file, in order.
fn all_flushed(s: &Setup) {
    let mut expected = std::collections::BTreeMap::<String, String>::new();
    for file in fs::read_dir(mcheck::journal::dir(&s.root)).unwrap() {
        let path = file.unwrap().path();
        let name = path.file_name().unwrap().to_str().unwrap();
        for row in fs::read_to_string(&path).unwrap().split_inclusive('\n') {
            let day = &mcheck::json::plain_string_field(row, "t").unwrap()[..10];
            expected
                .entry(format!("progress/{day}/{name}"))
                .or_default()
                .push_str(row);
        }
    }
    let files = git(&s.origin, &["ls-tree", "-r", "--name-only", "progress"]);
    assert_eq!(files.lines().count(), expected.len());
    for path in files.lines() {
        assert_eq!(s.shown(path), expected[path]);
    }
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

const FIRST: &str = "2026-11-11T10:00:00.000Z";
const FILE_A: &str = "progress/2026-11-11/a.jsonl";

fn state(s: &Setup) -> (String, String, String, Option<Vec<u8>>, Option<Vec<u8>>) {
    (
        git(&s.root, &["for-each-ref"]),
        git(&s.origin, &["for-each-ref"]),
        git(&s.tree, &["ls-files", "--stage"]),
        fs::read(s.tree.join(FILE_A)).ok(),
        fs::read(s.tree.join("unrelated")).ok(),
    )
}

#[test]
fn dirty_and_unverified_histories_survive_idle_and_nonempty_flushes() {
    for pending in [false, true] {
        for case in [
            "staged",
            "untracked",
            "deleted",
            "ahead",
            "forged",
            "modified",
            "link",
            "partial",
            "journal",
        ] {
            let s = Setup::new(&format!("flush-{case}-{pending}"));
            let first = line("a", 1, FIRST);
            append(&s.root, "a", std::slice::from_ref(&first));
            s.flush(&[]);
            let file = s.tree.join(FILE_A);
            let extra = s.tree.join("unrelated");
            match case {
                "deleted" => fs::remove_file(file).unwrap(),
                "modified" => fs::write(file, "changed").unwrap(),
                "partial" => fs::write(file, format!("{first}unrelated partial bytes")).unwrap(),
                "link" => {
                    fs::remove_file(&file).unwrap();
                    std::os::unix::fs::symlink(journal(&s.root, "a"), file).unwrap();
                }
                "journal" => append(&s.root, "a", &[line("other", 2, FIRST)]),
                "forged" => fs::write(file, format!("{first}{}", line("a", 2, "2026-11-11T11:00:00.000Z"))).unwrap(),
                _ => fs::write(extra, "unrelated").unwrap(),
            }
            if matches!(case, "staged" | "ahead" | "forged") {
                git(&s.tree, &["add", "-A"]);
            }
            if matches!(case, "ahead" | "forged") {
                git(&s.tree, &["commit", "-q", "-m", "progress: 1 events, a"]);
            }
            if pending {
                append(&s.root, "a", &[line("a", 2, FIRST)]);
            }
            let before = state(&s);
            s.refuse();
            assert_eq!(state(&s), before, "{case}");
        }
    }
}

#[test]
fn refuses_foreign_destinations_before_tail_repair() {
    for case in ["foreign", "symlink", "wrong-branch", "pushurl", "relative"] {
        let s = Setup::new(&format!("flush-foreign-{case}"));
        let other = Setup::new(&format!("flush-other-{case}"));
        tree::ensure(&other.root, &other.tree).unwrap();
        match case {
            "foreign" => {
                git(
                    &other.root,
                    &[
                        "worktree",
                        "move",
                        other.tree.to_str().unwrap(),
                        s.tree.to_str().unwrap(),
                    ],
                );
            }
            "symlink" => std::os::unix::fs::symlink(&other.tree, &s.tree).unwrap(),
            _ => {
                tree::ensure(&s.root, &s.tree).unwrap();
                match case {
                    "wrong-branch" => {
                        git(&s.tree, &["symbolic-ref", "HEAD", "refs/heads/wrong"]);
                    }
                    "pushurl" => {
                        git(&s.root, &["config", "extensions.worktreeConfig", "true"]);
                        git(
                            &s.tree,
                            &[
                                "config",
                                "--worktree",
                                "remote.origin.pushurl",
                                other.origin.to_str().unwrap(),
                            ],
                        );
                    }
                    _ => {
                        std::os::unix::fs::symlink(&s.origin, s.root.join("relative.git")).unwrap();
                        std::os::unix::fs::symlink(&other.origin, s.tree.join("relative.git")).unwrap();
                        git(&s.root, &["remote", "set-url", "origin", "relative.git"]);
                    }
                }
            }
        }
        let first = line("a", 1, FIRST);
        let file = s.tree.join(FILE_A);
        fs::create_dir_all(file.parent().unwrap()).unwrap();
        fs::write(&file, &first.as_bytes()[..10]).unwrap();
        append(&s.root, "a", &[first]);
        let before = state(&s);
        let marker = other.dir.join("contacted");
        use std::os::unix::fs::PermissionsExt;
        let hook = other.origin.join("hooks/pre-receive");
        fs::write(&hook, format!("#!/bin/sh\ntouch '{}'\nexit 1\n", marker.display())).unwrap();
        fs::set_permissions(&hook, fs::Permissions::from_mode(0o755)).unwrap();
        let foreign = git(&other.root, &["for-each-ref"]);
        s.refuse();
        assert_eq!(state(&s), before, "{case}");
        assert_eq!(git(&other.root, &["for-each-ref"]), foreign);
        assert_eq!(other.commits(), 0);
        assert!(!marker.exists());
    }
}

#[test]
fn a_verified_commit_survives_push_failure_and_is_sent_once() {
    use std::os::unix::fs::PermissionsExt;
    let s = Setup::new("flush-recover-push");
    let hook = s.origin.join("hooks/pre-receive");
    fs::write(&hook, "#!/bin/sh\nexit 1\n").unwrap();
    fs::set_permissions(&hook, fs::Permissions::from_mode(0o755)).unwrap();
    let first = line("a", 1, FIRST);
    append(&s.root, "a", std::slice::from_ref(&first));
    s.refuse();
    let local = git(&s.tree, &["rev-parse", "HEAD"]);
    assert_eq!(s.commits(), 0);
    fs::remove_file(hook).unwrap();
    assert_eq!(
        stdout(&s.flush(&[])),
        "mcheck flush: nothing new; pushed 1 commits to origin/progress"
    );
    assert_eq!(git(&s.origin, &["rev-parse", "progress"]), local);
    assert_eq!(s.shown(FILE_A), first);
    s.flush(&[]);
    assert_eq!(s.commits(), 1);
}

#[test]
fn two_clones_sharing_a_machine_lock_have_independent_waiters() {
    let a = Setup::new("flush-waiter-a");
    let mut b = Setup::new("flush-waiter-b");
    b.lock = a.lock.clone();
    let now = due::now_ms();
    let mut waiters = Vec::new();
    for s in [&a, &b] {
        append(&s.root, "a", &[line("a", 1, FIRST)]);
        let paths = s.paths();
        due::write_stamp(&paths.stamp, now).unwrap();
        let (asked_sender, asked) = mpsc::channel();
        let (resume, resume_receiver) = mpsc::channel();
        let clock = TestClock {
            now: Mutex::new(now),
            asked: asked_sender,
            resume: Mutex::new(resume_receiver),
        };
        let waiter = thread::spawn(move || when::when_due(&paths, now, FLUSH_INTERVAL, &clock));
        assert_eq!(asked.recv_timeout(HANG_GUARD).unwrap(), FLUSH_INTERVAL);
        waiters.push((resume, waiter));
    }
    for (resume, waiter) in waiters {
        resume.send(()).unwrap();
        assert!(matches!(
            waiter.join().unwrap().unwrap(),
            Flushed::Ran { pushed: 1, .. }
        ));
    }
    for s in [&a, &b] {
        all_flushed(s);
        let linked = mcheck::root::locate(&s.tree, None).unwrap();
        assert_eq!(
            FlushPaths::new(&linked, Some(a.lock.clone().into_os_string())).unwrap(),
            s.paths()
        );
    }
}

#[test]
fn rejects_malformed_and_ambiguous_complete_events() {
    let first = line("a", 1, FIRST);
    for (case, row) in [
        ("duplicate", first.replacen('{', "{\"writer\":\"a\",", 1)),
        ("syntax", first.replace(",\"kind\"", ",,\"kind\"")),
        ("day", first.replace("2026-11-11", "2026-02-30")),
        ("id", first.replace("a:1", "a:2")),
    ] {
        let s = Setup::new(&format!("flush-malformed-{case}"));
        append(&s.root, "a", &[row]);
        s.refuse();
        assert_eq!(s.commits(), 0);
        assert!(!s.tree.join(FILE_A).exists());
    }
}

#[test]
fn an_unrelated_late_stage_stays_out_of_the_commit() {
    use std::os::unix::fs::PermissionsExt;
    let s = Setup::new("flush-late-stage");
    let bin = s.dir.join("bin");
    fs::create_dir(&bin).unwrap();
    let wrapper = bin.join("git");
    fs::write(
        &wrapper,
        r#"#!/bin/sh
export PATH="$ORIGINAL_PATH"
if [ "$1" = "-C" ] && [ "$2" = "$PROGRESS_TREE" ]; then
  case " $* " in
    *" commit "*)
      echo unrelated > "$2/unrelated"
      git -C "$2" add -- unrelated || exit 1 ;;
  esac
fi
exec git "$@"
"#,
    )
    .unwrap();
    fs::set_permissions(wrapper, fs::Permissions::from_mode(0o755)).unwrap();
    append(&s.root, "a", &[line("a", 1, FIRST)]);
    let path = std::env::var("PATH").unwrap();
    let out = s
        .mcheck(&["flush"], FLUSH_INTERVAL)
        .env("PROGRESS_TREE", &s.paths().tree)
        .env("ORIGINAL_PATH", &path)
        .env("PATH", format!("{}:{path}", bin.display()))
        .output()
        .unwrap();
    assert!(!out.status.success(), "{out:?}");
    assert_eq!(git(&s.tree, &["ls-tree", "-r", "--name-only", "HEAD"]), FILE_A);
    assert_eq!(git(&s.tree, &["diff", "--cached", "--name-only"]), "unrelated");
    assert_eq!(s.commits(), 0);
}

#[test]
fn progress_push_does_not_follow_unrelated_tags() {
    let s = Setup::new("flush-tags");
    append(&s.root, "a", &[line("a", 1, FIRST)]);
    s.flush(&[]);
    git(&s.tree, &["tag", "-a", "unrelated", "-m", "fixture"]);
    git(&s.tree, &["config", "push.followTags", "true"]);
    append(&s.root, "a", &[line("a", 2, FIRST)]);
    s.flush(&[]);
    assert_eq!(git(&s.origin, &["tag", "--list"]), "");
    assert_eq!(s.commits(), 2);
}

fn local_note(s: &Setup) -> mcheck::call::Written {
    use mcheck::{call, cli};
    let caller = cli::Caller {
        cwd: s.root.clone(),
        host_pid: std::process::id(),
    };
    let args = ["note", "task", "event", "--writer", "a"].map(str::to_owned);
    let cli::Command::Event(request) = cli::parse(&args, &caller).unwrap() else {
        unreachable!()
    };
    call::write(request, &caller, &call::Env::default()).unwrap()
}

#[test]
fn independent_checkouts_publish_new_and_legacy_rows_once() {
    let a = Setup::new("generations-a");
    let mut b = Setup::new("generations-b");
    git(&b.root, &["remote", "set-url", "origin", a.origin.to_str().unwrap()]);
    b.origin = a.origin.clone();
    let legacy = line("a", 1, FIRST);
    append(&a.root, "a", std::slice::from_ref(&legacy));
    let one = local_note(&a);
    a.flush(&[]);
    let two = local_note(&b);
    b.flush(&[]);
    b.flush(&[]);
    assert_ne!(one.journal.file_name(), two.journal.file_name());
    assert_eq!(a.shown(FILE_A), legacy);
    assert_eq!(a.commits(), 2);
    for row in [one, two] {
        let day = &mcheck::json::plain_string_field(&row.line, "t").unwrap()[..10];
        let path = format!("progress/{day}/{}", row.journal.file_name().unwrap().to_str().unwrap());
        assert_eq!(a.shown(&path), row.line);
    }
}

#[test]
fn truncated_published_history_is_preserved_and_blocks_flush_after_rotation() {
    let s = Setup::new("truncated-generation");
    let first = local_note(&s);
    let second = local_note(&s);
    s.flush(&[]);
    fs::write(&first.journal, &first.line).unwrap();
    let third = local_note(&s);
    assert_ne!(first.journal, third.journal);
    let before = state(&s);
    s.refuse();
    assert_eq!(state(&s), before);
    assert_eq!(fs::read_to_string(first.journal).unwrap(), first.line);
    assert_eq!(fs::read_to_string(third.journal).unwrap(), third.line);
    let files = git(&s.origin, &["ls-tree", "-r", "--name-only", "progress"]);
    let all: String = files.lines().map(|path| s.shown(path)).collect();
    assert_eq!(all, first.line + &second.line);
}
