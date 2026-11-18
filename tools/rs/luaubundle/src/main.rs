//! The `mockrun` binary: the drivers that run a harness on the offline build mock (`studio/gates/tests/
//! build_mock_test.luau`), each at the parity of its Python driver.
//!   mockrun boutique   studio/context/tests/boutique.py: the boutique's interior and the joints gate on it
//! Run from inside the checkout; the exit code is luau's.

use std::path::PathBuf;
use std::process::{Command, ExitCode};

use luaubundle::boutique::run_boutique;

const PROGRAM: &str = "mockrun";
const BOUTIQUE: &str = "boutique";
/// The exit code of a failed setup or a bad command line.
const FAIL_EXIT: u8 = 2;

fn repo_root() -> Result<PathBuf, String> {
    let out = Command::new("git")
        .args(["rev-parse", "--path-format=absolute", "--show-toplevel"])
        .output()
        .map_err(|e| format!("git: {e}"))?;
    if !out.status.success() {
        return Err(format!(
            "not inside a git checkout: {}",
            String::from_utf8_lossy(&out.stderr).trim()
        ));
    }
    Ok(PathBuf::from(String::from_utf8_lossy(&out.stdout).trim()))
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    if args.as_slice() != [BOUTIQUE] {
        eprintln!("usage: {PROGRAM} {BOUTIQUE}");
        return ExitCode::from(FAIL_EXIT);
    }
    let code = repo_root().and_then(|repo| run_boutique(&repo).map_err(|e| e.to_string()));
    match code {
        Ok(code) => ExitCode::from(u8::try_from(code).unwrap_or(1)),
        Err(message) => {
            eprintln!("{PROGRAM}: {message}");
            ExitCode::from(FAIL_EXIT)
        }
    }
}
