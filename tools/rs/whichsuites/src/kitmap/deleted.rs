//! What a Kit diff's hunks delete ([`deleted_keys`]), for docs/BUILDER.md "Heavy runs" item 3a: a deleted key, section
//! or local keeps every Kit reader.

use std::collections::BTreeSet;

use super::parse::{code_of, is_comment_or_blank, line_keys, write_key};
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
