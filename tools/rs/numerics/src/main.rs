//! The `numerics` binary (the crate's docs are its contract):
//!   numerics generate [--plain] [--first]   the package from the compiler's tracks; writes the modules and the manifest
//!   numerics check [--plain] [--first]   the package against the show inputs; writes nothing
//!   numerics state [--plain]             the show data files' digests and the current Kit read digests, as JSON

use std::io::{self, Write};
use std::path::PathBuf;
use std::process::{self, Command};

use numerics::check::{check_package, current_state};
use numerics::error::Error;
use numerics::generate::{Options, generate};
use numerics::jobs::Workers;
use numerics::{py, pyjson};

/// The program's name in its lines, its subcommands and options.
const PROGRAM: &str = "numerics";
const GENERATE: &str = "generate";
const CHECK: &str = "check";
const STATE: &str = "state";
const PLAIN: &str = "--plain";
const FIRST: &str = "--first";
/// The prefix of a caught failure (generate_numerics.py `main`).
const FAIL_PREFIX: &str = "FAIL scene numerical package: ";
/// The exit codes: done, a failed check, a bad command line.
const OK_EXIT: i32 = 0;
const FAIL_EXIT: i32 = 1;
const USAGE_EXIT: i32 = 2;

fn usage() -> String {
    format!(
        "usage: {PROGRAM} {GENERATE} [{PLAIN}] [{FIRST}] | {PROGRAM} {CHECK} [{PLAIN}] [{FIRST}] | {PROGRAM} {STATE} [{PLAIN}]"
    )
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
    let known = |o: &String| o == PLAIN || (command != STATE && o == FIRST);
    if !(command == GENERATE || command == CHECK || command == STATE) || !options.iter().all(known) {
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
    // not locked: the slot pool prints its waiting lines on stdout from the generator's worker threads
    let mut out = io::stdout();
    let result = if command == GENERATE {
        Workers::machine(|name| std::env::var_os(name))
            .and_then(|workers| generate(&repo, Options { first, plain }, &workers, &mut out))
    } else if command == CHECK {
        check_package(&repo, first, plain, &mut out)
    } else {
        current_state(&repo, plain, &mut out).and_then(|state| {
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
