//! The `which_suites_parity` binary: compares studio/gates/which_suites.py with the `which_suites` binary on the
//! parity cases at the current sha (`whichsuites::parity`). A long run (a few seconds of Python per case): start it in
//! the background with a log. From the repo root:
//!     tools/rs/target/release/which_suites_parity [--commits N] [--scratch DIR]
//! It prints one line per case (`SAME` or `DIFF`), then the counts, the first difference and the times, and exits 0
//! when every case is byte-identical, 1 when one differs, 2 on a bad command line and 3 when the harness fails.

use std::io;
use std::path::PathBuf;
use std::process;

use whichsuites::parity::{COMMIT_CASES, Config, run};

/// The exit code when a case differs.
const EXIT_DIFFERENT: i32 = 1;
/// The exit code of a bad command line.
const EXIT_USAGE: i32 = 2;
/// The exit code when the harness itself fails.
const EXIT_FAILED: i32 = 3;
/// The Rust binary, beside this one.
const RUST_BIN: &str = "which_suites";
/// The scratch folder's name under the temp dir, before the pid.
const SCRATCH_PREFIX: &str = "which_suites_parity_";
/// The usage line.
const USAGE: &str = "usage: which_suites_parity [--commits N] [--scratch DIR]";

fn parse(args: &[String]) -> Result<(usize, Option<PathBuf>), String> {
    let mut commits = COMMIT_CASES;
    let mut scratch = None;
    let mut it = args.iter();
    while let Some(arg) = it.next() {
        match arg.as_str() {
            "--commits" => {
                let value = it.next().ok_or("--commits needs a number")?;
                commits = value.parse().map_err(|_| format!("--commits {value}: not a number"))?;
            }
            "--scratch" => scratch = Some(PathBuf::from(it.next().ok_or("--scratch needs a folder")?)),
            other => return Err(format!("unknown argument {other}")),
        }
    }
    Ok((commits, scratch))
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let (commits, scratch) = match parse(&args) {
        Ok(parsed) => parsed,
        Err(reason) => {
            eprintln!("{USAGE}\nwhich_suites_parity: {reason}");
            process::exit(EXIT_USAGE);
        }
    };
    let setup = std::env::current_exe().and_then(|exe| Ok((exe, std::env::current_dir()?)));
    let (exe, cwd) = match setup {
        Ok(found) => found,
        Err(error) => {
            eprintln!("which_suites_parity: {error}");
            process::exit(EXIT_FAILED);
        }
    };
    let repo = match whichsuites::git::toplevel(&cwd) {
        Ok(repo) => repo,
        Err(error) => {
            eprintln!("which_suites_parity: {error}");
            process::exit(EXIT_FAILED);
        }
    };
    let config = Config {
        repo,
        rust_bin: exe.with_file_name(RUST_BIN),
        scratch: scratch.unwrap_or_else(|| std::env::temp_dir().join(format!("{SCRATCH_PREFIX}{}", process::id()))),
        commits,
    };
    let code = match run(&config, &mut io::stdout()) {
        Ok(results) if results.iter().all(|r| r.difference.is_none()) => 0,
        Ok(_) => EXIT_DIFFERENT,
        Err(error) => {
            eprintln!("which_suites_parity: {error}");
            EXIT_FAILED
        }
    };
    process::exit(code);
}
