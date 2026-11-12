//! The part of a `Cargo.toml` the code-hash closure ([`crate::code_closure_of`]) reads: the dependencies under
//! `[dependencies]`, `[target.<cfg>.dependencies]` and their `[...dependencies.<name>]` tables, each with its `path`
//! and whether it inherits from the workspace; a workspace root's `[workspace.dependencies]` the same way. Dev- and
//! build-dependencies, and every other section, are skipped.
//!
//! It reads the TOML Cargo manifests are written in: line comments, inline tables on one line, dotted keys, arrays over
//! several lines and one-line strings. Anything it can't read with certainty (a multi-line string, a string or array
//! left open, a dependency's quoted name, an escape in a path, an inline table that doesn't close on its line) is a
//! [`CacheError::Manifest`], never a guess, so a path dependency can't be missed silently.

use std::path::Path;

use crate::error::CacheError;

/// The section holding a crate's own dependencies.
const DEPENDENCIES: &str = "dependencies";
/// The prefix of a platform-specific section (`[target.'cfg(unix)'.dependencies]`).
const TARGET_PREFIX: &str = "target.";
/// The section of a workspace root's shared dependencies.
const WORKSPACE_DEPENDENCIES: &str = "workspace.dependencies";
/// The header that marks a workspace root.
const WORKSPACE: &str = "workspace";
/// A dependency's key naming its folder.
const PATH_KEY: &str = "path";
/// A dependency's key that inherits it from the workspace root.
const WORKSPACE_KEY: &str = "workspace";
/// TOML's true.
const TRUE: &str = "true";
/// Starts a line comment.
const COMMENT: char = '#';
/// A basic string's quote.
const BASIC_QUOTE: char = '"';
/// A literal string's quote.
const LITERAL_QUOTE: char = '\'';
/// The escape a basic string may hold.
const ESCAPE: char = '\\';
/// Multi-line strings' quotes.
const MULTI_LINE_QUOTES: [&str; 2] = ["\"\"\"", "'''"];

/// One dependency a followed section names.
#[derive(Debug, Default)]
pub struct Dep {
    /// Its key.
    pub name: String,
    /// Its `path`, relative to the manifest's folder.
    pub path: Option<String>,
    /// Whether it is `workspace = true`.
    pub workspace: bool,
}

/// What [`parse`] read.
#[derive(Debug, Default)]
pub struct Manifest {
    /// Whether it has a `[workspace]` table.
    pub is_workspace: bool,
    /// Its own dependencies (`[dependencies]` and every `[target.<cfg>.dependencies]`).
    pub deps: Vec<Dep>,
    /// Its `[workspace.dependencies]`.
    pub workspace_deps: Vec<Dep>,
}

/// Which list a line adds to.
#[derive(Clone, Copy, PartialEq, Eq)]
enum List {
    Deps,
    WorkspaceDeps,
}

/// The section a line is in.
#[derive(Clone, Copy)]
enum Section {
    /// A dependency list: each line is one dependency (or a dotted key of one).
    List(List),
    /// One dependency's own table: its keys.
    Table(List, usize),
    /// Skipped.
    Other,
}

/// Reads `text`, the manifest at `path` (named in errors only).
pub fn parse(path: &Path, text: &str) -> Result<Manifest, CacheError> {
    let mut manifest = Manifest::default();
    let mut section = Section::Other;
    let mut open_brackets = 0usize;
    for (index, raw) in text.lines().enumerate() {
        let fail = |reason| CacheError::manifest(path, Some(index + 1), reason);
        if MULTI_LINE_QUOTES.iter().any(|q| raw.contains(q)) {
            return Err(fail("a multi-line string"));
        }
        let line = strip_comment(raw).ok_or_else(|| fail("an unclosed string"))?.trim();
        if open_brackets > 0 {
            open_brackets = brackets_after(open_brackets, line).ok_or_else(|| fail("unbalanced brackets"))?;
            continue;
        }
        if line.is_empty() {
            continue;
        }
        if line.starts_with('[') {
            section = header(line, &mut manifest).ok_or_else(|| fail("a table header it can't read"))?;
            continue;
        }
        let (key, value) = line
            .split_once('=')
            .ok_or_else(|| fail("a line that is not key = value"))?;
        let (key, value) = (key.trim(), value.trim());
        open_brackets = brackets_after(0, value).ok_or_else(|| fail("unbalanced brackets"))?;
        match section {
            Section::Other => {}
            Section::List(list) => list_line(list_of(&mut manifest, list), key, value).map_err(fail)?,
            Section::Table(list, at) => {
                if let Some(dep) = list_of(&mut manifest, list).get_mut(at) {
                    field(dep, key, value).map_err(fail)?;
                }
            }
        }
    }
    if open_brackets > 0 {
        return Err(CacheError::manifest(path, None, "an array left open"));
    }
    Ok(manifest)
}

/// The list `list` names.
fn list_of(manifest: &mut Manifest, list: List) -> &mut Vec<Dep> {
    match list {
        List::Deps => &mut manifest.deps,
        List::WorkspaceDeps => &mut manifest.workspace_deps,
    }
}

/// The section a header starts (an array of tables, `[[bin]]`, is skipped); `None` if it can't be read.
fn header(line: &str, manifest: &mut Manifest) -> Option<Section> {
    if line.starts_with("[[") {
        return line.ends_with("]]").then_some(Section::Other);
    }
    let name = line.strip_prefix('[')?.strip_suffix(']')?.trim();
    if name == WORKSPACE {
        manifest.is_workspace = true;
    }
    let (list, rest) = if let Some(rest) = name.strip_prefix(WORKSPACE_DEPENDENCIES) {
        (List::WorkspaceDeps, rest)
    } else if let Some(rest) = name.strip_prefix(DEPENDENCIES) {
        (List::Deps, rest)
    } else if let Some(at) = name.strip_prefix(TARGET_PREFIX).and_then(|_| target_deps_end(name)) {
        (List::Deps, &name[at..])
    } else {
        return Some(Section::Other);
    };
    if rest.is_empty() {
        return Some(Section::List(list));
    }
    let Some(dep) = rest.strip_prefix('.') else {
        return Some(Section::Other);
    };
    let deps = list_of(manifest, list);
    deps.push(Dep {
        name: dep.trim().to_owned(),
        ..Dep::default()
    });
    Some(Section::Table(list, deps.len() - 1))
}

/// Where `[target.<cfg>.dependencies...]`'s part after `dependencies` starts, if `name` is one.
fn target_deps_end(name: &str) -> Option<usize> {
    let marker = format!(".{DEPENDENCIES}");
    name.match_indices(&marker)
        .map(|(at, _)| at + marker.len())
        .find(|&end| name[end..].is_empty() || name[end..].starts_with('.'))
}

/// Adds a dependency list's line: `name = ...` or a dotted `name.key = ...`.
fn list_line(deps: &mut Vec<Dep>, key: &str, value: &str) -> Result<(), &'static str> {
    if key.starts_with(BASIC_QUOTE) || key.starts_with(LITERAL_QUOTE) {
        return Err("a quoted dependency name");
    }
    let (name, sub) = match key.split_once('.') {
        Some((name, sub)) => (name.trim(), Some(sub.trim())),
        None => (key, None),
    };
    let at = match deps.iter().position(|d| d.name == name) {
        Some(at) => at,
        None => {
            deps.push(Dep {
                name: name.to_owned(),
                ..Dep::default()
            });
            deps.len() - 1
        }
    };
    let Some(dep) = deps.get_mut(at) else {
        return Err("a dependency it lost");
    };
    match sub {
        Some(sub) => field(dep, sub, value),
        None if value.starts_with('{') => {
            let inner = value
                .strip_prefix('{')
                .and_then(|v| v.strip_suffix('}'))
                .ok_or("an inline table that doesn't close on its line")?;
            for item in split_top(inner).ok_or("an unclosed string")? {
                if let Some((k, v)) = item.split_once('=') {
                    field(dep, k.trim(), v.trim())?;
                }
            }
            Ok(())
        }
        None => Ok(()),
    }
}

/// Reads one of a dependency's keys: `path` and `workspace`; others are skipped.
fn field(dep: &mut Dep, key: &str, value: &str) -> Result<(), &'static str> {
    match key {
        PATH_KEY => dep.path = Some(string(value)?),
        WORKSPACE_KEY => dep.workspace = value == TRUE,
        _ => {}
    }
    Ok(())
}

/// A one-line TOML string's contents; an escape is refused rather than decoded.
fn string(value: &str) -> Result<String, &'static str> {
    let inner = value
        .strip_prefix(BASIC_QUOTE)
        .and_then(|v| v.strip_suffix(BASIC_QUOTE))
        .or_else(|| {
            value
                .strip_prefix(LITERAL_QUOTE)
                .and_then(|v| v.strip_suffix(LITERAL_QUOTE))
        })
        .ok_or("a path that is not a string")?;
    if inner.contains(ESCAPE) {
        return Err("an escape in a path");
    }
    Ok(inner.to_owned())
}

/// The characters of `line` outside its strings, with their byte offsets (a basic string's escapes skipped), up to
/// and with a comment's start, where the scan ends; `None` when a string is left open before it.
fn outside_strings(line: &str) -> Option<Vec<(usize, char)>> {
    let mut out = Vec::new();
    let mut quote: Option<char> = None;
    let mut escaped = false;
    for (at, c) in line.char_indices() {
        match quote {
            Some(BASIC_QUOTE) if escaped => escaped = false,
            Some(BASIC_QUOTE) if c == ESCAPE => escaped = true,
            Some(q) if c == q => quote = None,
            Some(_) => {}
            None if c == BASIC_QUOTE || c == LITERAL_QUOTE => quote = Some(c),
            None => {
                out.push((at, c));
                if c == COMMENT {
                    break;
                }
            }
        }
    }
    quote.is_none().then_some(out)
}

/// `line` up to a comment outside strings; `None` when a string is left open.
fn strip_comment(line: &str) -> Option<&str> {
    let outside = outside_strings(line)?;
    Some(match outside.iter().find(|&&(_, c)| c == COMMENT) {
        Some(&(at, _)) => &line[..at],
        None => line,
    })
}

/// The open `[` count after `line` (comment-free), starting from `open`, counting outside strings; `None` if it goes
/// below zero or a string is left open.
fn brackets_after(open: usize, line: &str) -> Option<usize> {
    let mut open = open;
    for (_, c) in outside_strings(line)? {
        match c {
            '[' => open += 1,
            ']' => open = open.checked_sub(1)?,
            _ => {}
        }
    }
    Some(open)
}

/// `text` split at the commas outside strings, brackets and braces; `None` when a string is left open.
fn split_top(text: &str) -> Option<Vec<&str>> {
    let mut parts = Vec::new();
    let (mut depth, mut start) = (0usize, 0usize);
    for (at, c) in outside_strings(text)? {
        match c {
            '[' | '{' => depth += 1,
            ']' | '}' => depth = depth.saturating_sub(1),
            ',' if depth == 0 => {
                parts.push(&text[start..at]);
                start = at + c.len_utf8();
            }
            _ => {}
        }
    }
    parts.push(&text[start..]);
    Some(parts)
}
