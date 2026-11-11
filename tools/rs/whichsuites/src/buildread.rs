//! What the build reads of Kit, by section (docs/BUILDER.md "Heavy runs" item 3a): the sections whose change needs the
//! wide Kit set and the Seoul suites ([`build_files`], [`BuildReads::scan`] and [`BuildReads::reader_of`]).
//!
//! The build is three sets of files, each with what it reads ([`crate::reads::Reader`]'s closure):
//! - the Seoul generators: the `.py` files in SEOUL_GENERATOR_DIR whose names start with SEOUL_GENERATOR_PREFIX;
//! - the constructors: the `.luau` files under CONSTRUCTOR_ROOTS (Build/*, studio/build's own modules, and
//!   studio/context's, Build5o's included);
//! - the show data: SHOW_GENERATOR, NUMERICS_GENERATOR and every input the numerics manifest lists (its own transitive
//!   set, so not walked again).
//!
//! A folder a closure reads by a name it can't resolve isn't scanned. Kit's own files and shared test infrastructure
//! aren't either (`is_not_walked`), nor any file in a TESTS_DIR folder: the build runs no test.
//!
//! A file names a section by its code (comments stripped: `--` in Luau, `#` in Python and sh):
//! - `Kit.A.B` names `A.B`, and `Kit.A` alone (an alias of the block, `Kit.A[...]`) names all of A; in Python and sh a
//!   regex's `Kit\.A` counts too;
//! - in Luau, a `local K = Kit` (or `= kit.Kit`) makes `K.A.B` a chain too; indexing Kit (or such an alias) by a
//!   variable, or iterating it, reads all of Kit;
//! - in Python and sh, which read Kit's text by regex, a quoted block name names all of that block; and in a file that
//!   reads Kit's text (`py_reads_kit`), a quoted key that Kit's text assigns at a line's start exactly once (a reader
//!   that finds a key by its name alone can only find such a key) names that line's sections, or all of Kit when no
//!   section holds the line. A key name passed to such a reader from another file isn't seen.
//!
//! ANY_TABLE_SECTIONS are the keys the build reads in whichever Kit table its data names: a section with one of them as
//! its key is build-read.

use std::collections::{BTreeMap, BTreeSet};

use regex::Regex;

use crate::consts::{LUAU_EXT, PY_EXT, SCANNED_EXTS, SH_EXT, SHORTEST_KEY, ends_with_any, is_not_walked};
use crate::error::Error;
use crate::holdreport::{NUMERICS_INPUT_PART, SHOW_GENERATOR};
use crate::kitmap::sections::{KitSections, SECTION_DOT, reads_kit_whole};
use crate::kitmap::{self, block_names};
use crate::numerics::numerics_inputs;
use crate::patterns::Patterns;
use crate::py::path::basename;
use crate::py::re::{compile, group, sub};
use crate::py::text::char_len;
use crate::reads::Reader;
use crate::tree::Tree;

/// The Seoul generators' folder.
pub const SEOUL_GENERATOR_DIR: &str = "studio/context";
/// The Seoul generators' name prefix.
pub const SEOUL_GENERATOR_PREFIX: &str = "seoul_";
/// The constructors' folders, each with whether its subfolders count.
pub const CONSTRUCTOR_ROOTS: [(&str, bool); 3] = [
    ("studio/build/Build", true),
    ("studio/build", false),
    ("studio/context", false),
];
/// A test folder: the build runs no test, so a test helper a closure reaches (build_mock_test.py) isn't the build's.
pub const TESTS_DIR: &str = "tests";
/// The show numerics' generator, beside SHOW_GENERATOR.
pub const NUMERICS_GENERATOR: &str = "docs/detail-notes/45-precomputed-shows/tools/generate_numerics.py";
/// Keys the build reads in any Kit table its data names: a Seoul row's `K:<table>.<entry>` finish key reads
/// `Kit[table].Finish` (FinishTable, studio/context/SeoulNames.luau; FINISH_TABLE, studio/context/seoul_rows_finish.py).
pub const ANY_TABLE_SECTIONS: [&str; 1] = ["Finish"];

/// The files of the three sets, sorted; Err with why when the numerics manifest can't be read.
pub fn build_files(tree: &Tree<'_>, reader: &mut Reader<'_, '_>) -> Result<Result<BTreeSet<String>, String>, Error> {
    let mut roots: BTreeSet<String> = tree
        .in_folder(SEOUL_GENERATOR_DIR, false)
        .into_iter()
        .filter(|f| basename(f).starts_with(SEOUL_GENERATOR_PREFIX) && f.ends_with(PY_EXT))
        .collect();
    for (folder, recursive) in CONSTRUCTOR_ROOTS {
        roots.extend(
            tree.in_folder(folder, recursive)
                .into_iter()
                .filter(|f| f.ends_with(LUAU_EXT)),
        );
    }
    let (mut files, _) = reader.closure(roots);
    files.insert(SHOW_GENERATOR.to_owned());
    files.insert(NUMERICS_GENERATOR.to_owned());
    match numerics_inputs(tree)? {
        Ok(inputs) => files.extend(
            inputs
                .into_iter()
                .flatten()
                .map(|input| input.split(NUMERICS_INPUT_PART).next().unwrap_or_default().to_owned()),
        ),
        Err(repr) => return Ok(Err(format!("the show data's inputs can't be read ({repr})"))),
    }
    Ok(Ok(files
        .into_iter()
        .filter(|f| !is_not_walked(f) && ends_with_any(f, &SCANNED_EXTS) && !f.split('/').any(|d| d == TESTS_DIR))
        .collect()))
}

/// The sections the build reads, each with the first file (in path order) that names it.
#[derive(Debug, Clone, Default)]
pub struct BuildReads {
    named: BTreeMap<String, String>,
    whole: Option<String>,
}

/// `A.B`, or `A` without a key.
fn section_name(block: &str, key: Option<&str>) -> String {
    key.map_or_else(|| block.to_owned(), |key| format!("{block}{SECTION_DOT}{key}"))
}

/// Kit's unique keys, each with its line's sections (None: no section holds it).
type UniqueKeys = BTreeMap<String, Option<BTreeSet<String>>>;

/// Kit's keys assigned at a line's start exactly once, each with the sections that line touches (None: it can't be
/// placed, so a reader of it reads what no section names).
fn unique_keys(p: &Patterns, kit_text: &str) -> UniqueKeys {
    let parsed = kitmap::parse(p, kit_text);
    let sections = KitSections::new(p, &parsed);
    let mut lines: BTreeMap<String, Vec<usize>> = BTreeMap::new();
    for i in 0..parsed.lines.len() {
        if let Some(key) = p.line_key.captures(&parsed.code(p, i)) {
            lines.entry(group(&key, 1).to_owned()).or_default().push(i);
        }
    }
    lines
        .into_iter()
        .filter(|(key, at)| at.len() == 1 && char_len(key) >= SHORTEST_KEY)
        .map(|(key, at)| (key, sections.at_line(at[0])))
        .collect()
}

impl BuildReads {
    /// Scans `files` (from [`build_files`]) against Kit's text.
    pub fn scan(tree: &Tree<'_>, p: &Patterns, files: &BTreeSet<String>, kit_text: &str) -> Result<Self, Error> {
        let blocks = block_names(p, kit_text);
        let keys = unique_keys(p, kit_text);
        let mut out = Self::default();
        for path in files {
            let text = tree.text(path);
            if path.ends_with(LUAU_EXT) {
                out.luau(p, path, &sub(&p.luau_comment, &text, ""))?;
            } else if path.ends_with(PY_EXT) || path.ends_with(SH_EXT) {
                let reads_text = p.py_reads_kit.is_match(&text);
                let code = sub(&p.hash_comment, &text, "");
                out.chains(&p.kit_section_read, path, &code);
                out.quoted(p, path, &code, &blocks, reads_text.then_some(&keys));
            }
        }
        Ok(out)
    }

    /// A Python or sh file's quoted names: a block name names the block; when the file reads Kit's text, a unique key
    /// names its line's sections, or all of Kit when no section holds that line.
    fn quoted(&mut self, p: &Patterns, path: &str, code: &str, blocks: &BTreeSet<String>, keys: Option<&UniqueKeys>) {
        for quoted in p.quoted_name.captures_iter(code) {
            let name = group(&quoted, 1);
            if blocks.contains(name) {
                self.name(name.to_owned(), path);
                continue;
            }
            match keys.and_then(|keys| keys.get(name)) {
                Some(Some(sections)) => sections.iter().for_each(|s| self.name(s.clone(), path)),
                Some(None) => {
                    let why = format!("{path}, which names {name}, a Kit key on a line no section holds");
                    self.whole.get_or_insert(why);
                }
                None => {}
            }
        }
    }

    fn name(&mut self, section: String, path: &str) {
        self.named.entry(section).or_insert_with(|| path.to_owned());
    }

    /// Each chain `chain` finds in `code`: group 1 the block, group 2 the key.
    fn chains(&mut self, chain: &Regex, path: &str, code: &str) {
        for m in chain.captures_iter(code) {
            let key = m.get(2).map(|k| k.as_str());
            self.name(section_name(group(&m, 1), key), path);
        }
    }

    fn luau(&mut self, p: &Patterns, path: &str, code: &str) -> Result<(), Error> {
        if reads_kit_whole(p, code) {
            self.whole.get_or_insert_with(|| path.to_owned());
        }
        self.chains(&p.kit_section_read, path, code);
        let aliases: BTreeSet<&str> = code
            .lines()
            .filter_map(|line| p.kit_alias.captures(line))
            .filter(|alias| group(alias, 2).is_empty())
            .filter_map(|alias| alias.get(1).map(|m| m.as_str()))
            .collect();
        for alias in aliases {
            let name = regex::escape(alias);
            let chain = compile(&format!(r"\b{name}\.([A-Za-z_]\w*)(?:\.([A-Za-z_]\w*))?")).map_err(Error::Pattern)?;
            self.chains(&chain, path, code);
            let index = compile(&format!(r#"\b{name}\s*\[[^"'\]]"#)).map_err(Error::Pattern)?;
            let iterate =
                compile(&format!(r"\b(?:in|pairs\(|ipairs\()\s*{name}\s*(?:\)|do\b)")).map_err(Error::Pattern)?;
            if index.is_match(code) || iterate.is_match(code) {
                self.whole.get_or_insert_with(|| path.to_owned());
            }
        }
        Ok(())
    }

    /// What in the build reads `section` (`A.B` or a whole block `A`), or None when nothing does.
    pub fn reader_of(&self, section: &str) -> Option<String> {
        if let Some(path) = &self.whole {
            return Some(format!("all of Kit in {path}"));
        }
        let found = |name: &String| self.named.get(name).map(|path| format!("Kit.{name} in {path}"));
        match section.split_once(SECTION_DOT) {
            Some((block, key)) => found(&section.to_owned())
                .or_else(|| found(&block.to_owned()))
                .or_else(|| {
                    ANY_TABLE_SECTIONS
                        .contains(&key)
                        .then(|| format!("any Kit table's {key} (ANY_TABLE_SECTIONS)"))
                }),
            None => {
                let prefix = format!("{section}{SECTION_DOT}");
                self.named
                    .iter()
                    .find(|(name, _)| name.as_str() == section || name.starts_with(&prefix))
                    .map(|(name, path)| format!("Kit.{name} in {path}"))
            }
        }
    }
}
