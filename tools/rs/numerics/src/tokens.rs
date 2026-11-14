//! kit_reads.py `_tokens`: Kit's source as tokens with comments and whitespace gone, each with whether it starts a line;
//! [`pieces`] is the same matching with every match kept, comments and whitespace as pieces of their own.
//!
//! A hand port of kit_reads.py's `_TOKEN` pattern (the `regex` crate has no backreferences), tried in its order at each
//! position, each alternative falling through as the pattern's does when it can't match:
//! 1. a long comment `--[=*[ ... ]=*]` (same level), else 2. a line comment `--...`;
//! 3. a long string `[=*[ ... ]=*]`;
//! 4. a quoted string (`"`, `'` or `` ` ``, a backslash taking the next character), unterminated ones falling through;
//! 5. a name `[A-Za-z_][A-Za-z0-9_]*`;
//! 6. a number: `0x` with hex digits, digits with an optional `.` and exponent, or `.` then digits;
//! 7. whitespace (Python's `\s`);
//! 8. a symbol: `...`, `..`, `==`, `~=`, `<=`, `>=`, `->`, `::`, an operator then `=`, `//=`, `//`, else one character.

use crate::py::is_space;

/// The comment opener.
const COMMENT: &str = "--";
/// A long bracket's level mark and brackets.
const LEVEL: char = '=';
const OPEN: char = '[';
const CLOSE: char = ']';
/// The quotes a string opens with, and its escape.
const QUOTES: [char; 3] = ['"', '\'', '`'];
const ESCAPE: char = '\\';
/// The line end that sets a column's start.
const NEWLINE: char = '\n';
/// The symbols longer than one character, in the pattern's order before `[+\-*/%^.]=`.
const LONG_SYMBOLS: [&str; 8] = ["...", "..", "==", "~=", "<=", ">=", "->", "::"];
/// The operators an `=` may follow as one symbol (`[+\-*/%^.]=`).
const ASSIGN_OPERATORS: [char; 7] = ['+', '-', '*', '/', '%', '^', '.'];
/// The symbols after those, in order.
const FLOOR_SYMBOLS: [&str; 2] = ["//=", "//"];
/// A number's hex prefix, its exponent marks and signs.
const HEX_PREFIXES: [&str; 2] = ["0x", "0X"];
const EXPONENTS: [char; 2] = ['e', 'E'];
const SIGNS: [char; 2] = ['+', '-'];
const DIGIT_SEPARATOR: char = '_';
const POINT: char = '.';

/// A token: its text and whether it starts at a line's first column.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Token<'a> {
    pub text: &'a str,
    pub line_start: bool,
}

/// What one match is.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    Comment,
    Space,
    Kept,
}

/// One match of the pattern: its byte span in the text, its kind and whether it starts at a line's first column.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Piece {
    pub start: usize,
    pub end: usize,
    pub kind: Kind,
    pub line_start: bool,
}

/// Every match of `text` in order, each character in exactly one piece (comments and whitespace included).
pub fn pieces(text: &str) -> impl Iterator<Item = Piece> + '_ {
    let mut at = 0;
    let mut line_start = 0;
    std::iter::from_fn(move || {
        if at >= text.len() {
            return None;
        }
        let (end, kind) = next(text, at);
        let piece = Piece {
            start: at,
            end,
            kind,
            line_start: at == line_start,
        };
        if let Some(newline) = text[at..end].rfind(NEWLINE) {
            line_start = at + newline + 1;
        }
        at = end;
        Some(piece)
    })
}

/// The tokens of `text`, comments and whitespace dropped.
#[must_use]
pub fn tokens(text: &str) -> Vec<Token<'_>> {
    pieces(text)
        .filter(|piece| piece.kind == Kind::Kept)
        .map(|piece| Token {
            text: &text[piece.start..piece.end],
            line_start: piece.line_start,
        })
        .collect()
}

/// The end and kind of the match at `at` (never empty: every character is whitespace or a symbol).
fn next(text: &str, at: usize) -> (usize, Kind) {
    let rest = &text[at..];
    if let Some(after) = rest.strip_prefix(COMMENT) {
        if let Some(len) = long_bracket(after) {
            return (at + COMMENT.len() + len, Kind::Comment);
        }
        let len = after.find(NEWLINE).unwrap_or(after.len());
        return (at + COMMENT.len() + len, Kind::Comment);
    }
    if let Some(len) = long_bracket(rest)
        .or_else(|| quoted(rest))
        .or_else(|| name(rest))
        .or_else(|| number(rest))
    {
        return (at + len, Kind::Kept);
    }
    let space: usize = rest.chars().take_while(|c| is_space(*c)).map(char::len_utf8).sum();
    if space > 0 {
        return (at + space, Kind::Space);
    }
    (at + symbol(rest), Kind::Kept)
}

/// The length of a long bracket `[=*[ ... ]=*]` at the start of `text`, closed at the first close of its level.
fn long_bracket(text: &str) -> Option<usize> {
    let body = text.strip_prefix(OPEN)?;
    let level = body.chars().take_while(|c| *c == LEVEL).count();
    let body = body[level..].strip_prefix(OPEN)?;
    let close = format!("{CLOSE}{}{CLOSE}", String::from(LEVEL).repeat(level));
    let end = body.find(&close)?;
    Some(OPEN.len_utf8() * 2 + level + end + close.len())
}

/// The length of a terminated quoted string at the start of `text`.
fn quoted(text: &str) -> Option<usize> {
    let quote = text.chars().next().filter(|c| QUOTES.contains(c))?;
    let mut chars = text.char_indices().skip(1);
    while let Some((i, c)) = chars.next() {
        if c == ESCAPE {
            chars.next()?;
        } else if c == quote {
            return Some(i + c.len_utf8());
        }
    }
    None
}

/// The length of a name at the start of `text`.
fn name(text: &str) -> Option<usize> {
    let first = text.chars().next()?;
    if !(first.is_ascii_alphabetic() || first == DIGIT_SEPARATOR) {
        return None;
    }
    Some(
        text.chars()
            .take_while(|c| c.is_ascii_alphanumeric() || *c == DIGIT_SEPARATOR)
            .count(),
    )
}

/// How many characters at the start of `text` are in `set`.
fn run(text: &str, set: impl Fn(char) -> bool) -> usize {
    text.chars().take_while(|c| set(*c)).count()
}

fn is_digit_run(c: char) -> bool {
    c.is_ascii_digit() || c == DIGIT_SEPARATOR
}

/// The length of an exponent `[eE][+-]?[0-9]+` at the start of `text`, or 0.
fn exponent(text: &str) -> usize {
    let Some(rest) = text.strip_prefix(EXPONENTS) else {
        return 0;
    };
    let sign = usize::from(rest.starts_with(SIGNS));
    let digits = run(&rest[sign..], |c| c.is_ascii_digit());
    if digits == 0 { 0 } else { 1 + sign + digits }
}

/// The length of a number at the start of `text`.
fn number(text: &str) -> Option<usize> {
    for prefix in HEX_PREFIXES {
        if let Some(rest) = text.strip_prefix(prefix) {
            let digits = run(rest, |c| c.is_ascii_hexdigit() || c == DIGIT_SEPARATOR);
            if digits > 0 {
                return Some(prefix.len() + digits);
            }
        }
    }
    let first = text.chars().next()?;
    if first.is_ascii_digit() {
        let mut len = 1 + run(&text[1..], is_digit_run);
        if text[len..].starts_with(POINT) {
            len += 1;
        }
        len += run(&text[len..], is_digit_run);
        return Some(len + exponent(&text[len..]));
    }
    let rest = text.strip_prefix(POINT)?;
    if !rest.starts_with(|c: char| c.is_ascii_digit()) {
        return None;
    }
    let len = 2 + run(&rest[1..], is_digit_run);
    Some(len + exponent(&text[len..]))
}

/// The length of the symbol at the start of `text` (it holds a non-space character there).
fn symbol(text: &str) -> usize {
    if let Some(long) = LONG_SYMBOLS.iter().find(|s| text.starts_with(*s)) {
        return long.len();
    }
    let mut chars = text.chars();
    let first = chars.next();
    if first.is_some_and(|c| ASSIGN_OPERATORS.contains(&c)) && chars.next() == Some(LEVEL) {
        return 2;
    }
    if let Some(floor) = FLOOR_SYMBOLS.iter().find(|s| text.starts_with(*s)) {
        return floor.len();
    }
    first.map_or(1, char::len_utf8)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn texts(text: &str) -> Vec<(&str, bool)> {
        tokens(text).into_iter().map(|t| (t.text, t.line_start)).collect()
    }

    /// Expected tokens from kit_reads.py `_tokens` on the same texts (column 0 shown as true).
    #[test]
    fn tokens_match_the_python_pattern() {
        assert_eq!(
            texts("local a = 1..2 --[==[ x ]] ]==] b\n--c\nKit.x = 0x1F + 0x + .5e3 + 3e"),
            [
                ("local", true),
                ("a", false),
                ("=", false),
                ("1.", false),
                (".2", false),
                ("b", false),
                ("Kit", true),
                (".", false),
                ("x", false),
                ("=", false),
                ("0x1F", false),
                ("+", false),
                ("0", false),
                ("x", false),
                ("+", false),
                (".5e3", false),
                ("+", false),
                ("3", false),
                ("e", false),
            ]
        );
        assert_eq!(
            texts("s = \"a\\\"b\" .. 'u\n[=[ long\n]=]\n}\nx //= y ..= z ... \"open"),
            [
                ("s", true),
                ("=", false),
                ("\"a\\\"b\"", false),
                ("..", false),
                ("'", false),
                ("u", false),
                ("[=[ long\n]=]", true),
                ("}", true),
                ("x", true),
                ("//=", false),
                ("y", false),
                ("..", false),
                ("=", false),
                ("z", false),
                ("...", false),
                ("\"", false),
                ("open", false),
            ]
        );
    }
}
