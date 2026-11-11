//! The places block: the output lines of `places.sh status`, run from the main checkout. A failure is one line with
//! its exit code (and places.sh's stderr lines before it), never hidden.

use std::path::Path;
use std::process::{Command, Stdio};

use crate::model::Places;

/// The places script, from the main checkout's root.
pub const PLACES_SCRIPT: &str = "tools/director/places.sh";
/// Its status command.
pub const STATUS_COMMAND: &str = "status";

/// Runs `<main>/<script> status` in `main`.
pub fn gather(main: &Path, script: &str) -> Places {
    let output = Command::new(main.join(script))
        .arg(STATUS_COMMAND)
        .current_dir(main)
        .stdin(Stdio::null())
        .output();
    match output {
        Err(error) => Places {
            lines: Vec::new(),
            failure: Some(format!("{script} did not start: {error}")),
        },
        Ok(output) => {
            let mut lines: Vec<String> = String::from_utf8_lossy(&output.stdout)
                .lines()
                .map(str::to_owned)
                .collect();
            let failure = (!output.status.success()).then(|| {
                lines.extend(String::from_utf8_lossy(&output.stderr).lines().map(str::to_owned));
                output.status.to_string()
            });
            Places { lines, failure }
        }
    }
}
