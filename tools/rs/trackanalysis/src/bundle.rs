//! The track keys a Luau key printer prints from Kit evaluated as the place evaluates it (venuekeys.luau,
//! hallkeys.luau), run the way `studio/gates/luau_bundle.py` runs a test: the printer wrapped as a function of its
//! sources (Kit's chunk, as `studio/gates/kit_source.py` writes it, and the stubs' host), each a Luau long string, in a
//! private copy of the repo's top folder the printer is under, so its relative requires resolve as in the repo; then
//! `luau` on it. Each constant is the Python's under its name (`tests/drift.rs` holds them to it).

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicUsize, Ordering};

use crate::error::{Result, err};
use crate::py;

/// The luau binary (luau_bundle.py `LUAU`).
const LUAU: &str = "luau";
/// luau's flags by default (luau_bundle.py `LUAU_FLAGS`) and when PLAIN_ENV is set (`PLAIN_FLAGS`, none).
const LUAU_FLAGS: [&str; 2] = ["-O2", "--codegen"];
/// The environment variable that asks for the plain interpreter (luau_bundle.py `PLAIN_ENV`).
const PLAIN_ENV: &str = "MOONLIGHT_LUAU_PLAIN";
/// The wrapper around the printer and its sources (luau_bundle.py `WRAP_OPEN`, `WRAP_CLOSE`, `WRAP_END`, `ARG_JOIN`).
const WRAP_OPEN: &str = "return (function(...) ";
const WRAP_CLOSE: &str = "\nend)(\n";
const WRAP_END: &str = "\n)\n";
const ARG_JOIN: &str = ",\n";
/// The prefix of the private tree's folder (luau_bundle.py `TEMP_PREFIX`).
const TEMP_PREFIX: &str = "luau_bundle-";
/// How Kit's chunk inlines a sibling module (kit_source.py `INLINE_FORM`, with `{}` for its text).
const INLINE_FORM: &str = "(function()\n{}\nend)()";
/// A module's file extension (kit_source.py `LUAU_EXT`).
const LUAU_EXT: &str = ".luau";
/// The placeholder in kit's REQUIRE_FORM and in INLINE_FORM.
const PLACEHOLDER: &str = "{}";
/// The prefix of each line a printer prints per key (track_analysis.py:106, venuekeys.luau's KEY_PREFIX).
pub const KEY_PREFIX: &str = "key ";

/// A source a printer takes as one of its `...` values.
#[derive(Clone, Copy, Debug)]
pub enum Source {
    /// Kit's chunk (luau_bundle.py's `kit`).
    Kit,
    /// A file's text, repo-relative.
    File(&'static str),
}

/// A key printer: its file, repo-relative, and its sources in order.
#[derive(Clone, Copy, Debug)]
pub struct Printer {
    pub test: &'static str,
    pub sources: [Source; 2],
}

/// The stubs' host every printer loads Kit behind (track_analysis.py:100).
const STUBS_HOST: Source = Source::File("studio/npc/tests/kit.luau");

/// Every show venue's track keys in VenueLists' order (track_analysis.py:100).
pub const VENUE_KEYS: Printer = Printer {
    test: "studio/club/tests/show/venuekeys.luau",
    sources: [Source::Kit, STUBS_HOST],
};

/// The hall's Dj zone track keys (track_analysis.py:102).
pub const HALL_KEYS: Printer = Printer {
    test: "studio/club/tests/show/hallkeys.luau",
    sources: [Source::Kit, STUBS_HOST],
};

/// The keys `printer` prints, in order.
pub fn printed_keys(repo: &Path, printer: &Printer) -> Result<Vec<String>> {
    let stdout = run(repo, printer)?;
    let keys: Vec<String> = py::splitlines(&stdout)
        .into_iter()
        .filter_map(|line| line.strip_prefix(KEY_PREFIX).map(str::to_owned))
        .collect();
    if keys.is_empty() {
        return err(format!("{} listed no keys", printer.test));
    }
    Ok(keys)
}

/// The printer's stdout, or an error with luau's stderr (else its stdout) when it fails.
fn run(repo: &Path, printer: &Printer) -> Result<String> {
    let test_abs =
        fs::canonicalize(repo.join(printer.test)).map_err(|e| crate::error::Error(format!("{}: {e}", printer.test)))?;
    let Ok(test_rel) = test_abs.strip_prefix(repo) else {
        return err(format!("{} is not inside the repo {}", printer.test, repo.display()));
    };
    let mut args = Vec::new();
    for source in printer.sources {
        args.push(long_string(&source_text(repo, source)?));
    }
    let text = format!(
        "{WRAP_OPEN}{}{WRAP_CLOSE}{}{WRAP_END}",
        read(&test_abs)?,
        args.join(ARG_JOIN)
    );
    let root = TempDir::new()?;
    let Some(top) = test_rel.components().next() else {
        return err(format!("{} has no folder", printer.test));
    };
    copy_tree(&repo.join(top), &root.0.join(top))?;
    let bundle = root.0.join(test_rel);
    fs::write(&bundle, text).map_err(|e| crate::error::Error(format!("{}: {e}", bundle.display())))?;
    let plain = std::env::var(PLAIN_ENV).is_ok_and(|v| !v.is_empty());
    let flags: &[&str] = if plain { &[] } else { &LUAU_FLAGS };
    let out = Command::new(LUAU)
        .args(flags)
        .arg(&bundle)
        .current_dir(repo)
        .output()
        .map_err(|e| crate::error::Error(format!("{LUAU}: {e}")))?;
    let stdout = String::from_utf8_lossy(&out.stdout).into_owned();
    if !out.status.success() {
        let stderr = String::from_utf8_lossy(&out.stderr);
        let reason = if stderr.is_empty() { stdout.as_str() } else { &stderr };
        return err(format!("{} failed: {}", printer.test, py::strip(reason)));
    }
    Ok(stdout)
}

/// A source's text without its trailing newlines (luau_bundle.py `source_text`).
fn source_text(repo: &Path, source: Source) -> Result<String> {
    let text = match source {
        Source::Kit => kit_chunk(repo)?,
        Source::File(path) => read(&repo.join(path))?,
    };
    Ok(text.trim_end_matches('\n').to_owned())
}

/// One Luau chunk that evaluates to Kit (kit_source.py `kit_chunk`): the entry module's text with each sibling it
/// requires inlined where it requires it.
pub fn kit_chunk(repo: &Path) -> Result<String> {
    let entry = kit::KIT_MODULES[0];
    let mut chunk = read(&repo.join(entry))?;
    let entry_text = chunk.clone();
    for path in &kit::KIT_MODULES[1..] {
        let expr = require_text(path);
        if !entry_text.contains(&expr) {
            continue;
        }
        let count = chunk.matches(&expr).count();
        if count != 1 {
            return err(format!("{entry} requires {expr} {count} times; kit_chunk inlines one"));
        }
        let sibling = read(&repo.join(path))?;
        chunk = chunk.replace(
            &expr,
            &INLINE_FORM.replacen(PLACEHOLDER, sibling.trim_end_matches('\n'), 1),
        );
    }
    Ok(chunk)
}

/// The expression Kit requires the sibling at `path` with (kit_source.py `require_text`).
fn require_text(path: &str) -> String {
    let name = path.rsplit('/').next().unwrap_or(path);
    let name = name.strip_suffix(LUAU_EXT).unwrap_or(name);
    kit::REQUIRE_FORM.replacen(PLACEHOLDER, name, 1)
}

/// `text` as a Luau long bracket string whose level appears nowhere in it (build_mock_test.py `long_string`).
#[must_use]
pub fn long_string(text: &str) -> String {
    let mut level = 1;
    while text.contains(&format!("]{}]", "=".repeat(level))) {
        level += 1;
    }
    let eq = "=".repeat(level);
    format!("[{eq}[\n{text}]{eq}]")
}

/// A file's text, read as UTF-8.
fn read(path: &Path) -> Result<String> {
    fs::read_to_string(path).map_err(|e| crate::error::Error(format!("cannot read {}: {e}", path.display())))
}

/// Copies the folder `from` to `to` with every symlink replaced by a copy of what it resolves to, since luau's require
/// resolves no symlink (`std::fs::copy` clones each file on APFS, so the copy shares disk blocks until written).
fn copy_tree(from: &Path, to: &Path) -> Result<()> {
    let fail = |p: &Path, e: std::io::Error| crate::error::Error(format!("cannot copy {}: {e}", p.display()));
    fs::create_dir_all(to).map_err(|e| fail(to, e))?;
    for entry in fs::read_dir(from).map_err(|e| fail(from, e))? {
        let entry = entry.map_err(|e| fail(from, e))?;
        let source = entry.path();
        let target = to.join(entry.file_name());
        if fs::metadata(&source).map_err(|e| fail(&source, e))?.is_dir() {
            copy_tree(&source, &target)?;
        } else {
            fs::copy(&source, &target).map_err(|e| fail(&source, e))?;
        }
    }
    Ok(())
}

/// A private temporary folder, removed when dropped.
struct TempDir(PathBuf);

impl TempDir {
    fn new() -> Result<Self> {
        static SERIAL: AtomicUsize = AtomicUsize::new(0);
        let name = format!(
            "{TEMP_PREFIX}{}-{}",
            std::process::id(),
            SERIAL.fetch_add(1, Ordering::Relaxed)
        );
        let path = std::env::temp_dir().join(name);
        fs::create_dir(&path).map_err(|e| crate::error::Error(format!("cannot make {}: {e}", path.display())))?;
        Ok(Self(path))
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        // a folder left behind costs only disk in the temporary folder; the run's result stands either way
        let _ = fs::remove_dir_all(&self.0);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn long_strings_pick_a_free_level() {
        assert_eq!(long_string("a"), "[=[\na]=]");
        assert_eq!(long_string("x]=]y"), "[==[\nx]=]y]==]");
    }

    /// The constants against the Python runner's and Kit source's text (a drift test; it goes when they are ported).
    #[test]
    fn the_constants_match_the_python() {
        let repo = Path::new(env!("CARGO_MANIFEST_DIR"))
            .ancestors()
            .nth(3)
            .unwrap_or(Path::new("."));
        let bundle = pysource::PySource::load(repo, "studio/gates/luau_bundle.py").unwrap_or_else(|e| panic!("{e}"));
        let string = |name: &str| bundle.string(name).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(string("LUAU"), LUAU);
        assert_eq!(string("PLAIN_ENV"), PLAIN_ENV);
        assert_eq!(string("WRAP_OPEN"), WRAP_OPEN);
        assert_eq!(string("WRAP_CLOSE"), WRAP_CLOSE);
        assert_eq!(string("WRAP_END"), WRAP_END);
        assert_eq!(string("ARG_JOIN"), ARG_JOIN);
        assert_eq!(string("TEMP_PREFIX"), TEMP_PREFIX);
        let flags = format!("({})", LUAU_FLAGS.map(|f| format!("\"{f}\"")).join(", "));
        bundle.expect("LUAU_FLAGS", &flags).unwrap_or_else(|e| panic!("{e}"));
        let source = pysource::PySource::load(repo, "studio/gates/kit_source.py").unwrap_or_else(|e| panic!("{e}"));
        let inline = source.string("INLINE_FORM").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(inline.replace("%s", PLACEHOLDER), INLINE_FORM);
        assert_eq!(source.string("LUAU_EXT").unwrap_or_else(|e| panic!("{e}")), LUAU_EXT);
    }

    #[test]
    fn require_text_names_the_module() {
        assert_eq!(require_text("a/b/KitPalette.luau"), "require(script.Parent.KitPalette)");
    }
}
