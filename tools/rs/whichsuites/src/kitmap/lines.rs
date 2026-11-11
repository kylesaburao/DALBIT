//! Kit's lines read one at a time, for [`super::paths`]: a line's top-level assignment ([`assignment`]), its value
//! after a write ([`after_write`]), a `local` list's parts ([`split_list`]) and the keys a line names with the tables it
//! leaves open ([`line_keys_open`]).

use super::paths::Path;
use crate::patterns::Patterns;
use crate::py::re::group;

/// What separates a chain's names.
const DOT: char = '.';
/// What separates a `local` list's names and values.
const LIST_COMMA: char = ',';
/// The brackets a value list's top-level comma can't sit inside.
const OPENERS: [char; 3] = ['(', '{', '['];
/// Their closers.
const CLOSERS: [char; 3] = [')', '}', ']'];
/// An assignment's sign.
const EQUALS: char = '=';
/// A key's sign in `key_or_brace` (a comparison's is longer).
const KEY_SIGN: &str = "=";
/// The characters before an `=` that make it a comparison.
const NOT_ASSIGNING: [char; 4] = ['=', '~', '<', '>'];
/// A compound assignment's operators, before its `=`.
const COMPOUND_OPS: [char; 4] = ['+', '-', '*', '/'];
/// A table's opener on a line.
const TABLE_OPEN: &str = "{";
/// A table's closer on a line.
const TABLE_CLOSE: &str = "}";

/// `text` split on its top-level commas, each part trimmed.
pub fn split_list(text: &str) -> Vec<&str> {
    let mut parts = Vec::new();
    let (mut depth, mut start) = (0usize, 0usize);
    for (at, c) in text.char_indices() {
        if OPENERS.contains(&c) {
            depth += 1;
        } else if CLOSERS.contains(&c) {
            depth = depth.saturating_sub(1);
        } else if c == LIST_COMMA && depth == 0 {
            parts.push(text[start..at].trim());
            start = at + c.len_utf8();
        }
    }
    parts.push(text[start..].trim());
    parts
}

/// A line's top-level assignment: the targets left of its `=` (a compound `+=` included) and the byte its value starts
/// at; None when it assigns nothing (a call, a loop's head, a comparison).
pub fn assignment(code: &str) -> Option<(Vec<&str>, usize)> {
    let mut depth = 0usize;
    let mut previous = ' ';
    let mut chars = code.char_indices().peekable();
    while let Some((at, c)) = chars.next() {
        let next = chars.peek().map(|(_, n)| *n);
        if OPENERS.contains(&c) {
            depth += 1;
        } else if CLOSERS.contains(&c) {
            depth = depth.saturating_sub(1);
        } else if c == EQUALS && depth == 0 && next != Some(EQUALS) && !NOT_ASSIGNING.contains(&previous) {
            let lhs = code[..at].trim_end().trim_end_matches(&COMPOUND_OPS[..]);
            return Some((split_list(lhs), at + c.len_utf8()));
        } else if c == EQUALS && next == Some(EQUALS) {
            return None;
        }
        previous = c;
    }
    None
}

/// `code` after its assignment's `=` when it writes to a dotted target (`Kit.A.B =`, `K.Dawn =`), so the target
/// isn't a key; else the whole line.
pub fn after_write(code: &str) -> &str {
    match assignment(code) {
        Some((targets, value)) if targets.iter().any(|t| t.contains(DOT)) => &code[value..],
        _ => code,
    }
}

/// Each key path a line's code names, relative to the line's start, and the keys of the tables it leaves open.
pub fn line_keys_open(p: &Patterns, code: &str) -> (Vec<Path>, Path) {
    let mut found = Vec::new();
    let mut open: Vec<Option<String>> = Vec::new();
    let mut last: Option<String> = None;
    for m in p.key_or_brace.captures_iter(code) {
        let whole = group(&m, 0);
        if m.get(2).is_some_and(|sign| sign.as_str() != KEY_SIGN) {
            continue;
        }
        if let Some(key) = m.get(1) {
            let mut path: Path = open.iter().flatten().cloned().collect();
            path.push(key.as_str().to_owned());
            found.push(path);
            last = Some(key.as_str().to_owned());
        } else if whole == TABLE_OPEN {
            open.push(last.take());
        } else if whole == TABLE_CLOSE {
            open.pop();
            last = None;
        }
    }
    (found, open.into_iter().flatten().collect())
}
