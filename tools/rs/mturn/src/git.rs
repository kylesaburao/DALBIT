//! The one place `mturn` runs git: through `std::process::Command`, in a repository folder.

use std::path::Path;
use std::process::Command;

/// The program run.
const GIT: &str = "git";

/// The top level of the repository `start` is in.
pub fn toplevel(start: &Path) -> Result<String, String> {
    run(start, &["rev-parse", "--show-toplevel"]).map(|out| out.trim().to_owned())
}

/// Git's stdout for `args` run in `repo`, or its stderr (or the start failure) as the error.
pub fn run(repo: &Path, args: &[&str]) -> Result<String, String> {
    let output = Command::new(GIT)
        .arg("-C")
        .arg(repo)
        .args(args)
        .output()
        .map_err(|error| format!("could not run git: {error}"))?;
    if output.status.success() {
        Ok(String::from_utf8_lossy(&output.stdout).into_owned())
    } else {
        Err(String::from_utf8_lossy(&output.stderr).trim().to_owned())
    }
}

/// Whether `run` succeeds, for yes or no questions (`merge-base --is-ancestor`).
pub fn succeeds(repo: &Path, args: &[&str]) -> bool {
    Command::new(GIT)
        .arg("-C")
        .arg(repo)
        .args(args)
        .output()
        .is_ok_and(|output| output.status.success())
}
