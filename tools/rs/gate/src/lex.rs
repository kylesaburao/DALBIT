//! The gate's Luau tokenizer, `tokens` of code_quality_test.py ported step for step: names, quoted strings (their
//! contents), long strings, and every other symbol; comments and whitespace are dropped, and an interpolated
//! (backtick) string is one long token whose contents never count.

use crate::py::text::{is_alnum, is_alpha, is_digit, is_space};

/// A token's kind (Python's `NAME`, `STRING`, `LONG` and `OTHER`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    /// A name or keyword.
    Name,
    /// A quoted string; the text is its contents, escapes left as written.
    Str,
    /// A long string (the text includes its brackets) or a backtick string (the text is its contents).
    Long,
    /// Any other symbol: an operator, a number, a bracket.
    Other,
}

/// One token. Two tokens are the same token (Python's tuple equality) when kind and text match; `backtick` only says
/// which kind of long string a [`Kind::Long`] is, for the require resolver.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Token {
    /// The kind.
    pub kind: Kind,
    /// The text (see [`Kind`]).
    pub text: String,
    /// True for a backtick string.
    pub backtick: bool,
}

impl Token {
    /// Whether this is the token `(kind, text)`.
    pub fn is(&self, kind: Kind, text: &str) -> bool {
        self.kind == kind && self.text == text
    }

    /// Whether this is the symbol `text` (an [`Kind::Other`] token).
    pub fn is_op(&self, text: &str) -> bool {
        self.is(Kind::Other, text)
    }
}

/// The multi-character operators, longest first where they share a start (Python's tuple order).
const OPERATORS: [&str; 9] = ["...", "..", "==", "~=", "<=", ">=", "::", "->", "//"];
/// Starts a comment.
const COMMENT: &str = "--";
/// The quote characters; a backtick string may span lines.
const QUOTES: &str = "\"'`";
const BACKTICK: char = '`';
/// Characters a number keeps after its first besides letters and digits.
const NUMBER_CHARS: &str = "._";
/// Signs inside a number, after an exponent letter.
const NUMBER_SIGNS: &str = "+-";
const EXPONENTS: &str = "eEpP";

fn starts_with(src: &[char], i: usize, text: &str) -> bool {
    (i..).zip(text.chars()).all(|(j, c)| src.get(j) == Some(&c))
}

/// `src.find(text, from)` over characters.
fn find(src: &[char], text: &str, from: usize) -> Option<usize> {
    (from..src.len()).find(|&i| starts_with(src, i, text))
}

/// The level of a long bracket opening at `i` (`[[`, `[=[`, ...), or `None`.
pub fn long_bracket(src: &[char], i: usize) -> Option<usize> {
    if src.get(i) != Some(&'[') {
        return None;
    }
    let mut j = i + 1;
    while src.get(j) == Some(&'=') {
        j += 1;
    }
    (src.get(j) == Some(&'[')).then_some(j - i - 1)
}

/// The index after the long bracket opening at `i` with this level closes (or the end).
fn skip_long(src: &[char], i: usize, level: usize) -> usize {
    let close = format!("]{}]", "=".repeat(level));
    match find(src, &close, i + level + 2) {
        None => src.len(),
        Some(end) => end + level + 2,
    }
}

/// The tokens of `src` (Python's `tokens`).
pub fn tokens(src: &str) -> Vec<Token> {
    let src: Vec<char> = src.chars().collect();
    let n = src.len();
    let mut out = Vec::new();
    let mut i = 0;
    let push = |out: &mut Vec<Token>, kind, text: String, backtick| out.push(Token { kind, text, backtick });
    while i < n {
        let c = src[i];
        if is_space(c) {
            i += 1;
        } else if starts_with(&src, i, COMMENT) {
            let level = if i + 2 < n { long_bracket(&src, i + 2) } else { None };
            i = match level {
                Some(level) => skip_long(&src, i + 2, level),
                None => find(&src, "\n", i).unwrap_or(n),
            };
        } else if let Some(level) = long_bracket(&src, i) {
            let j = skip_long(&src, i, level);
            push(&mut out, Kind::Long, src[i..j].iter().collect(), false);
            i = j;
        } else if QUOTES.contains(c) {
            let (text, j) = quoted(&src, i);
            let kind = if c == BACKTICK { Kind::Long } else { Kind::Str };
            push(&mut out, kind, text, c == BACKTICK);
            i = j + 1;
        } else if is_alpha(c) || c == '_' {
            let mut j = i + 1;
            while j < n && (is_alnum(src[j]) || src[j] == '_') {
                j += 1;
            }
            push(&mut out, Kind::Name, src[i..j].iter().collect(), false);
            i = j;
        } else if is_digit(c) || (c == '.' && i + 1 < n && is_digit(src[i + 1])) {
            let mut j = i + 1;
            while j < n
                && (is_alnum(src[j])
                    || NUMBER_CHARS.contains(src[j])
                    || (NUMBER_SIGNS.contains(src[j]) && EXPONENTS.contains(src[j - 1])))
            {
                j += 1;
            }
            push(&mut out, Kind::Other, src[i..j].iter().collect(), false);
            i = j;
        } else {
            match OPERATORS.iter().find(|op| starts_with(&src, i, op)) {
                Some(op) => {
                    push(&mut out, Kind::Other, (*op).to_owned(), false);
                    i += op.chars().count();
                }
                None => {
                    push(&mut out, Kind::Other, c.to_string(), false);
                    i += 1;
                }
            }
        }
    }
    out
}

/// The contents of the string whose quote is at `i`, and the index of its closing quote (or where it stops: a line
/// end for a quoted string, the end of the source). An escape keeps its backslash and the character after it.
fn quoted(src: &[char], i: usize) -> (String, usize) {
    let quote = src[i];
    let n = src.len();
    let mut text = String::new();
    let mut j = i + 1;
    while j < n && src[j] != quote && (quote == BACKTICK || src[j] != '\n') {
        if src[j] == '\\' && j + 1 < n {
            text.push(src[j]);
            text.push(src[j + 1]);
            j += 2;
        } else {
            text.push(src[j]);
            j += 1;
        }
    }
    (text, j)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn kinds(src: &str) -> Vec<(Kind, String)> {
        tokens(src).into_iter().map(|t| (t.kind, t.text)).collect()
    }

    #[test]
    fn tokens_like_python() {
        assert_eq!(
            kinds("x:Get(\"A\") -- c\n[[L]] `t` 1e+5 ..."),
            vec![
                (Kind::Name, "x".into()),
                (Kind::Other, ":".into()),
                (Kind::Name, "Get".into()),
                (Kind::Other, "(".into()),
                (Kind::Str, "A".into()),
                (Kind::Other, ")".into()),
                (Kind::Long, "[[L]]".into()),
                (Kind::Long, "t".into()),
                (Kind::Other, "1e+5".into()),
                (Kind::Other, "...".into()),
            ]
        );
        assert_eq!(kinds("--[==[ x ]] y ]==] z"), vec![(Kind::Name, "z".into())]);
        assert_eq!(kinds("'a\\'b'"), vec![(Kind::Str, "a\\'b".into())]);
    }
}
