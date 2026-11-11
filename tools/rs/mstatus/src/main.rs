//! The `mstatus` binary: gathers the machine's screen and prints it.

use std::io::{self, Write};
use std::path::PathBuf;
use std::process;

use common::jobs::JOBS_ROOT;
use common::machine_lock::{FULL_RUN_LOCK, FULL_SUITE_LOCK};
use common::status::unix_now;
use mstatus::cli::{self, Action};
use mstatus::gather::places::PLACES_SCRIPT;
use mstatus::gather::{Sources, gather};
use mstatus::render::render;

/// The ref branches are compared with.
const UPSTREAM: &str = "origin/main";
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The exit code when the screen could not be made or printed.
const FAILED_EXIT: i32 = 1;
/// Starts mstatus's own messages on stderr.
const ERROR_PREFIX: &str = "mstatus: ";

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let code = match cli::parse(&args) {
        Ok(Action::Help) => print(&cli::usage()),
        Ok(Action::Show(hours)) => show(hours),
        Err(reason) => fail(&reason, USAGE_EXIT),
    };
    process::exit(code);
}

fn show(hours: u64) -> i32 {
    let (cwd, now) = match std::env::current_dir().and_then(|cwd| Ok((cwd, unix_now()?))) {
        Ok(found) => found,
        Err(error) => return fail(&error.to_string(), FAILED_EXIT),
    };
    let sources = Sources {
        cwd,
        upstream: UPSTREAM.to_owned(),
        jobs_root: PathBuf::from(JOBS_ROOT),
        pool_path: PathBuf::from(FULL_RUN_LOCK),
        pool_size: None,
        full_suite_path: PathBuf::from(FULL_SUITE_LOCK),
        places_script: PLACES_SCRIPT.to_owned(),
    };
    print(&render(&gather(&sources, now, hours)))
}

fn print(text: &str) -> i32 {
    let mut out = io::stdout().lock();
    match out.write_all(text.as_bytes()).and_then(|()| out.flush()) {
        Ok(()) => 0,
        Err(error) => fail(&error.to_string(), FAILED_EXIT),
    }
}

fn fail(reason: &str, code: i32) -> i32 {
    eprintln!("{ERROR_PREFIX}{reason}");
    code
}
