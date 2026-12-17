//! The track keys a Luau key printer prints from Kit evaluated as the place evaluates it (venuekeys.luau,
//! hallkeys.luau), run the way `studio/gates/luau_bundle.py` runs a test, through the shared `luaubundle` crate: the
//! printer wrapped as a function of its sources (Kit's chunk, as `studio/gates/kit_source.py` writes it, and the stubs'
//! host), each a Luau long string, in a private copy of the repo's top folder the printer is under, so its relative
//! requires resolve as in the repo; then `luau` on it.

use std::collections::BTreeSet;
use std::fs;
use std::path::{Component, Path, PathBuf};

use luaubundle::{Source, TEMP_PREFIX, TempDir};

use crate::error::{Result, err};
use crate::py;

/// The prefix of each line a printer prints per key (venuekeys.luau's KEY_PREFIX).
pub const KEY_PREFIX: &str = "key ";

/// A key printer: its file, repo-relative, and its sources in order.
#[derive(Clone, Copy, Debug)]
pub struct Printer {
    pub test: &'static str,
    pub sources: [Source<'static>; 2],
}

/// The stubs' host every printer loads Kit behind.
const STUBS_HOST: Source = Source::File("studio/npc/tests/kit.luau");

/// Every show venue's track keys in VenueLists' order.
pub const VENUE_KEYS: Printer = Printer {
    test: "studio/club/tests/show/venuekeys.luau",
    sources: [Source::Kit, STUBS_HOST],
};

/// The hall's Dj zone track keys.
pub const HALL_KEYS: Printer = Printer {
    test: "studio/club/tests/show/hallkeys.luau",
    sources: [Source::Kit, STUBS_HOST],
};

/// The keys `printer` prints, in order.
pub fn printed_keys(repo: &Path, printer: &Printer) -> Result<Vec<String>> {
    let stdout = run(repo, printer, true)?;
    let keys: Vec<String> = py::splitlines(&stdout)
        .into_iter()
        .filter_map(|line| line.strip_prefix(KEY_PREFIX).map(str::to_owned))
        .collect();
    if keys.is_empty() {
        return err(format!("{} listed no keys", printer.test));
    }
    Ok(keys)
}

/// Resolve the printers' direct literal imports, including transitive ones relative to each
/// module. Ambiguous calls and paths keep the full mirror. Kit and its stubs arrive as text.
fn imports(repo: &Path, test: &Path) -> Option<BTreeSet<PathBuf>> {
    let mut pending = vec![test.to_path_buf()];
    let mut files = BTreeSet::new();
    while let Some(file) = pending.pop() {
        if !files.insert(file.clone()) {
            continue;
        }
        let text = fs::read_to_string(repo.join(&file)).ok()?;
        for line in text.lines().map(str::trim).filter(|l| !l.starts_with("--")) {
            for call in line.split("require").skip(1) {
                if call.starts_with(" = function") || call.starts_with(char::is_alphanumeric) {
                    continue;
                } // KitLoad's injected Plan resolver
                let (relative, _) = call.strip_prefix("(\"")?.split_once("\")")?;
                if !relative.starts_with('.') || relative.contains(['"', '\\']) {
                    return None;
                }
                let mut path = file.parent()?.to_owned();
                for part in Path::new(relative).components() {
                    match part {
                        Component::Normal(name) => path.push(name),
                        Component::CurDir => {}
                        Component::ParentDir if path.pop() => {}
                        _ => return None,
                    }
                }
                path.set_extension("luau");
                if !repo.join(&path).is_file() {
                    return None;
                }
                pending.push(path);
            }
        }
    }
    Some(files)
}

/// The printer's stdout, or an error with luau's stderr (else its stdout) when it fails.
fn run(repo: &Path, printer: &Printer, narrow: bool) -> Result<String> {
    let test_abs =
        fs::canonicalize(repo.join(printer.test)).map_err(|e| crate::error::Error(format!("{}: {e}", printer.test)))?;
    let Ok(test_rel) = test_abs.strip_prefix(repo) else {
        return err(format!("{} is not inside the repo {}", printer.test, repo.display()));
    };
    let text = luaubundle::bundle_text(
        repo,
        &luaubundle::source::read(&test_abs).map_err(bundle_error)?,
        &printer.sources,
    )
    .map_err(bundle_error)?;
    let root = TempDir::new(TEMP_PREFIX).map_err(bundle_error)?;
    let bundle = if let Some(files) = narrow.then(|| imports(repo, test_rel)).flatten() {
        luaubundle::tree::mirror_files(repo, root.path(), files.iter().map(PathBuf::as_path)).map_err(bundle_error)?;
        root.path().join(test_rel)
    } else {
        luaubundle::mirror(repo, root.path(), test_rel).map_err(bundle_error)?
    };
    fs::write(&bundle, text).map_err(|e| crate::error::Error(format!("{}: {e}", bundle.display())))?;
    let out = luaubundle::luau_command(repo, &bundle, false)
        .output()
        .map_err(|e| crate::error::Error(format!("{}: {e}", luaubundle::LUAU)))?;
    let stdout = String::from_utf8_lossy(&out.stdout).into_owned();
    if !out.status.success() {
        let stderr = String::from_utf8_lossy(&out.stderr);
        let reason = if stderr.is_empty() { stdout.as_str() } else { &stderr };
        return err(format!("{} failed: {}", printer.test, py::strip(reason)));
    }
    Ok(stdout)
}

/// A bundle failure as this crate's error.
fn bundle_error(e: luaubundle::Error) -> crate::error::Error {
    crate::error::Error(e.0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn printers_walk_only_their_modules() {
        let repo = Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("../../..")
            .canonicalize()
            .unwrap_or_else(|e| panic!("{e}"));
        for printer in [VENUE_KEYS, HALL_KEYS] {
            let files = imports(&repo, Path::new(printer.test))
                .unwrap_or_else(|| panic!("{} needs a full mirror", printer.test));
            assert!(files.contains(Path::new("studio/build/Plan.luau")));
            assert!(
                !files
                    .iter()
                    .any(|path| path.starts_with("studio/club/client/PreparedNumerics"))
            );
            eprintln!("{} copied paths: {}", printer.test, files.len());
            let keys = printed_keys(&repo, &printer).unwrap_or_else(|e| panic!("{e}"));
            assert!(!keys.is_empty());
            assert_eq!(
                run(&repo, &printer, true).unwrap_or_else(|e| panic!("{e}")),
                run(&repo, &printer, false).unwrap_or_else(|e| panic!("{e}"))
            );
        }
        let repo = TempDir::new(TEMP_PREFIX).unwrap_or_else(|e| panic!("{e}"));
        let dynamic = Path::new("dynamic.luau");
        fs::write(repo.path().join(dynamic), "return require(name)").unwrap_or_else(|e| panic!("{e}"));
        assert!(imports(repo.path(), dynamic).is_none());
    }
}
