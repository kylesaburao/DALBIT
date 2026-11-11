//! The `mcheck` binary: parses the command line, writes the event to the journal, then notifies the dashboard and
//! ignores how that went. Exit codes are [`mcheck::error`]'s.

use std::io::{self, Write};
use std::process;

use mcheck::call::{self, Env};
use mcheck::cli::{self, Caller, Command, USAGE};
use mcheck::error::{McheckError, WRITTEN_EXIT};
use mcheck::notify::{self, NOTIFY_BUDGET, SERVER_ADDR_ENV};

/// Starts mcheck's own messages on stderr.
const ERROR_PREFIX: &str = "mcheck: ";

fn main() {
    let argv: Vec<String> = std::env::args().skip(1).collect();
    process::exit(run(&argv));
}

fn run(argv: &[String]) -> i32 {
    let cwd = match std::env::current_dir() {
        Ok(cwd) => cwd,
        Err(error) => return fail(&McheckError::Root(format!("no working folder: {error}"))),
    };
    let caller = Caller {
        cwd,
        host_pid: std::os::unix::process::parent_id(),
    };
    match cli::parse(argv, &caller) {
        Ok(Command::Help) => {
            let _ = io::stdout().lock().write_all(USAGE.as_bytes());
            WRITTEN_EXIT
        }
        Ok(Command::Event(request)) => match call::write(request, &caller, &Env::from_process()) {
            Ok(written) => {
                let addr_override = std::env::var(SERVER_ADDR_ENV).ok();
                let _ = notify::address(addr_override.as_deref())
                    .and_then(|addr| notify::notify(addr, &written.line, NOTIFY_BUDGET));
                WRITTEN_EXIT
            }
            Err(error) => fail(&error),
        },
        Err(error) => fail(&error),
    }
}

/// Prints `error` as one line on stderr and returns its exit code.
fn fail(error: &McheckError) -> i32 {
    let _ = writeln!(io::stderr().lock(), "{ERROR_PREFIX}{error}");
    error.exit_code()
}
