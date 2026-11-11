//! Whether a process is alive, asked of `kill -0 <pid>` run as a child process (no signal is sent, and no unsafe code
//! or libc is needed).

use std::io;
use std::process::{Command, Stdio};

/// The program and argument that test a pid without signalling it.
const KILL: &str = "kill";
const KILL_PROBE: &str = "-0";

/// True when the process `pid` is alive (`kill -0 <pid>` succeeds); an error when `kill` could not be run. A process
/// that has exited but not been reaped by its parent (a zombie) still counts as alive.
pub fn pid_alive(pid: u32) -> io::Result<bool> {
    Command::new(KILL)
        .arg(KILL_PROBE)
        .arg(pid.to_string())
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .map(|status| status.success())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn this_process_is_alive_and_a_reaped_child_is_not() {
        assert!(pid_alive(std::process::id()).unwrap());
        let mut child = Command::new("true").spawn().unwrap();
        let pid = child.id();
        child.wait().unwrap();
        assert!(!pid_alive(pid).unwrap());
    }
}
