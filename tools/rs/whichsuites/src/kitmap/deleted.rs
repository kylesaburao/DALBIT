//! What a Kit diff's hunks delete, for docs/BUILDER.md "Heavy runs" item 3a: the names ([`deleted_keys`]), which put
//! a change under the deletion rule, and the Kit paths ([`deleted_paths`]), whose readers that rule keeps.

use std::collections::BTreeSet;

use super::parse::{code_of, is_comment_or_blank, line_keys, parse, write_key};
use super::paths::{Path, Paths};
use super::sections::SECTION_DOT;
use crate::patterns::Patterns;
use crate::py::re::group;

/// The names a side's lines in `range` define: their keys, `Kit.X.y =` targets and locals.
fn defined_names(p: &Patterns, lines: &[&str], (first, count): (usize, usize)) -> BTreeSet<String> {
    let start = first.saturating_sub(1).min(lines.len());
    let end = (start + count).min(lines.len());
    let mut names = BTreeSet::new();
    for line in &lines[start..end] {
        if is_comment_or_blank(line) {
            continue;
        }
        let code = code_of(p, line);
        names.extend(line_keys(p, &code));
        names.extend(write_key(p, &code));
        if let Some(local) = p.local_names.captures(&code) {
            names.extend(p.word.find_iter(group(&local, 1)).map(|m| m.as_str().to_owned()));
        }
        if let Some(function) = p.local_function.captures(&code) {
            names.insert(group(&function, 1).to_owned());
        }
    }
    names
}

/// The keys, sections and locals a hunk's old side defines and its new side doesn't, over every hunk; the hunks pair
/// by order, as `git diff -U0` gives them (`deleted_keys`).
pub fn deleted_keys(
    p: &Patterns,
    old_text: &str,
    new_text: &str,
    old: &[(usize, usize)],
    new: &[(usize, usize)],
) -> BTreeSet<String> {
    let old_lines: Vec<&str> = old_text.split('\n').collect();
    let new_lines: Vec<&str> = new_text.split('\n').collect();
    let mut gone = BTreeSet::new();
    for (index, &range) in old.iter().enumerate() {
        let kept = new
            .get(index)
            .map_or_else(BTreeSet::new, |&r| defined_names(p, &new_lines, r));
        gone.extend(defined_names(p, &old_lines, range).difference(&kept).cloned());
    }
    gone
}

/// The lines of `ranges` ([(1-based first line, count)]) in `lines` that hold code, 0-based.
fn code_lines<'r>(lines: &'r [&str], ranges: &'r [(usize, usize)]) -> impl Iterator<Item = usize> + 'r {
    ranges.iter().flat_map(move |&(first, count)| {
        let start = first.saturating_sub(1);
        (start..(start + count).min(lines.len())).filter(move |&i| !is_comment_or_blank(lines[i]))
    })
}

/// The Kit paths the old side's lines in `old` define ([`Paths::defined`]) that no line of the new text defines,
/// dotted (`Updraft.CourtBlock`): the new side's lines in `new`, and every other new line that holds a candidate's last
/// name. A path an unchanged line elsewhere defines without naming it (a Kit function a call runs) counts as deleted.
pub fn deleted_paths(
    p: &Patterns,
    old_text: &str,
    new_text: &str,
    old: &[(usize, usize)],
    new: &[(usize, usize)],
) -> BTreeSet<String> {
    let old_parsed = parse(p, old_text);
    let old_paths = Paths::new(p, &old_parsed);
    let mut candidates: BTreeSet<Path> = BTreeSet::new();
    for i in code_lines(&old_parsed.lines, old) {
        candidates.extend(old_paths.defined(i).into_iter().filter(|path| !path.is_empty()));
    }
    if candidates.is_empty() {
        return BTreeSet::new();
    }
    let new_parsed = parse(p, new_text);
    let new_paths = Paths::new(p, &new_parsed);
    let last_names: BTreeSet<&str> = candidates.iter().filter_map(|c| c.last()).map(String::as_str).collect();
    let mut kept: BTreeSet<Path> = code_lines(&new_parsed.lines, new)
        .flat_map(|i| new_paths.defined(i))
        .collect();
    for (i, line) in new_parsed.lines.iter().enumerate() {
        if last_names.iter().any(|name| line.contains(name)) {
            kept.extend(new_paths.defined(i));
        }
    }
    let dot = SECTION_DOT.to_string();
    candidates.difference(&kept).map(|path| path.join(&dot)).collect()
}
