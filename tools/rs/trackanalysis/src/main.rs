//! The `trackanalysis` binary (the crate docs are its contract).

use std::path::PathBuf;
use std::process;

use trackanalysis::run::{Options, Outcome, abspath, repo_root, run};

/// The program's name in its messages.
const PROGRAM: &str = "trackanalysis";
/// The options.
const CHECK: &str = "--check";
const GAPS: &str = "--gaps";
/// The exit codes: done, a failed check or run.
const OK_EXIT: i32 = 0;
const FAIL_EXIT: i32 = 1;

fn usage() -> String {
    format!(
        "usage: cargo run -q --release --manifest-path tools/rs/Cargo.toml -p {PROGRAM} -- [{CHECK}] [{GAPS}] \
         <folder of band logs> [<folder of the hall's band logs>]"
    )
}

fn main() {
    let (mut check, mut gaps) = (false, false);
    let mut folders = Vec::new();
    for arg in std::env::args().skip(1) {
        match arg.as_str() {
            CHECK => check = true,
            GAPS => gaps = true,
            option if option.starts_with('-') => {
                eprintln!("{PROGRAM}: unknown option {option:?}\n{}", usage());
                process::exit(FAIL_EXIT);
            }
            _ => folders.push(PathBuf::from(arg)),
        }
    }
    if !(1..=2).contains(&folders.len()) {
        eprintln!("{}", usage());
        process::exit(FAIL_EXIT);
    }
    let result = (|| {
        let repo = repo_root()?;
        let options = Options {
            folder: abspath(&folders[0])?,
            hall_folder: folders.get(1).map(|f| abspath(f)).transpose()?,
            check,
            gaps,
        };
        run(&repo, &options)
    })();
    match result {
        Ok(Outcome::Done) => process::exit(OK_EXIT),
        Ok(Outcome::CheckFailed) => process::exit(FAIL_EXIT),
        Err(e) => {
            eprintln!("{PROGRAM}: {e}");
            process::exit(FAIL_EXIT);
        }
    }
}
