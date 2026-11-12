//! `site_plan`: the Site section's run and page (brief 64 item 30.2, package S8a), the interim binary until the `seoul`
//! binary registers sections (rust-roof P19).
//!
//! ```text
//! site_plan --check | --write
//! ```
//!
//! Run from inside the repo: its root is the working directory's git toplevel. Both modes build the Site on the
//! machine pool, write the built page and the per-element diff report against the committed page under
//! `tools/rs/seoul-site/out/` (gitignored), and print the parts, pieces, the section's hidden parts and the diff's
//! unexplained count, and run the Site's checks (layer 5 and the page's P checks), printing every check line and the
//! summary.
//!
//! - `--check` compares the page with `studio/context/SeoulPlanSite.luau` and exits 1 when it differs;
//! - `--write` writes it there;
//! - either exits 4 on a blocking check's `FAIL`.

use std::path::PathBuf;
use std::process::{Command, ExitCode};

use seoul_site::section::entry::{Mode, run};

/// The usage line.
const USAGE: &str = "usage: site_plan --check | --write";
/// The page is the committed one (or was written).
const EXIT_SAME: u8 = 0;
/// `--check`: the page differs.
const EXIT_DIFFERS: u8 = 1;
/// A usage error.
const EXIT_USAGE: u8 = 2;
/// The run failed.
const EXIT_FAILED: u8 = 3;
/// A blocking check failed (whether or not the page differs).
const EXIT_CHECK_FAILED: u8 = 4;
/// `--check`'s flag.
const CHECK: &str = "--check";
/// `--write`'s flag.
const WRITE: &str = "--write";

/// The working directory's git toplevel.
fn root() -> Result<PathBuf, String> {
    let out = Command::new("git")
        .args(["rev-parse", "--show-toplevel"])
        .output()
        .map_err(|e| format!("git: {e}"))?;
    if !out.status.success() {
        return Err(format!(
            "git rev-parse: {}",
            String::from_utf8_lossy(&out.stderr).trim()
        ));
    }
    Ok(PathBuf::from(String::from_utf8_lossy(&out.stdout).trim()))
}

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let mode = match args.iter().map(String::as_str).collect::<Vec<_>>().as_slice() {
        [CHECK] => Mode::Check,
        [WRITE] => Mode::Write,
        _ => {
            eprintln!("site_plan: {USAGE}");
            return ExitCode::from(EXIT_USAGE);
        }
    };
    let outcome = match root()
        .map_err(|e| e.to_string())
        .and_then(|r| run(&r, mode).map_err(|e| e.to_string()))
    {
        Ok(o) => o,
        Err(why) => {
            eprintln!("site_plan: {why}");
            return ExitCode::from(EXIT_FAILED);
        }
    };
    let parts: usize = outcome.page.elements.iter().map(|e| e.parts.len()).sum();
    println!("site_plan: {} elements, {parts} parts", outcome.page.elements.len());
    for (id, n) in &outcome.page.hidden {
        println!("hidden {id}: {n}");
    }
    for line in &outcome.checks {
        println!("{line}");
    }
    println!("diff: {} unexplained changes", outcome.unexplained);
    for p in &outcome.written {
        println!("wrote {}", p.display());
    }
    match (mode, outcome.same) {
        _ if outcome.blocking_fail => {
            println!("FAIL a blocking check failed");
            ExitCode::from(EXIT_CHECK_FAILED)
        }
        (Mode::Check, false) => {
            println!("FAIL the page differs from the committed SeoulPlanSite.luau");
            ExitCode::from(EXIT_DIFFERS)
        }
        _ => {
            println!("PASS");
            ExitCode::from(EXIT_SAME)
        }
    }
}
