//! The `numerics` binary (the crate's docs are its contract):
//!   numerics check [--plain] [--first]   generate_numerics.py --check, at byte parity but for the comment-blind
//!                                        per-file digests (`deps::blind_digest`); writes nothing
//!   numerics state [--plain]             the dependencies, source digest and current Kit read digests, as JSON
//!   numerics stamp                       after a Python generation: rewrites the manifest's digests and Index.luau's
//!                                        literal into the comment-blind form (`stamp`); fails on a stale package

use std::io::{self, Write};
use std::path::PathBuf;
use std::process::{self, Command};

use numerics::check::{check_package, current_state};
use numerics::deps::blind_digest;
use numerics::error::Error;
use numerics::stamp::run_stamp;
use numerics::{py, pyjson};

/// The program's name in its lines, its subcommands and options.
const PROGRAM: &str = "numerics";
const CHECK: &str = "check";
const STATE: &str = "state";
const STAMP: &str = "stamp";
const PLAIN: &str = "--plain";
const FIRST: &str = "--first";
/// The prefix of a caught failure (generate_numerics.py `main`).
const FAIL_PREFIX: &str = "FAIL scene numerical package: ";
/// The exit codes: done, a failed check, a bad command line.
const OK_EXIT: i32 = 0;
const FAIL_EXIT: i32 = 1;
const USAGE_EXIT: i32 = 2;

fn usage() -> String {
    format!("usage: {PROGRAM} {CHECK} [{PLAIN}] [{FIRST}] | {PROGRAM} {STATE} [{PLAIN}] | {PROGRAM} {STAMP}")
}

/// The repo: the working folder's git top folder.
fn repo_root() -> Result<PathBuf, String> {
    let out = Command::new("git")
        .args(["rev-parse", "--path-format=absolute", "--show-toplevel"])
        .output()
        .map_err(|e| format!("git: {e}"))?;
    if !out.status.success() {
        return Err(format!(
            "not inside a git checkout: {}",
            py::strip(&String::from_utf8_lossy(&out.stderr))
        ));
    }
    Ok(PathBuf::from(py::strip(&String::from_utf8_lossy(&out.stdout))))
}

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let Some((command, options)) = args.split_first() else {
        eprintln!("{}", usage());
        process::exit(USAGE_EXIT);
    };
    let plain = options.iter().any(|o| o == PLAIN);
    let first = options.iter().any(|o| o == FIRST);
    let known = |o: &String| (command != STAMP && o == PLAIN) || (command == CHECK && o == FIRST);
    if !(command == CHECK || command == STATE || command == STAMP) || !options.iter().all(known) {
        eprintln!("{}", usage());
        process::exit(USAGE_EXIT);
    }
    let repo = match repo_root() {
        Ok(repo) => repo,
        Err(reason) => {
            eprintln!("{PROGRAM}: {reason}");
            process::exit(USAGE_EXIT);
        }
    };
    let stdout = io::stdout();
    let mut out = stdout.lock();
    let result = if command == CHECK {
        check_package(&repo, first, plain, blind_digest, &mut out)
    } else if command == STAMP {
        run_stamp(&repo, &mut out)
    } else {
        current_state(&repo, plain, blind_digest, &mut out).and_then(|state| {
            writeln!(out, "{}", pyjson::dumps_sorted(&state)).map_err(|e| numerics::error::os(&e, None))
        })
    };
    let code = match result {
        Ok(()) => OK_EXIT,
        Err(error) => {
            report(&error);
            FAIL_EXIT
        }
    };
    let _ = out.flush();
    drop(out);
    process::exit(code);
}

/// A failure as the Python prints it: its FAIL line when `main` catches it, else its traceback's last line.
fn report(error: &Error) {
    if error.is_caught() {
        eprintln!("{FAIL_PREFIX}{error}");
    } else {
        eprintln!("{error}");
    }
}
