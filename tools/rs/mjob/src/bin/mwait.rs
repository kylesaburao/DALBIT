//! The `mwait` binary, `mwait <log> <target> <deadline>`: the one wait on a run (`mjob::wait`). Prints one line and
//! exits with the code of how the wait ended.

use std::io;
use std::path::Path;
use std::process;

use common::jobs::JOBS_ROOT;
use mjob::wait::args;
use mjob::wait::{self, Options, PREFIX, WaitError};

fn main() {
    let argv: Vec<String> = std::env::args().skip(1).collect();
    process::exit(run(&argv));
}

fn run(argv: &[String]) -> i32 {
    let request = match args::parse(argv) {
        Ok(request) => request,
        Err(error) => return fail(&error),
    };
    let resolved = match args::resolve(&request, Path::new(JOBS_ROOT)) {
        Ok(resolved) => resolved,
        Err(error) => return fail(&error),
    };
    let outcome = match wait::wait(&resolved.log, resolved.pid, request.deadline, Options::default()) {
        Ok(outcome) => outcome,
        Err(error) => return fail(&error),
    };
    match wait::print(
        &mut io::stdout().lock(),
        &outcome,
        &resolved.log,
        resolved.pid,
        request.deadline,
    ) {
        Ok(()) => outcome.exit_code(),
        Err(error) => fail(&WaitError::Io(error)),
    }
}

/// Prints `error` as one line on stdout (so a background job's output carries it) and returns its exit code.
fn fail(error: &WaitError) -> i32 {
    println!("{PREFIX}{error}");
    error.exit_code()
}
