//! The `idfill` binary.

use std::process;

use idfill::cli::{self, Action, USAGE};
use idfill::run::run;

/// The exit code when every upload has an id.
const OK_EXIT: i32 = 0;
/// The exit code when any upload has none.
const FAIL_EXIT: i32 = 1;
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;
/// The exit code when a file couldn't be read or written or isn't the table it should be.
const ERROR_EXIT: i32 = 3;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let code = match cli::parse(&args) {
        Ok(Action::Help) => {
            print!("{USAGE}");
            OK_EXIT
        }
        Ok(Action::Fill(options)) => match run(&options) {
            Ok(report) => {
                print!("{}", report.text);
                if report.pass { OK_EXIT } else { FAIL_EXIT }
            }
            Err(error) => {
                eprintln!("idfill: {error}");
                ERROR_EXIT
            }
        },
        Err(reason) => {
            eprintln!("idfill: {reason}\n\n{USAGE}");
            USAGE_EXIT
        }
    };
    process::exit(code);
}
