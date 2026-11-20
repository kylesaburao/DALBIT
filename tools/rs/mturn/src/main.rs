//! The `mturn` binary: one subcommand per turn task (today `expected`).

use std::process;

use mturn::cli::{self, Action};
use mturn::expected;

/// The exit code of a run that printed no FAIL.
const OK_EXIT: i32 = 0;
/// The exit code of a run that ended in a FAIL line.
const FAIL_EXIT: i32 = 1;
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let code = match cli::parse(&args) {
        Ok(Action::Expected {
            root,
            base,
            candidates,
            head,
            served,
            repo,
        }) => {
            let report = expected::run(
                &root,
                base.as_deref(),
                candidates,
                &head,
                served.as_deref(),
                repo.as_deref(),
            );
            for line in &report.lines {
                println!("{line}");
            }
            if report.ok { OK_EXIT } else { FAIL_EXIT }
        }
        Err(reason) => {
            eprintln!("mturn: {reason}");
            USAGE_EXIT
        }
    };
    process::exit(code);
}
