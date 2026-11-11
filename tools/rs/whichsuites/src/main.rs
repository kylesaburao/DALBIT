//! The `which_suites` binary: the same arguments, output and exit codes as studio/gates/which_suites.py.

use std::io;
use std::process;

use whichsuites::cli::prog;
use whichsuites::run::{EXIT_CRASH, main_with};

/// The program name when argv[0] is missing.
const DEFAULT_PROG: &str = "which_suites";

fn main() {
    let mut argv = std::env::args_os().map(|a| a.to_string_lossy().into_owned());
    let name = prog(&argv.next().unwrap_or_else(|| DEFAULT_PROG.to_owned()));
    let args: Vec<String> = argv.collect();
    let code = match std::env::current_dir() {
        Ok(cwd) => main_with(&name, &args, &cwd, &mut io::stdout().lock(), &mut io::stderr().lock()),
        Err(error) => {
            eprintln!("which_suites: error: no current folder: {error}");
            EXIT_CRASH
        }
    };
    process::exit(code);
}
