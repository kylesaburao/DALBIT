//! The `which_suites` binary (the crate docs are its spec); run it through tools/rs/bin/which_suites, which builds it
//! from the checkout it reads.

use std::io;
use std::process;

use whichsuites::cli::prog;
use whichsuites::hold::{HOLD_FILE_ENV, hold_path};
use whichsuites::run::{EXIT_CRASH, Place, main_with};

/// The program name when argv[0] is missing.
const DEFAULT_PROG: &str = "which_suites";

fn main() {
    let mut argv = std::env::args_os().map(|a| a.to_string_lossy().into_owned());
    let name = prog(&argv.next().unwrap_or_else(|| DEFAULT_PROG.to_owned()));
    let args: Vec<String> = argv.collect();
    let code = match std::env::current_dir() {
        Ok(cwd) => {
            let hold_file = hold_path(std::env::var_os(HOLD_FILE_ENV).map(|v| v.to_string_lossy().into_owned()));
            let place = Place {
                cwd: &cwd,
                hold_file: &hold_file,
            };
            main_with(&name, &args, &place, &mut io::stdout().lock(), &mut io::stderr().lock())
        }
        Err(error) => {
            eprintln!("which_suites: error: no current folder: {error}");
            EXIT_CRASH
        }
    };
    process::exit(code);
}
