//! A script's `...` values (luau_bundle.py `source_text`) and Kit's sources (kit_source.py `kit_files`, `kit_chunk`).

use std::fs;
use std::path::Path;

use crate::{Error, Result};

/// How Kit's chunk inlines a sibling module (kit_source.py `INLINE_FORM`, with `{}` for its text).
const INLINE_FORM: &str = "(function()\n{}\nend)()";
/// The placeholder in INLINE_FORM and in `kit::REQUIRE_FORM`.
const PLACEHOLDER: &str = "{}";
/// A module's file extension (kit_source.py `LUAU_EXT`).
const LUAU_EXT: &str = ".luau";
/// The newline every source loses at its end, as `"$(...)"` strips it (luau_bundle.py `NEWLINE`).
const NEWLINE: char = '\n';

/// A value a script takes as one of its `...`.
#[derive(Clone, Copy, Debug)]
pub enum Source<'a> {
    /// Kit's chunk (luau_bundle.py's `kit`).
    Kit,
    /// A file's text, repo-relative.
    File(&'a str),
}

/// A source's text without its trailing newlines (luau_bundle.py `source_text`).
pub fn source_text(repo: &Path, source: Source<'_>) -> Result<String> {
    let text = match source {
        Source::Kit => kit_chunk(repo)?,
        Source::File(path) => read(&repo.join(path))?,
    };
    Ok(text.trim_end_matches(NEWLINE).to_owned())
}

/// `(path, text)` for every Kit source, in `kit::KIT_MODULES` order: the entry module, then each sibling its text
/// requires (kit_source.py `kit_files`).
pub fn kit_files(repo: &Path) -> Result<Vec<(&'static str, String)>> {
    kit_files_with(repo, read)
}

/// [`kit_files`] with each file read by `read` (given its full path), for a caller with its own read errors.
pub fn kit_files_with<E>(
    repo: &Path,
    read: impl Fn(&Path) -> std::result::Result<String, E>,
) -> std::result::Result<Vec<(&'static str, String)>, E> {
    let entry = kit::KIT_MODULES[0];
    let entry_text = read(&repo.join(entry))?;
    let mut siblings = Vec::new();
    for path in &kit::KIT_MODULES[1..] {
        if entry_text.contains(&require_text(path)) {
            siblings.push((*path, read(&repo.join(path))?));
        }
    }
    let mut files = vec![(entry, entry_text)];
    files.extend(siblings);
    Ok(files)
}

/// One Luau chunk that evaluates to Kit (kit_source.py `kit_chunk`): the entry module's text with each sibling it
/// requires inlined where it requires it.
pub fn kit_chunk(repo: &Path) -> Result<String> {
    let mut files = kit_files(repo)?.into_iter();
    let Some((entry, mut chunk)) = files.next() else {
        return Err(Error(format!("{} has no entry module", repo.display())));
    };
    for (path, text) in files {
        let expr = require_text(path);
        let count = chunk.matches(&expr).count();
        if count != 1 {
            return Err(Error(format!(
                "{entry} requires {expr} {count} times; kit_chunk inlines one"
            )));
        }
        chunk = chunk.replace(
            &expr,
            &INLINE_FORM.replacen(PLACEHOLDER, text.trim_end_matches(NEWLINE), 1),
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
pub fn read(path: &Path) -> Result<String> {
    fs::read_to_string(path).map_err(|e| Error(format!("cannot read {}: {e}", path.display())))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn long_strings_pick_a_free_level() {
        assert_eq!(long_string("a"), "[=[\na]=]");
        assert_eq!(long_string("x]=]y"), "[==[\nx]=]y]==]");
    }

    #[test]
    fn require_text_names_the_module() {
        assert_eq!(require_text("a/b/KitPalette.luau"), "require(script.Parent.KitPalette)");
    }

    /// The inline form against kit_source.py's text (a drift test).
    #[test]
    fn the_inline_form_matches_the_python() {
        let source = pysource::PySource::load(&crate::tree::tests::repo(), "studio/gates/kit_source.py")
            .unwrap_or_else(|e| panic!("{e}"));
        let inline = source.string("INLINE_FORM").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(inline.replace("%s", PLACEHOLDER), INLINE_FORM);
        assert_eq!(source.string("LUAU_EXT").unwrap_or_else(|e| panic!("{e}")), LUAU_EXT);
    }
}
