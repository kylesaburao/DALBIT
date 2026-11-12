//! `below_shaft`: the node `seoul.below.service_lift.<Tower>` on the committed Below pages (`seoul_below::node`).
//!
//! ```text
//! below_shaft --check | --write
//! ```
//!
//! Run from inside the repo: its root is the working directory's git toplevel. The run reads the Below pages, the
//! towers' hall inputs and Kit, places each service lift, and prints its rung, offsets, door clearances, stair gap,
//! lobby depth and passage. A re-placed lift is reported, not applied: its rebuilt rows come from the shell and
//! passage ports.
//!
//! - `--check` prints `same` or `differs` for each page and the fact, and exits 1 when one differs;
//! - `--write` writes the files that differ.
//!
//! Exit codes: 0 every file is the run's (or was written), 1 a file differs (`--check`), 2 a usage error, 3 the run
//! failed (a rule it asserts included).

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};

use seoul_below::doors::{FIXTURE, read};
use seoul_below::fact::PATH as FACT_PATH;
use seoul_below::node::run;
use seoul_below::place::Rung;
use seoul_below::{BelowError, Result};

/// The usage line.
const USAGE: &str = "usage: below_shaft --check | --write";
/// The crate's folder under the repo (the fact's home).
const CRATE_DIR: &str = "tools/rs/seoul-below";
/// Every file is the run's.
const EXIT_SAME: u8 = 0;
/// `--check`: a file differs.
const EXIT_DIFFERS: u8 = 1;
/// A usage error.
const EXIT_USAGE: u8 = 2;
/// The run failed.
const EXIT_FAILED: u8 = 3;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let write = match args.as_slice() {
        [a] if a == "--check" => false,
        [a] if a == "--write" => true,
        _ => {
            eprintln!("{USAGE}");
            return ExitCode::from(EXIT_USAGE);
        }
    };
    match go(write) {
        Ok(code) => ExitCode::from(code),
        Err(e) => {
            eprintln!("below_shaft: run failed: {e}");
            ExitCode::from(EXIT_FAILED)
        }
    }
}

/// The repo's root: the working directory's git toplevel.
fn repo_root() -> Result<PathBuf> {
    let out = Command::new("git")
        .args(["rev-parse", "--show-toplevel"])
        .output()
        .map_err(|e| BelowError::Io(format!("git: {e}")))?;
    if !out.status.success() {
        return Err(BelowError::Io("not inside a git checkout".to_owned()));
    }
    Ok(PathBuf::from(String::from_utf8_lossy(&out.stdout).trim()))
}

/// The run (module doc); its exit code.
fn go(write: bool) -> Result<u8> {
    let root = repo_root()?;
    let halls = read(&root.join(CRATE_DIR).join(FIXTURE))?;
    let out = run(&root, &halls, &BTreeMap::new())?;
    for r in &out.report {
        let p = &r.place;
        println!(
            "{} {}: {:?} dx {} dy {}{}",
            p.tower,
            p.letter,
            p.rung,
            p.dx.to_f64(),
            p.dy.to_f64(),
            if r.place.rung == Rung::Replace && !r.applied {
                " (reported, not applied: no rebuilt rows)"
            } else {
                ""
            }
        );
        for (door, head, d) in &r.clearances {
            println!("  door {door} head {head} behind the glass {d}");
        }
        println!("  stair gap {} lobby depth {}", r.stair_gap, r.lobby_d);
        if let Some(fit) = p.fit {
            let (a, b) = (fit.passage.start, fit.passage.end);
            println!(
                "  passage {} ({}, {}) to ({}, {}), length {}",
                if fit.passage.beside { "beside" } else { "from" },
                a.x.to_f64(),
                a.y.to_f64(),
                b.x.to_f64(),
                b.y.to_f64(),
                fit.passage.length.to_f64()
            );
        }
    }
    let mut files = out.texts.clone();
    files.push((root.join(CRATE_DIR).join(FACT_PATH), out.fact.text()?));
    let mut differs = false;
    for (path, text) in files {
        let old = std::fs::read_to_string(&path).unwrap_or_default();
        let same = old == text;
        println!("{} {}", if same { "same" } else { "differs" }, shown(&root, &path));
        if !same && write {
            if let Some(dir) = path.parent() {
                std::fs::create_dir_all(dir).map_err(|e| BelowError::Io(format!("{}: {e}", dir.display())))?;
            }
            std::fs::write(&path, text).map_err(|e| BelowError::Io(format!("{}: {e}", path.display())))?;
        }
        differs |= !same;
    }
    Ok(if differs && !write { EXIT_DIFFERS } else { EXIT_SAME })
}

/// A path relative to the root, for the report.
fn shown(root: &Path, path: &Path) -> String {
    path.strip_prefix(root).unwrap_or(path).display().to_string()
}
