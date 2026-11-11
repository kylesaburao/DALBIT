//! `--self-test-lock` (run_suites.py `self_test_lock`): on a temporary pool of [`SELF_TEST_POOL`] slots, two holders
//! hold at once without waiting; a third taker prints the waiting line naming both, then takes a slot once the first
//! releases; a fourth waits, then takes the slot the SIGKILLed second holder held. Then on a temporary full-suite
//! lock, a second full run waits, naming the first, until the first ends. It waits on the children's output and exit,
//! not on timers; a hang trips the watchdog ([`SELF_TEST_TIMEOUT`]).
//!
//! The takers are this binary in a hidden mode ([`TAKER_MODE`], [`FULL_TAKER_MODE`]), where the Python's are Python
//! children: each takes the lock through `common::machine_lock`, prints [`SELF_TEST_READY`], then holds it until its
//! stdin closes.

use std::io::{self, BufRead, BufReader, Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, ChildStdout, Command, Stdio};
use std::sync::{Arc, Mutex, PoisonError};
use std::thread;

use common::machine_lock::{
    FULL_SUITE_TAKEN, FULL_SUITE_WAITING, LOCK_HELD_ENV, LOCK_HOLDER, LOCK_TAKEN, LOCK_WAITING, Pool, hold_full_suite,
};

use crate::consts::{
    FAIL_EXIT, INDENT, SELF_TEST_FULL_LOCK_FILE, SELF_TEST_LOCK_FILE, SELF_TEST_NAME, SELF_TEST_POOL, SELF_TEST_READY,
    SELF_TEST_TIMEOUT,
};
use crate::template::fill;

/// The hidden first argument that makes this binary a pool taker.
pub const TAKER_MODE: &str = "--self-test-taker";
/// The hidden first argument that makes this binary a full-suite lock taker.
pub const FULL_TAKER_MODE: &str = "--self-test-full-taker";
/// The temporary folder's name prefix.
const TEMP_PREFIX: &str = "run_suites-self-test-";
/// The program that kills a hung taker.
const KILL: &str = "kill";
/// `kill`'s SIGKILL option.
const KILL_KILL: &str = "-KILL";

/// A child taker and its stdout's lines.
struct Taker {
    child: Child,
    out: BufReader<ChildStdout>,
}

impl Taker {
    fn line(&mut self) -> String {
        let mut line = String::new();
        let _ = self.out.read_line(&mut line);
        line.trim().to_owned()
    }

    fn close_stdin(&mut self) {
        drop(self.child.stdin.take());
    }
}

/// Python's `repr` of a str, for the problem lines.
fn repr(text: &str) -> String {
    if text.contains('\'') && !text.contains('"') {
        format!("\"{text}\"")
    } else {
        format!("'{}'", text.replace('\'', "\\'"))
    }
}

/// Runs a hidden taker mode: takes the lock, prints the ready line, holds it until stdin closes. Its exit code.
pub fn taker_main(mode: &str, path: &Path) -> i32 {
    let held = if mode == TAKER_MODE {
        Pool::new(path, Some(SELF_TEST_POOL), 0).and_then(|pool| pool.take().map(|slot| (Some(pool), Some(slot), None)))
    } else {
        hold_full_suite(path).map(|file| (None, None, Some(file)))
    };
    let Ok(_held) = held else {
        return FAIL_EXIT;
    };
    let mut out = io::stdout().lock();
    if writeln!(out, "{SELF_TEST_READY}").and_then(|()| out.flush()).is_err() {
        return FAIL_EXIT;
    }
    drop(out);
    let mut rest = Vec::new();
    let _ = io::stdin().read_to_end(&mut rest);
    0
}

struct Scenario {
    exe: PathBuf,
    cwd: String,
    pids: Arc<Mutex<Vec<u32>>>,
    takers: Vec<Taker>,
    problems: Vec<String>,
}

impl Scenario {
    fn spawn(&mut self, mode: &str, path: &Path) -> io::Result<usize> {
        let mut child = Command::new(&self.exe)
            .args([mode.as_ref(), path.as_os_str()])
            .env_remove(LOCK_HELD_ENV)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .spawn()?;
        let out = child.stdout.take().ok_or_else(|| io::Error::other("no stdout"))?;
        self.pids
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .push(child.id());
        self.takers.push(Taker {
            child,
            out: BufReader::new(out),
        });
        Ok(self.takers.len() - 1)
    }

    fn holder(&self, index: usize) -> String {
        let pid = self.takers[index].child.id().to_string();
        fill(LOCK_HOLDER, &[("pid", &pid), ("cwd", &self.cwd), ("start", "")])
    }

    fn waiter(&mut self, name: &str, waiter: usize, path: &Path, holders: [usize; 2]) -> String {
        let waiting = self.takers[waiter].line();
        let full = fill(
            LOCK_WAITING,
            &[
                ("path", &path.to_string_lossy()),
                ("free", "0"),
                ("size", &SELF_TEST_POOL.to_string()),
                ("holders", ""),
            ],
        );
        let prefix = &full[..full.len() - 1];
        if !waiting.starts_with(prefix) {
            self.problems
                .push(format!("{name} printed {}, not {}...", repr(&waiting), repr(prefix)));
        }
        for holder in holders {
            if !waiting.contains(&self.holder(holder)) {
                let pid = self.takers[holder].child.id();
                self.problems.push(format!(
                    "{name}'s waiting line {} doesn't name holder pid {pid}",
                    repr(&waiting)
                ));
            }
        }
        waiting
    }

    fn taken(&mut self, name: &str, waiter: usize, first: &str) {
        let got = [self.takers[waiter].line(), self.takers[waiter].line()];
        if got != [first, SELF_TEST_READY] {
            self.problems.push(format!(
                "{name} printed [{}, {}] once a slot was freed",
                repr(&got[0]),
                repr(&got[1])
            ));
        }
    }

    fn exits(&mut self, which: &[usize], what: &str) {
        for &i in which {
            self.takers[i].close_stdin();
            match self.takers[i].child.wait() {
                Ok(status) if status.success() => {}
                Ok(status) => self
                    .problems
                    .push(format!("a {what} exited {}", crate::procs::return_code(status))),
                Err(error) => self.problems.push(format!("a {what} exited {error}")),
            }
        }
    }

    fn pool_scenario(&mut self, path: &Path) -> io::Result<Vec<String>> {
        for name in ["the first holder", "the second holder"] {
            let holder = self.spawn(TAKER_MODE, path)?;
            let line = self.takers[holder].line();
            if line != SELF_TEST_READY {
                self.problems.push(format!(
                    "{name}, with a slot free, printed {} before it held one",
                    repr(&line)
                ));
            }
        }
        let third = self.spawn(TAKER_MODE, path)?;
        let waiting3 = self.waiter("the third taker", third, path, [0, 1]);
        self.takers[0].close_stdin();
        self.taken("the third taker", third, LOCK_TAKEN);
        let fourth = self.spawn(TAKER_MODE, path)?;
        let waiting4 = self.waiter("the fourth taker", fourth, path, [1, third]);
        self.takers[1].child.kill()?;
        self.taken("the fourth taker", fourth, LOCK_TAKEN);
        self.exits(&[0, third, fourth], "taker");
        Ok(vec![waiting3, waiting4])
    }

    fn full_scenario(&mut self, path: &Path) -> io::Result<Vec<String>> {
        let first = self.spawn(FULL_TAKER_MODE, path)?;
        let line = self.takers[first].line();
        if line != SELF_TEST_READY {
            self.problems.push(format!(
                "the first full run printed {} before it held the lock",
                repr(&line)
            ));
        }
        let second = self.spawn(FULL_TAKER_MODE, path)?;
        let waiting = self.takers[second].line();
        let prefix = fill(FULL_SUITE_WAITING, &[("path", &path.to_string_lossy()), ("holder", "")]);
        if !waiting.starts_with(&prefix) || !waiting.contains(&self.holder(first)) {
            let pid = self.takers[first].child.id();
            self.problems.push(format!(
                "the second full run printed {}, not the full-suite waiting line naming pid {pid}",
                repr(&waiting)
            ));
        }
        self.takers[first].close_stdin();
        self.taken("the second full run", second, FULL_SUITE_TAKEN);
        self.exits(&[first, second], "full run");
        Ok(vec![waiting])
    }
}

fn kill_all(pids: &Mutex<Vec<u32>>) {
    for pid in pids.lock().unwrap_or_else(PoisonError::into_inner).iter() {
        let _ = Command::new(KILL)
            .args([KILL_KILL, &pid.to_string()])
            .stderr(Stdio::null())
            .status();
    }
}

/// Runs the self-test, prints its lines and returns the exit code.
pub fn self_test_lock() -> i32 {
    let (shown, problems) = match scenarios() {
        Ok(found) => found,
        Err(error) => (Vec::new(), vec![format!("a taker hung or failed: {error}")]),
    };
    let mut out = io::stdout().lock();
    let mut lines: Vec<String> = shown.iter().map(|l| format!("{INDENT}{l}")).collect();
    if problems.is_empty() {
        lines.push(format!("PASS {SELF_TEST_NAME}"));
    } else {
        lines.push(format!("FAIL {SELF_TEST_NAME}"));
        lines.extend(problems.iter().map(|p| format!("{INDENT}{p}")));
    }
    for line in lines {
        let _ = writeln!(out, "{line}");
    }
    let _ = out.flush();
    if problems.is_empty() { 0 } else { FAIL_EXIT }
}

fn scenarios() -> io::Result<(Vec<String>, Vec<String>)> {
    let tmp = std::env::temp_dir().join(format!("{TEMP_PREFIX}{}", std::process::id()));
    std::fs::create_dir_all(&tmp)?;
    let mut scenario = Scenario {
        exe: std::env::current_exe()?,
        cwd: std::env::current_dir()?.to_string_lossy().into_owned(),
        pids: Arc::new(Mutex::new(Vec::new())),
        takers: Vec::new(),
        problems: Vec::new(),
    };
    let (done_tx, done_rx) = std::sync::mpsc::channel::<()>();
    let pids = Arc::clone(&scenario.pids);
    let watchdog = thread::spawn(move || {
        if done_rx.recv_timeout(SELF_TEST_TIMEOUT).is_err() {
            kill_all(&pids);
        }
    });
    let result = scenario
        .pool_scenario(&tmp.join(SELF_TEST_LOCK_FILE))
        .and_then(|mut shown| {
            shown.extend(scenario.full_scenario(&tmp.join(SELF_TEST_FULL_LOCK_FILE))?);
            Ok(shown)
        });
    let _ = done_tx.send(());
    let _ = watchdog.join();
    for taker in &mut scenario.takers {
        if matches!(taker.child.try_wait(), Ok(None)) {
            let _ = taker.child.kill();
            let _ = taker.child.wait();
        }
    }
    let _ = std::fs::remove_dir_all(&tmp);
    let shown = result?;
    Ok((shown, scenario.problems))
}
