//! The suite processes a run has started (run_suites.py `SuiteProcesses`, `suite_output` and `end_groups`). Each
//! suite runs under `sh -c` as the leader of a process group of its own, which its luau or python and their children
//! share, so a stop or a timeout ends its whole group: SIGTERM, then SIGKILL to what is left after the grace. Signals
//! go through the `kill` program, as this crate has no unsafe code and no libc.
//!
//! The Python starts each suite in a session of its own (`start_new_session`); safe Rust offers a process group
//! (`process_group(0)`), which a stop ends the same way. The difference is the controlling terminal, which suites run
//! in the background never have.

use std::collections::BTreeSet;
use std::io::{self, Read};
use std::os::unix::process::{CommandExt, ExitStatusExt};
use std::process::{Child, Command, ExitStatus, Stdio};
use std::sync::mpsc::{self, Receiver};
use std::sync::{Mutex, MutexGuard};
use std::thread;
use std::time::{Duration, Instant};

use whichsuites::py::text::{decode, rstrip, splitlines};

use crate::consts::{
    SHELL, SHELL_COMMAND, STATUS_EXIT, STATUS_NOT_STARTED, STATUS_TIMED_OUT, STOP_GRACE, STOP_POLL, SUITE_TIMEOUT_S,
};
use crate::template::fill;

/// The program that sends signals.
const KILL: &str = "kill";
/// `kill`'s signal options and its probe.
const KILL_TERM: &str = "-TERM";
const KILL_KILL: &str = "-KILL";
const KILL_PROBE: &str = "-0";
/// Ends `kill`'s options.
const KILL_END_OF_OPTIONS: &str = "--";
/// Makes a number a process group for `kill`.
const KILL_GROUP_PREFIX: &str = "-";
/// A new process group led by the child.
const OWN_GROUP: i32 = 0;

/// How a suite's process ended.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SuiteRun {
    /// Its exit code (negative for a signal, as Python's `returncode`), or `None` when it timed out or never started.
    pub code: Option<i32>,
    /// Its stdout then stderr, as Python's `(out + err).rstrip().splitlines()` gives them (no `rstrip` after a
    /// timeout).
    pub lines: Vec<String>,
    /// `exit <code>`, `timed out after <s> s` or `not started: the run is stopping`.
    pub status: String,
    /// Whether it ran to an exit of its own (not timed out, not stopped before it started).
    pub finished: bool,
}

/// The groups running now, and whether the run has stopped.
#[derive(Debug, Default)]
struct Inner {
    stopped: bool,
    running: BTreeSet<u32>,
}

/// The suite processes of one run. Worker threads start and finish them here; the stop ends them.
#[derive(Debug, Default)]
pub struct Processes {
    inner: Mutex<Inner>,
}

impl Processes {
    /// No suite started.
    pub fn new() -> Self {
        Self::default()
    }

    fn inner(&self) -> MutexGuard<'_, Inner> {
        self.inner.lock().unwrap_or_else(std::sync::PoisonError::into_inner)
    }

    /// Whether the run has stopped.
    pub fn stopped(&self) -> bool {
        self.inner().stopped
    }

    /// Starts `cmd` under sh in a group of its own with `env` added, its output piped; `None` once the run has
    /// stopped. A suite starts before a stop's snapshot or not at all.
    fn start(&self, cmd: &str, env: &[(String, String)], dir: Option<&std::path::Path>) -> io::Result<Option<Child>> {
        let mut inner = self.inner();
        if inner.stopped {
            return Ok(None);
        }
        let mut command = Command::new(SHELL);
        if let Some(dir) = dir {
            command.current_dir(dir);
        }
        let child = command
            .args([SHELL_COMMAND, cmd])
            .envs(env.iter().map(|(k, v)| (k.as_str(), v.as_str())))
            .stdin(Stdio::inherit())
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .process_group(OWN_GROUP)
            .spawn()?;
        inner.running.insert(child.id());
        Ok(Some(child))
    }

    fn finish(&self, pid: u32) {
        self.inner().running.remove(&pid);
    }

    /// Starts no more suites and ends every running suite's group ([`end_groups`]); the number of suites ended.
    pub fn stop(&self, grace: Duration) -> usize {
        let running: Vec<u32> = {
            let mut inner = self.inner();
            inner.stopped = true;
            inner.running.iter().copied().collect()
        };
        end_groups(&running, grace);
        running.len()
    }

    /// Runs one suite's command with `env` added (`suite_output`). A suite past [`SUITE_TIMEOUT_S`] has its group
    /// ended; a stopped run starts none.
    ///
    /// # Errors
    /// When the shell can't be started or waited on.
    pub fn run(&self, cmd: &str, env: &[(String, String)]) -> io::Result<SuiteRun> {
        self.run_with_timeout(cmd, env, Duration::from_secs(SUITE_TIMEOUT_S))
    }

    /// [`Processes::run`] with another timeout (tests).
    ///
    /// # Errors
    /// When the shell can't be started or waited on.
    pub fn run_with_timeout(&self, cmd: &str, env: &[(String, String)], timeout: Duration) -> io::Result<SuiteRun> {
        self.run_in(cmd, env, None, timeout)
    }

    pub(crate) fn run_in(
        &self,
        cmd: &str,
        env: &[(String, String)],
        dir: Option<&std::path::Path>,
        timeout: Duration,
    ) -> io::Result<SuiteRun> {
        let Some(mut child) = self.start(cmd, env, dir)? else {
            return Ok(SuiteRun {
                code: None,
                lines: Vec::new(),
                status: STATUS_NOT_STARTED.to_owned(),
                finished: false,
            });
        };
        let pid = child.id();
        let result = collect(&mut child, timeout);
        self.finish(pid);
        result
    }
}

/// Reads a pipe to its end on a thread of its own, sending its bytes when done.
fn drain(pipe: Option<impl Read + Send + 'static>) -> Receiver<Vec<u8>> {
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let mut bytes = Vec::new();
        if let Some(mut pipe) = pipe {
            let _ = pipe.read_to_end(&mut bytes);
        }
        let _ = tx.send(bytes);
    });
    rx
}

/// Waits for both pipes' bytes until `deadline`; `None` when it passed first.
fn both(out: &Receiver<Vec<u8>>, err: &Receiver<Vec<u8>>, deadline: Instant) -> Option<(Vec<u8>, Vec<u8>)> {
    let wait = |rx: &Receiver<Vec<u8>>| rx.recv_timeout(deadline.saturating_duration_since(Instant::now())).ok();
    let out = wait(out)?;
    let err = wait(err)?;
    Some((out, err))
}

/// Python's `returncode`: the exit code, or minus the signal that ended it.
pub fn return_code(status: ExitStatus) -> i32 {
    status
        .code()
        .or_else(|| status.signal().map(|s| -s))
        .unwrap_or_default()
}

/// Python's text of `out + err`.
fn text(out: &[u8], err: &[u8]) -> String {
    let mut bytes = out.to_vec();
    bytes.extend_from_slice(err);
    decode(&bytes)
}

fn collect(child: &mut Child, timeout: Duration) -> io::Result<SuiteRun> {
    let out = drain(child.stdout.take());
    let err = drain(child.stderr.take());
    if let Some((o, e)) = both(&out, &err, Instant::now() + timeout) {
        let code = return_code(child.wait()?);
        let lines = splitlines(rstrip(&text(&o, &e)))
            .into_iter()
            .map(str::to_owned)
            .collect();
        return Ok(SuiteRun {
            code: Some(code),
            lines,
            status: fill(STATUS_EXIT, &[("code", &code.to_string())]),
            finished: true,
        });
    }
    end_groups(&[child.id()], STOP_GRACE);
    let (o, e) = both(&out, &err, Instant::now() + STOP_GRACE).unwrap_or_default();
    let _ = child.try_wait();
    let lines = splitlines(&text(&o, &e)).into_iter().map(str::to_owned).collect();
    Ok(SuiteRun {
        code: None,
        lines,
        status: fill(STATUS_TIMED_OUT, &[("seconds", &timeout.as_secs().to_string())]),
        finished: false,
    })
}

/// Runs `kill <signal> -- -<group>`; whether it found the group (`signal_group`).
fn signal_group(signal: &str, group: u32) -> bool {
    Command::new(KILL)
        .args([signal, KILL_END_OF_OPTIONS, &format!("{KILL_GROUP_PREFIX}{group}")])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .is_ok_and(|s| s.success())
}

/// SIGTERM to each group, then SIGKILL to the groups still alive after `grace` (`end_groups`). A group has ended once
/// no process of it is left.
pub fn end_groups(groups: &[u32], grace: Duration) {
    let mut alive: Vec<u32> = groups.iter().copied().filter(|g| signal_group(KILL_TERM, *g)).collect();
    let deadline = Instant::now() + grace;
    while !alive.is_empty() && Instant::now() < deadline {
        thread::sleep(STOP_POLL);
        alive.retain(|g| signal_group(KILL_PROBE, *g));
    }
    for group in alive {
        signal_group(KILL_KILL, group);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn output_is_stdout_then_stderr_rstripped() {
        let p = Processes::new();
        let run = p.run("printf 'a\\n'; printf 'b\\n  \\n' >&2; exit 3", &[]).unwrap();
        assert_eq!(run.code, Some(3));
        assert_eq!(run.lines, ["a", "b"]);
        assert_eq!(run.status, "exit 3");
        let run = p.run("kill -TERM $$", &[]).unwrap();
        assert_eq!(run.status, "exit -15");
    }

    /// A hang guard, not a verdict: far beyond any load, so a wait that reaches it has hung.
    const HANG_GUARD: Duration = Duration::from_secs(600);

    /// Catches a timeout that waits for its group instead of ending it, and one that loses the output written before
    /// it. The sleeps outlast any test, so a run that waited for them would end with an exit code, not the timeout's
    /// status; the timer starts only once the shell's marker file shows `x` is in the pipe, so no verdict depends on
    /// how fast the machine is.
    #[test]
    fn timeout_ends_the_group() {
        let dir = crate::fresh_temp("procs-timeout");
        let marker = dir.join("x-written");
        let p = Processes::new();
        let cmd = format!("echo x; touch '{}'; sleep 900 & sleep 900", marker.display());
        let mut child = p.start(&cmd, &[], None).unwrap().unwrap();
        let began = Instant::now();
        while !marker.exists() {
            assert!(
                began.elapsed() < HANG_GUARD,
                "hang: no {} within {HANG_GUARD:?}",
                marker.display()
            );
            thread::sleep(STOP_POLL);
        }
        let pid = child.id();
        let run = collect(&mut child, Duration::from_millis(300)).unwrap();
        p.finish(pid);
        std::fs::remove_dir_all(&dir).unwrap();
        assert_eq!(run.code, None);
        assert!(run.status.starts_with("timed out after"), "{}", run.status);
        assert_eq!(run.lines, ["x"]);
    }

    #[test]
    fn a_stopped_run_starts_nothing() {
        let p = Processes::new();
        assert_eq!(p.stop(STOP_GRACE), 0);
        assert_eq!(p.run("true", &[]).unwrap().status, STATUS_NOT_STARTED);
    }
}
