//! The git commands a flush runs: each in a given folder, with no terminal prompt, none of git's location variables
//! inherited, and a timeout after which git is killed, so a hung network call can't hold the flush lock forever.

use std::io::{Read, Write};
use std::path::Path;
use std::process::{Child, Command, Stdio};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

use super::FlushError;
use crate::root::GIT;

/// The longest any one git command may take (a push or a fetch over the network included).
pub const GIT_TIMEOUT: Duration = Duration::from_secs(60);
/// How often a running git command is checked for its end.
const GIT_POLL: Duration = Duration::from_millis(10);
/// Turns off git's credential prompt (a detached flush has no terminal).
const NO_PROMPT: (&str, &str) = ("GIT_TERMINAL_PROMPT", "0");
/// Git's location variables, which would override `-C`.
const LOCATION_ENV: [&str; 4] = ["GIT_DIR", "GIT_COMMON_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE"];

/// A finished git command.
#[derive(Clone, Debug)]
pub struct GitOutput {
    /// True when it exited 0.
    pub success: bool,
    /// Its exit code (none when a signal ended it).
    pub code: Option<i32>,
    /// Its stdout, trimmed.
    pub stdout: String,
    /// Its stderr, trimmed.
    pub stderr: String,
}

/// Reads all of a child's pipe on a thread of its own.
fn drain(pipe: Option<impl Read + Send + 'static>) -> JoinHandle<std::io::Result<Vec<u8>>> {
    thread::spawn(move || {
        let mut bytes = Vec::new();
        if let Some(mut pipe) = pipe {
            pipe.read_to_end(&mut bytes)?;
        }
        Ok(bytes)
    })
}

fn read(thread: JoinHandle<std::io::Result<Vec<u8>>>) -> Result<Vec<u8>, FlushError> {
    thread
        .join()
        .map_err(|_| FlushError::Setup("Git output reader stopped".into()))?
        .map_err(|source| FlushError::io("read Git output", source))
}

/// Waits for `child` until `deadline`, killing it then.
fn wait(child: &mut Child, deadline: Instant) -> std::io::Result<Option<std::process::ExitStatus>> {
    loop {
        if let Some(status) = child.try_wait()? {
            return Ok(Some(status));
        }
        if Instant::now() >= deadline {
            let _ = child.kill();
            let _ = child.wait();
            return Ok(None);
        }
        thread::sleep(GIT_POLL);
    }
}

/// Runs `git -C <dir> <args>` and returns how it ended; an error when it couldn't start or ran past
/// [`GIT_TIMEOUT`].
pub fn run(dir: &Path, args: &[&str]) -> Result<GitOutput, FlushError> {
    let (mut output, bytes) = execute(dir, args, None)?;
    output.stdout = String::from_utf8_lossy(&bytes).trim().to_owned();
    Ok(output)
}

/// Untrimmed, binary-safe output for Git records and blobs.
pub(super) fn bytes(dir: &Path, args: &[&str], input: Option<Vec<u8>>) -> Result<Vec<u8>, FlushError> {
    let (output, bytes) = execute(dir, args, input)?;
    if output.success {
        Ok(bytes)
    } else {
        Err(FlushError::Git {
            command: args.join(" "),
            detail: output.stderr,
        })
    }
}

fn execute(dir: &Path, args: &[&str], input: Option<Vec<u8>>) -> Result<(GitOutput, Vec<u8>), FlushError> {
    let mut command = Command::new(GIT);
    command.arg("-C").arg(dir).args(args).env(NO_PROMPT.0, NO_PROMPT.1);
    for name in LOCATION_ENV {
        command.env_remove(name);
    }
    let mut child = command
        .stdin(if input.is_some() { Stdio::piped() } else { Stdio::null() })
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|source| FlushError::io(format!("{GIT} {}", args.join(" ")), source))?;
    let writer = child
        .stdin
        .take()
        .zip(input)
        .map(|(mut pipe, bytes)| thread::spawn(move || pipe.write_all(&bytes)));
    let stdout = drain(child.stdout.take());
    let stderr = drain(child.stderr.take());
    let status = wait(&mut child, Instant::now() + GIT_TIMEOUT)
        .map_err(|source| FlushError::io(format!("{GIT} {}", args.join(" ")), source))?;
    let Some(status) = status else {
        return Err(FlushError::Git {
            command: args.join(" "),
            detail: format!("killed after {} s", GIT_TIMEOUT.as_secs()),
        });
    };
    if let Some(writer) = writer {
        writer
            .join()
            .map_err(|_| FlushError::Setup("Git input writer stopped".into()))?
            .map_err(|source| FlushError::io("send Git input", source))?;
    }
    Ok((
        GitOutput {
            success: status.success(),
            code: status.code(),
            stdout: String::new(),
            stderr: String::from_utf8_lossy(&read(stderr)?).trim().to_owned(),
        },
        read(stdout)?,
    ))
}

/// Runs git and requires success; its trimmed stdout.
pub fn ok(dir: &Path, args: &[&str]) -> Result<String, FlushError> {
    let output = run(dir, args)?;
    if output.success {
        Ok(output.stdout)
    } else {
        Err(FlushError::Git {
            command: args.join(" "),
            detail: output.stderr,
        })
    }
}
