//! The `mhold` binary: parses the command line and runs it on the machine's pool or landing queue.

use std::ffi::OsString;
use std::io::{self, Write};
use std::process;

use mhold::cli::{self, Action};
use mhold::{hold, land};

/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The exit code when mhold itself failed (no slots, no lock, a command that didn't start).
const FAILED_EXIT: i32 = 125;
/// Starts mhold's own messages on stderr.
const ERROR_PREFIX: &str = "mhold: error: ";

fn main() {
    let args: Vec<OsString> = std::env::args_os().skip(1).collect();
    let env = |name: &str| std::env::var_os(name);
    let code = match cli::parse(&args) {
        Ok(Action::Help) => print(&cli::usage()),
        Ok(Action::Slots(request)) => hold::run(&request, env).unwrap_or_else(|error| fail(&error.to_string())),
        Ok(Action::Land { checkout, branch }) => {
            let path = land::queue_path(env);
            let pid = std::os::unix::process::parent_id();
            match land::hold(path, pid, &checkout, &branch, io::stdin(), &mut io::stdout()) {
                Ok(()) => 0,
                Err(error) => fail(&error.to_string()),
            }
        }
        Err(reason) => {
            eprintln!("{ERROR_PREFIX}{reason}");
            USAGE_EXIT
        }
    };
    process::exit(code);
}

fn print(text: &str) -> i32 {
    let mut out = io::stdout().lock();
    match out.write_all(text.as_bytes()).and_then(|()| out.flush()) {
        Ok(()) => 0,
        Err(error) => fail(&error.to_string()),
    }
}

fn fail(reason: &str) -> i32 {
    eprintln!("{ERROR_PREFIX}{reason}");
    FAILED_EXIT
}
