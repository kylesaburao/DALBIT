//! The `mcheck` binary: parses the command line, writes the event to the journal, then notifies the dashboard and
//! ignores how that went; when the notify failed (the server is down) it starts a detached self-flush
//! (`flush --when-due`) unless one is already waiting. With [`NOTIFY_TRACE_ENV`] set (measurements only) it prints the
//! notify's duration on stderr.
//! `mcheck flush` runs a flush and prints its one line. Exit codes are [`mcheck::error`]'s.

use std::io::{self, Write};
use std::process;
use std::time::Instant;

use mcheck::call::{self, Env};
use mcheck::cli::{self, Caller, Command, USAGE};
use mcheck::error::{McheckError, WRITTEN_EXIT};
use mcheck::flush::{self, FlushPaths, Mode, due};
use mcheck::notify::{self, NOTIFY_BUDGET_ENV, NOTIFY_TRACE_ENV, NOTIFY_TRACE_PREFIX, SERVER_ADDR_ENV};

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
                let budget_override = std::env::var(NOTIFY_BUDGET_ENV).ok();
                let began = Instant::now();
                let notified = notify::address(addr_override.as_deref()).and_then(|addr| {
                    notify::budget(budget_override.as_deref())
                        .and_then(|budget| notify::notify(addr, &written.line, budget))
                });
                if std::env::var_os(NOTIFY_TRACE_ENV).is_some() {
                    let _ = writeln!(
                        io::stderr().lock(),
                        "{NOTIFY_TRACE_PREFIX}{}",
                        began.elapsed().as_micros()
                    );
                }
                if notified.is_err()
                    && let Ok(paths) = FlushPaths::from_env(&written.root)
                {
                    due::spawn_self_flush(&paths);
                }
                WRITTEN_EXIT
            }
            Err(error) => fail(&error),
        },
        Ok(Command::Flush { mode }) => run_flush(&caller, mode),
        Err(error) => fail(&error),
    }
}

/// Runs a flush of the root found from the caller and prints its line (nothing for a skip).
fn run_flush(caller: &Caller, mode: Mode) -> i32 {
    let root = match mcheck::root::locate(&caller.cwd, Env::from_process().root) {
        Ok(root) => root,
        Err(error) => return fail(&error),
    };
    let flushed = FlushPaths::from_env(&root).and_then(|paths| flush::flush(&paths, mode, due::now_ms()));
    match flushed {
        Ok(flushed) => {
            if let Some(line) = flushed.line() {
                let _ = writeln!(io::stdout().lock(), "{line}");
            }
            WRITTEN_EXIT
        }
        Err(error) => fail(&McheckError::Flush(error)),
    }
}

/// Prints `error` as one line on stderr and returns its exit code.
fn fail(error: &McheckError) -> i32 {
    let _ = writeln!(io::stderr().lock(), "{ERROR_PREFIX}{error}");
    error.exit_code()
}
