//! The `mjob` binary: parses the command line and runs it on the machine's jobs root and pool.

use std::io::{self, Write};
use std::path::PathBuf;
use std::process;

use common::jobs::JOBS_ROOT;
use common::machine_lock::{FULL_RUN_LOCK, inherited_slots};
use mcheck::checkin::Settings;
use mjob::checks::{CHECKS, listing};
use mjob::cli::{self, Action};
use mjob::runner::{self, Config, Outcome, RunError, STEP_FAILED_EXIT};
use mjob::stop::Stop;

/// The exit code of a bad command line or an unknown check.
const USAGE_EXIT: i32 = 2;
/// Starts mjob's own messages on stderr.
const ERROR_PREFIX: &str = "mjob: ";
/// Labels the report's path in the closing lines.
const PRINT_REPORT: &str = "report";

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let code = match cli::parse(&args) {
        Ok(Action::Help) => print(&cli::usage()),
        Ok(Action::Checks) => print(&listing(CHECKS)),
        Ok(Action::Run { keep, request }) => run(keep, &request),
        Err(reason) => fail(&reason, USAGE_EXIT),
    };
    process::exit(code);
}

fn print(text: &str) -> i32 {
    let mut out = io::stdout().lock();
    match out.write_all(text.as_bytes()).and_then(|()| out.flush()) {
        Ok(()) => 0,
        Err(error) => fail(&error.to_string(), STEP_FAILED_EXIT),
    }
}

fn fail(reason: &str, code: i32) -> i32 {
    eprintln!("{ERROR_PREFIX}{reason}");
    code
}

fn run(keep: bool, request: &runner::Request) -> i32 {
    let cwd = match std::env::current_dir() {
        Ok(cwd) => cwd,
        Err(error) => return fail(&error.to_string(), STEP_FAILED_EXIT),
    };
    let stop = Stop::new();
    if let Err(error) = stop.trap() {
        return fail(
            &format!("SIGTERM and SIGINT could not be trapped: {error}"),
            STEP_FAILED_EXIT,
        );
    }
    let config = Config {
        cwd,
        jobs_root: PathBuf::from(JOBS_ROOT),
        pool_path: PathBuf::from(FULL_RUN_LOCK),
        pool_size: None,
        inherited_slots: inherited_slots(|name| std::env::var_os(name)),
        checks: CHECKS,
        keep,
        stop,
        checkin: Some(Settings::from_process()),
    };
    match runner::run(&config, request, &mut io::stdout()) {
        Ok(outcome) => print_report(&outcome),
        Err(error @ RunError::Usage(_)) => fail(&error.to_string(), USAGE_EXIT),
        Err(error @ RunError::Setup(_)) => fail(&error.to_string(), STEP_FAILED_EXIT),
    }
}

/// Prints the report's path and text, and returns the job's exit code.
fn print_report(outcome: &Outcome) -> i32 {
    let report = &outcome.paths.report;
    match std::fs::read_to_string(report) {
        Ok(text) => {
            print(&format!("{PRINT_REPORT} {}\n{text}", report.display()));
        }
        Err(error) => {
            fail(&format!("reading {}: {error}", report.display()), outcome.exit);
        }
    }
    outcome.exit
}
