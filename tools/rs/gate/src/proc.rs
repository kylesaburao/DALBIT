//! Running the tools: [`Runner`] is `subprocess.run(cmd, capture_output=True, text=True, timeout=...)`, a trait so the
//! tests hand in stubs as the Python's self-test and crash test do.

use std::io::Read;
use std::path::Path;
use std::process::{Child, Command, Stdio};
use std::sync::mpsc;
use std::thread;
use std::time::{Duration, Instant};

use crate::error::GateError;
use crate::lint::stylua::STYLUA_TOOL;
use crate::py::text::decode_output;

/// A finished run (Python's `CompletedProcess`): the exit code (negative for a signal, as Python gives it) and the
/// decoded output.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Completed {
    /// The exit code, or minus the signal that killed it.
    pub code: i32,
    /// stdout, decoded with universal newlines.
    pub stdout: String,
    /// stderr, decoded the same way.
    pub stderr: String,
}

/// What a run gave: finished, or killed at its timeout (Python's `TimeoutExpired`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Outcome {
    /// It finished.
    Done(Completed),
    /// It ran past its timeout and was killed.
    TimedOut,
}

/// Runs a command to completion with a timeout.
pub trait Runner: Sync {
    /// Runs `cmd` (program and arguments) in the folder `cwd`; `Err` when it can't start.
    fn run(&self, cmd: &[String], cwd: &Path, timeout: Duration) -> Result<Outcome, GateError>;
}

/// The real [`Runner`]: stdin inherited (as Python's), stdout and stderr captured by two reader threads, the child
/// killed when the timeout passes.
#[derive(Debug, Default, Clone, Copy)]
pub struct System;

/// How often the wait checks a child whose pipes have closed but that hasn't exited, until its deadline.
const EXIT_CHECK: Duration = Duration::from_millis(5);

impl Runner for System {
    fn run(&self, cmd: &[String], cwd: &Path, timeout: Duration) -> Result<Outcome, GateError> {
        let (program, args) = cmd.split_first().ok_or_else(|| GateError::crash("an empty command"))?;
        let mut child = Command::new(program)
            .args(args)
            .current_dir(cwd)
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .spawn()
            .map_err(|source| GateError::Spawn {
                program: program.clone(),
                source,
            })?;
        let deadline = Instant::now() + timeout;
        let (sender, receiver) = mpsc::channel();
        let readers = [
            child.stdout.take().map(|pipe| read_all(pipe, 0, sender.clone())),
            child.stderr.take().map(|pipe| read_all(pipe, 1, sender.clone())),
        ];
        drop(sender);
        let mut outputs: [Vec<u8>; 2] = [Vec::new(), Vec::new()];
        let mut open = readers.iter().flatten().count();
        while open > 0 {
            let left = deadline.saturating_duration_since(Instant::now());
            match receiver.recv_timeout(left) {
                Ok((index, bytes)) => {
                    outputs[index] = bytes;
                    open -= 1;
                }
                Err(_) => return kill(&mut child, readers),
            }
        }
        let status = loop {
            match child
                .try_wait()
                .map_err(|e| GateError::crash(format!("waiting for {program}: {e}")))?
            {
                Some(status) => break status,
                None if Instant::now() >= deadline => return kill(&mut child, readers),
                None => thread::sleep(EXIT_CHECK),
            }
        };
        for reader in readers.into_iter().flatten() {
            finish_reader(program, reader)?;
        }
        let [stdout, stderr] = outputs;
        Ok(Outcome::Done(Completed {
            code: exit_code(status),
            stdout: decode_output(&stdout),
            stderr: decode_output(&stderr),
        }))
    }
}

type Reader = thread::JoinHandle<std::io::Result<usize>>;

/// A short read could look like a clean StyLua run, since clean files emit nothing.
fn finish_reader(program: &str, reader: Reader) -> Result<(), GateError> {
    let read = reader.join();
    if program == STYLUA_TOOL {
        read.map_err(|_| GateError::crash("StyLua output reader panicked"))?
            .map_err(|e| GateError::crash(format!("reading StyLua output: {e}")))?;
    }
    Ok(())
}

/// Reads a pipe to its end on a thread and sends `(index, bytes)`.
fn read_all(mut pipe: impl Read + Send + 'static, index: usize, sender: mpsc::Sender<(usize, Vec<u8>)>) -> Reader {
    thread::spawn(move || {
        let mut bytes = Vec::new();
        let read = pipe.read_to_end(&mut bytes);
        let _ = sender.send((index, bytes));
        read
    })
}

/// Kills a child past its timeout, waits for it and its readers (Python's `subprocess.run` does the same).
fn kill(child: &mut Child, readers: [Option<Reader>; 2]) -> Result<Outcome, GateError> {
    let _ = child.kill();
    let _ = child.wait();
    for reader in readers.into_iter().flatten() {
        let _ = reader.join();
    }
    Ok(Outcome::TimedOut)
}

/// The exit code as Python reports it: the code, or minus the signal.
fn exit_code(status: std::process::ExitStatus) -> i32 {
    use std::os::unix::process::ExitStatusExt;
    status.code().or_else(|| status.signal().map(|s| -s)).unwrap_or(-1)
}

/// The directories of `PATH` searched for a program (Python's `shutil.which`).
pub fn which(program: &str) -> Option<std::path::PathBuf> {
    use std::os::unix::fs::PermissionsExt;
    const EXECUTABLE: u32 = 0o111;
    let path = std::env::var_os("PATH")?;
    std::env::split_paths(&path)
        .map(|dir| dir.join(program))
        .find(|candidate| {
            std::fs::metadata(candidate).is_ok_and(|m| m.is_file() && m.permissions().mode() & EXECUTABLE != 0)
        })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn stylua_rejects_incomplete_pipe_reads() {
        struct Broken;
        impl Read for Broken {
            fn read(&mut self, _: &mut [u8]) -> std::io::Result<usize> {
                Err(std::io::ErrorKind::BrokenPipe.into())
            }
        }
        let (sender, _receiver) = mpsc::channel();
        let pipe = (&b"partial"[..]).chain(Broken);
        assert!(finish_reader(STYLUA_TOOL, read_all(pipe, 0, sender)).is_err());
    }
}
