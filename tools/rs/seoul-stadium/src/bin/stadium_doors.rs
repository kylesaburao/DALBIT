//! `stadium_doors`: the tower joints' glazed closure and its `DoorLeaf` models (brief 64 items 30.1 and 34.4),
//! appended to the committed Stadium pages (`seoul_stadium::doors`).
//!
//! ```text
//! stadium_doors --check | --write
//! ```
//!
//! Run from inside the repo: its root is the working directory's git toplevel. The run reads
//! `studio/context/SeoulPlanStadium.luau` and its pages, takes the closure's own rows off (so a second run gives the
//! same bytes), builds the closure, appends its rows after every existing row and renders the pages. Then it runs
//! `stadium.door_leaves`, `stadium.door_gate_point` and the Stadium's part of `core.show-data-identical` on them and
//! prints the check lines.
//!
//! - `--check` prints `same` or `differs` per page and exits 1 when one differs;
//! - `--write` writes the pages that differ.
//!
//! Exit codes: 0 every page the run's (or written), 1 a page differs (`--check`), 2 a usage error, 3 the run failed,
//! 4 a blocking check failed.

use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode};

use checks::{PASS_EXIT, Report, TierTable};
use kit::Kit;
use seoul_core::Frames;
use seoul_core::finishes::Finishes;
use seoul_stadium::doors::append::{append, strings_of};
use seoul_stadium::doors::checks::{RADIUS_PATH, outcomes};
use seoul_stadium::doors::page::{Pages, strip};
use seoul_stadium::doors::{DoorsError, PAGES_DIR, TIER_TABLE, build, compacted, spec};

/// The usage line.
const USAGE: &str = "usage: stadium_doors --check | --write";
/// Every page is the run's.
const EXIT_SAME: u8 = 0;
/// `--check`: a page differs.
const EXIT_DIFFERS: u8 = 1;
/// A usage error.
const EXIT_USAGE: u8 = 2;
/// The run failed.
const EXIT_FAILED: u8 = 3;
/// A blocking check failed.
const EXIT_CHECK_FAILED: u8 = 4;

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
            eprintln!("stadium_doors: run failed: {e}");
            ExitCode::from(EXIT_FAILED)
        }
    }
}

/// The repo's root: the working directory's git toplevel.
fn repo_root() -> Result<PathBuf, DoorsError> {
    let out = Command::new("git")
        .args(["rev-parse", "--show-toplevel"])
        .output()
        .map_err(|e| DoorsError::Io(format!("git: {e}")))?;
    if !out.status.success() {
        return Err(DoorsError::Io("not inside a git checkout".to_owned()));
    }
    Ok(PathBuf::from(String::from_utf8_lossy(&out.stdout).trim()))
}

/// A path relative to the root, for the report.
fn shown(root: &Path, path: &Path) -> String {
    path.strip_prefix(root).unwrap_or(path).display().to_string()
}

/// The run (module doc); its exit code.
fn go(write: bool) -> Result<u8, DoorsError> {
    let root = repo_root()?;
    let ctx = Frames::load(&root)?;
    let radius = Kit::load(&root)?.number(&RADIUS_PATH)?;
    let committed = Pages::read(&root.join(PAGES_DIR))?;
    let mut pages = committed.clone();
    let probe = committed.decode()?;
    let model_of = |name: &str| {
        probe
            .rows
            .models
            .iter()
            .position(|m| m.name == name)
            .and_then(|i| u32::try_from(i + 1).ok())
    };
    let rows = compacted(&build(&ctx, &model_of)?, &Finishes::load(&root)?)?;
    strip(&mut pages, &strings_of(&rows))?;
    append(&mut pages, &rows)?;
    let texts = pages.texts()?;
    let joints = spec::joints(&ctx).ok_or_else(|| DoorsError::Value("a joint has no exit at an offset".to_owned()))?;
    let section = committed
        .modules
        .first()
        .map(|m| m.original.as_ref())
        .unwrap_or_default();
    let table = TierTable::load(&root.join(TIER_TABLE))?;
    let mut report = Report::new(&table);
    for o in outcomes(&pages, section, &ctx, radius, &joints)? {
        report.add(o)?;
    }
    println!(
        "stadium_doors: {} parts, {} models, {} Meta rows appended",
        rows.parts.len(),
        rows.models.len(),
        rows.meta.len()
    );
    let accepted = report.exit_code() == PASS_EXIT;
    let mut differ = 0;
    let mut changed = Vec::new();
    for ((path, text), module) in texts.iter().zip(&committed.modules) {
        if text == module.original.as_ref() {
            println!("stadium_doors: same {}", shown(&root, path));
        } else if write && accepted {
            changed.push((path.as_path(), text.as_str(), module.original.as_ref()));
        } else {
            differ += 1;
            println!("stadium_doors: differs {}", shown(&root, path));
        }
    }
    for line in report.lines() {
        println!("{line}");
    }
    publish(&changed)?;
    for (path, _, _) in changed {
        println!("stadium_doors: wrote {}", shown(&root, path));
    }
    Ok(if !accepted {
        EXIT_CHECK_FAILED
    } else if differ > 0 {
        EXIT_DIFFERS
    } else {
        EXIT_SAME
    })
}

/// Replace a page only after its complete text has been written beside it.
fn replace(path: &Path, text: &str) -> std::io::Result<()> {
    use std::io::Write;
    let temp = path.with_extension(format!("stadium-{}.tmp", std::process::id()));
    let mut file = std::fs::File::create_new(&temp)?;
    let result = file.write_all(text.as_bytes());
    drop(file);
    let result = result.and_then(|()| std::fs::rename(&temp, path));
    if result.is_err() {
        let _ = std::fs::remove_file(temp);
    }
    result
}

/// Restore earlier replacements on a later failure. Keep both diagnostics if recovery fails.
fn publish(changed: &[(&Path, &str, &str)]) -> Result<(), DoorsError> {
    for (i, &(path, text, _)) in changed.iter().enumerate() {
        if let Err(e) = replace(path, text) {
            let mut message = format!("{}: {e}", path.display());
            for &(previous, _, original) in changed[..i].iter().rev() {
                if let Err(err) = replace(previous, original) {
                    message.push_str(&format!("; restore {}: {err}", previous.display()));
                }
            }
            return Err(DoorsError::Io(message));
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_failed_second_page_restores_the_section() -> std::io::Result<()> {
        let folder = std::env::temp_dir().join(format!("stadium-pages-{}", std::process::id()));
        std::fs::create_dir(&folder)?;
        let section = folder.join("root.luau");
        let page = folder.join("absent").join("page.luau");
        std::fs::write(&section, "initial\n")?;
        assert!(publish(&[(&section, "new", "initial\n"), (&page, "parts", "")]).is_err());
        assert_eq!(std::fs::read_to_string(&section)?, "initial\n");
        std::fs::remove_file(section)?;
        std::fs::remove_dir(folder)
    }
}
