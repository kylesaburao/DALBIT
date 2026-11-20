//! The parity cases (brief 62 order item 4): `--files` per recent code commit on main, a few base refs, hand cases
//! (some as edits made in the scratch worktree and undone after), and argparse's forms.

use regex::Regex;

use crate::consts::{BUNDLE_RUNNER, DOCS_PREFIX, DOCS_TOOLS, KIT_ENTRY, PALETTE_MODULE, RUST_CHECK};

/// An edit made in the scratch worktree before a case's runs and undone after.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Edit {
    /// The repo-relative path.
    pub path: String,
    /// The file's text during the case.
    pub text: String,
}

/// One parity case.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Case {
    /// Its name in the report.
    pub name: String,
    /// The arguments both tools get.
    pub args: Vec<String>,
    /// The edits in place while it runs.
    pub edits: Vec<Edit>,
    /// The hold file while it runs (None: no hold file).
    pub hold: Option<HoldFile>,
}

/// What sits at the hold file's path during a case.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum HoldFile {
    /// A file with this text.
    Text(String),
    /// A folder, which can't be read as a file.
    Folder,
}

impl Case {
    /// A case with these arguments and no edit or hold.
    pub fn plain(name: &str, args: &[&str]) -> Self {
        Self {
            name: name.to_owned(),
            args: args.iter().map(|a| (*a).to_owned()).collect(),
            edits: Vec::new(),
            hold: None,
        }
    }
}

/// The base-ref forms (case b): the default merge-base and three refs.
pub const BASE_REFS: [&str; 3] = ["HEAD~1", "HEAD~5", "HEAD~20"];
/// The base an edit case diffs against: the scratch worktree's own commit.
pub const EDIT_BASE: &str = "HEAD";
/// The files of the `--files` hand cases, each with its case name.
pub const FILES_CASES: [(&str, &[&str]); 6] = [
    ("kit with --files (no line ranges)", &[KIT_ENTRY]),
    ("tools/rs only with --files", &["tools/rs/Cargo.toml", RUST_CHECK]),
    (
        "a process script: its own test and the smoke run",
        &["tools/director/places.sh"],
    ),
    (
        "shared test infrastructure",
        &[BUNDLE_RUNNER, "studio/gates/machine_lock.py"],
    ),
    ("docs only with --files", &["docs/HANDOFF.md"]),
    ("tools/rs beside a Kit file", &["tools/rs/Cargo.toml", KIT_ENTRY]),
];
/// argparse's forms: help, errors, abbreviations, `=` and `--`.
pub const ARG_CASES: [(&str, &[&str]); 8] = [
    ("argparse -h", &["-h"]),
    ("argparse --files with no path", &["--files"]),
    ("argparse two positionals", &["HEAD~1", "HEAD~2"]),
    ("argparse unknown option", &["--bogus"]),
    ("argparse abbreviation", &["--fi", "studio/gates/hold.py"]),
    (
        "argparse = value and a base",
        &["--files=studio/build/Plan.luau", "HEAD~1"],
    ),
    ("argparse -- before a base", &["--", "HEAD~1"]),
    ("a ref git can't diff against", &["no-such-ref-for-parity"]),
];

/// A Kit line holding a top-level key of three or more characters and a number.
const KIT_KEY_LINE: &str = r"^\t[A-Za-z_]\w{2,} = [0-9][0-9.]*,\s*$";
/// A Kit line holding a nested key and a number.
const KIT_NESTED_KEY_LINE: &str = r"^\t\t[A-Za-z_]\w{2,} = [0-9][0-9.]*,\s*$";
/// A comment line inside a Kit block.
const KIT_COMMENT_LINE: &str = r"^\t+-- ";
/// A palette swatch line.
const PALETTE_SWATCH_LINE: &str = r"^\t[A-Za-z_]\w* = \{ M\.";
/// Kit's last statement.
const RETURN_KIT: &str = "return Kit";
/// What the unattributable case puts in its place.
const RETURN_KIT_WRAPPED: &str = "return (Kit)";
/// The number edit: appended after a key line's `= `.
const NUMBER_EDIT: &str = "1";
/// The comment edit.
const COMMENT_EDIT: &str = " (parity)";
/// A key line added after another.
const ADDED_KEY: &str = "\tParityProbe = 1,";
/// A whole block added before `return Kit`.
const ADDED_BLOCK: &str = "Kit.ParityProbe = {\n\tValue = 1,\n}\n";
/// Where a swatch's colour starts.
const RGB_OPEN: &str = "rgb(";
/// A Rust manifest's comment added in the tools/rs edit case.
const RUST_EDIT: &str = "# parity probe\n";
/// A docs line added in the docs edit case.
const DOCS_EDIT: &str = "\nparity probe\n";
/// The untracked file the new-file case adds.
pub const NEW_FILE: &str = "studio/parity_probe.luau";
/// Its text.
const NEW_FILE_TEXT: &str = "return 1\n";
/// The docs file the docs edit case changes.
const DOCS_FILE: &str = "docs/HANDOFF.md";
/// The Rust manifest the tools/rs edit case changes.
const RUST_MANIFEST: &str = "tools/rs/Cargo.toml";

/// Whether a commit's changed paths are docs only: every path under docs/ outside a tools folder, or a `.md`.
pub fn docs_only(paths: &[String]) -> bool {
    paths
        .iter()
        .all(|p| (p.starts_with(DOCS_PREFIX) && !p.contains(DOCS_TOOLS)) || p.ends_with(".md"))
}

/// The first line index matching `pattern`.
fn first_line(lines: &[&str], pattern: &str) -> Option<usize> {
    let re = Regex::new(pattern).ok()?;
    lines.iter().position(|l| re.is_match(l))
}

/// `text` with line `at` replaced by `with` (None: removed), or with `insert` placed after it.
fn rewrite(text: &str, at: usize, with: Option<&str>, insert: Option<&str>) -> String {
    let mut lines: Vec<&str> = text.split('\n').collect();
    if let Some(added) = insert {
        lines.insert(at + 1, added);
    } else if let Some(with) = with {
        lines[at] = with;
    } else {
        lines.remove(at);
    }
    lines.join("\n")
}

fn edit_case(name: &str, path: &str, text: Option<String>) -> Option<Case> {
    edit_case_with(name, &[EDIT_BASE], path, text)
}

fn edit_case_with(name: &str, args: &[&str], path: &str, text: Option<String>) -> Option<Case> {
    Some(Case {
        name: name.to_owned(),
        args: args.iter().map(|a| (*a).to_owned()).collect(),
        edits: vec![Edit {
            path: path.to_owned(),
            text: text?,
        }],
        hold: None,
    })
}

/// The edit cases on Kit, Kit.Palette, tools/rs, docs and a new file, from the files' current texts.
pub fn edit_cases(kit: &str, palette: &str, rust_manifest: &str, docs: &str) -> Vec<Case> {
    let lines: Vec<&str> = kit.split('\n').collect();
    let key = first_line(&lines, KIT_KEY_LINE);
    let key_edit = |at: usize| lines[at].replacen("= ", &format!("= {NUMBER_EDIT}"), 1);
    let nested = first_line(&lines, KIT_NESTED_KEY_LINE);
    let comment = first_line(&lines, KIT_COMMENT_LINE);
    let ret = lines.iter().rposition(|l| *l == RETURN_KIT);
    let palette_lines: Vec<&str> = palette.split('\n').collect();
    let swatch = first_line(&palette_lines, PALETTE_SWATCH_LINE);
    let cases: Vec<Option<Case>> = vec![
        edit_case(
            "kit key edit",
            KIT_ENTRY,
            key.map(|at| rewrite(kit, at, Some(&key_edit(at)), None)),
        ),
        edit_case(
            "kit nested key edit",
            KIT_ENTRY,
            nested.map(|at| {
                rewrite(
                    kit,
                    at,
                    Some(&lines[at].replacen("= ", &format!("= {NUMBER_EDIT}"), 1)),
                    None,
                )
            }),
        ),
        edit_case(
            "kit comment-only edit",
            KIT_ENTRY,
            comment.map(|at| rewrite(kit, at, Some(&format!("{}{COMMENT_EDIT}", lines[at])), None)),
        ),
        edit_case(
            "kit unattributable hunk",
            KIT_ENTRY,
            ret.map(|at| rewrite(kit, at, Some(RETURN_KIT_WRAPPED), None)),
        ),
        edit_case(
            "kit key added",
            KIT_ENTRY,
            key.map(|at| rewrite(kit, at, None, Some(ADDED_KEY))),
        ),
        edit_case("kit key deleted", KIT_ENTRY, key.map(|at| rewrite(kit, at, None, None))),
        edit_case(
            "kit block added",
            KIT_ENTRY,
            ret.map(|at| rewrite(kit, at, Some(&format!("{ADDED_BLOCK}\n{RETURN_KIT}")), None)),
        ),
        edit_case(
            "palette swatch edit",
            PALETTE_MODULE,
            swatch.map(|at| {
                let edited = palette_lines[at].replacen(RGB_OPEN, &format!("{RGB_OPEN}{NUMBER_EDIT}"), 1);
                rewrite(palette, at, Some(&edited), None)
            }),
        ),
        edit_case(
            "tools/rs only edit",
            RUST_MANIFEST,
            Some(format!("{rust_manifest}{RUST_EDIT}")),
        ),
        edit_case_with(
            "docs only edit (default base)",
            &[],
            DOCS_FILE,
            Some(format!("{docs}{DOCS_EDIT}")),
        ),
        edit_case("an untracked new file", NEW_FILE, Some(NEW_FILE_TEXT.to_owned())),
    ];
    cases.into_iter().flatten().collect()
}

/// The `--files` and argparse hand cases, and the base-ref cases.
pub fn fixed_cases() -> Vec<Case> {
    let mut cases = vec![Case::plain("default base (merge-base)", &[])];
    cases.extend(BASE_REFS.iter().map(|r| Case::plain(&format!("base {r}"), &[r])));
    for (name, files) in FILES_CASES {
        let mut args = vec!["--files"];
        args.extend(files);
        cases.push(Case::plain(name, &args));
    }
    cases.extend(ARG_CASES.iter().map(|(name, args)| Case::plain(name, args)));
    cases
}

/// A case per commit: `--files` with the commit's changed paths.
pub fn commit_case(sha: &str, paths: &[String]) -> Case {
    let mut args = vec!["--files".to_owned()];
    args.extend(paths.iter().cloned());
    Case {
        name: format!("commit {}", &sha[..sha.len().min(10)]),
        args,
        edits: Vec::new(),
        hold: None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn docs_only_counts_docs_and_markdown_but_not_docs_tools() {
        assert!(docs_only(&["docs/a.md".to_owned(), "CLAUDE.md".to_owned()]));
        assert!(!docs_only(&["docs/x/tools/gen.py".to_owned()]));
        assert!(!docs_only(&["studio/a.luau".to_owned()]));
    }

    #[test]
    fn edit_cases_find_their_lines() {
        let kit =
            "local Kit = {}\nKit.A = {\n\t-- note\n\tValue = 1,\n\tInner = {\n\t\tDeep = 2,\n\t},\n}\nreturn Kit\n";
        let palette = "local Palette = {\n\tStone = { M.Limestone, rgb(1, 2, 3) },\n}\n";
        let cases = edit_cases(kit, palette, "[workspace]\n", "# docs\n");
        let names: Vec<&str> = cases.iter().map(|c| c.name.as_str()).collect();
        assert_eq!(names.len(), 11, "{names:?}");
        assert!(cases[0].edits[0].text.contains("\tValue = 11,"));
        assert!(cases[3].edits[0].text.contains("return (Kit)"));
        assert!(cases[7].edits[0].text.contains("rgb(11, 2, 3)"));
        assert!(cases[9].args.is_empty());
    }
}
