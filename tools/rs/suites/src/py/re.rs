//! Python `re` patterns on the `regex` crate. Both engines take the leftmost match and prefer alternatives and
//! quantifiers in the same order, so a pattern without lookaround matches the same text. What differs is handled here:
//! - `\s` and `\S`: Python's whitespace is `str.isspace`, which also holds U+001C to U+001F; [`compile`] widens them;
//! - a negative lookbehind, which `regex` lacks: [`find_all_not_after`] tries each start the way Python does;
//! - `re.sub` with a literal replacement: [`sub`] and [`sub_first`] never expand `$`.

use regex::{Captures, Match, NoExpand, Regex};

/// Python's `\s` as a `regex` class.
const PY_SPACE: &str = r"[\s\x1C-\x1F]";
/// Python's `\S` as a `regex` class.
const PY_NOT_SPACE: &str = r"[^\s\x1C-\x1F]";

/// Compiles a Python pattern, `\s` and `\S` widened to Python's whitespace.
pub fn compile(pattern: &str) -> Result<Regex, regex::Error> {
    let mut out = String::with_capacity(pattern.len());
    let mut chars = pattern.chars();
    while let Some(c) = chars.next() {
        if c != '\\' {
            out.push(c);
            continue;
        }
        match chars.next() {
            Some('s') => out.push_str(PY_SPACE),
            Some('S') => out.push_str(PY_NOT_SPACE),
            Some(next) => {
                out.push(c);
                out.push(next);
            }
            None => out.push(c),
        }
    }
    Regex::new(&out)
}

/// Whether a character is in Python's `\w` (a letter, digit or `_`).
pub fn is_word(c: char) -> bool {
    c.is_alphanumeric() || c == '_'
}

/// The character before byte `at`.
fn before(text: &str, at: usize) -> Option<char> {
    text[..at].chars().next_back()
}

/// The byte after the character starting at `at` (the text's end when `at` is its end).
fn after_char(text: &str, at: usize) -> usize {
    text[at..].chars().next().map_or(at + 1, |c| at + c.len_utf8())
}

/// `finditer` of `(?<![...])pattern`, where `not_after` says which preceding characters the lookbehind rejects: a
/// rejected start is retried one character later, so a match may start inside a rejected one.
pub fn find_all_not_after<'t>(re: &Regex, text: &'t str, not_after: impl Fn(char) -> bool) -> Vec<Match<'t>> {
    let mut found = Vec::new();
    let mut at = 0;
    while at <= text.len() {
        let Some(m) = re.find_at(text, at) else {
            break;
        };
        if before(text, m.start()).is_some_and(&not_after) {
            at = after_char(text, m.start());
            continue;
        }
        at = if m.end() == m.start() {
            after_char(text, m.end())
        } else {
            m.end()
        };
        found.push(m);
    }
    found
}

/// `pattern.sub(replacement, text)` with a literal replacement.
pub fn sub(re: &Regex, text: &str, replacement: &str) -> String {
    re.replace_all(text, NoExpand(replacement)).into_owned()
}

/// `pattern.sub(replacement, text, count=1)` with a literal replacement.
pub fn sub_first(re: &Regex, text: &str, replacement: &str) -> String {
    re.replacen(text, 1, NoExpand(replacement)).into_owned()
}

/// Group `n`'s text, or "" when it didn't take part (Python's `findall` gives "" for such a group).
pub fn group<'t>(caps: &Captures<'t>, n: usize) -> &'t str {
    caps.get(n).map_or("", |m| m.as_str())
}

/// `findall` of a pattern with one group: each match's group 1.
pub fn findall1<'t>(re: &Regex, text: &'t str) -> Vec<&'t str> {
    re.captures_iter(text).map(|c| group(&c, 1)).collect()
}

/// `findall` of a pattern with no group: each match's text.
pub fn findall0<'t>(re: &Regex, text: &'t str) -> Vec<&'t str> {
    re.find_iter(text).map(|m| m.as_str()).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lookbehind_retries_inside_a_rejected_match() {
        let re = compile(r"studio/[\w./$*{}+-]*").unwrap();
        let reject = |c: char| is_word(c) || "/.-".contains(c);
        let found: Vec<&str> = find_all_not_after(&re, "xstudio/a$studio/b studio/c", reject)
            .iter()
            .map(|m| m.as_str())
            .collect();
        assert_eq!(found, ["studio/b", "studio/c"]);
    }

    #[test]
    fn space_classes_widen() {
        let re = compile(r"^\s+[^\s]$").unwrap();
        assert!(re.is_match("\x1f x"));
    }
}
