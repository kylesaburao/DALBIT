//! CPython's text handling where it differs from Rust's: a text-mode read (UTF-8 with replacement, universal
//! newlines), `str.splitlines`, `str.isspace` and the whitespace `strip` and `split` use.

/// The line breaks `str.splitlines` splits on besides `\r\n`.
const LINE_BREAKS: [char; 10] = [
    '\n', '\r', '\u{0b}', '\u{0c}', '\u{1c}', '\u{1d}', '\u{1e}', '\u{85}', '\u{2028}', '\u{2029}',
];
/// The control characters `str.isspace` counts that Unicode's White_Space doesn't (the file to unit separators).
const PY_ONLY_SPACE: std::ops::RangeInclusive<char> = '\u{1c}'..='\u{1f}';
/// A carriage return.
const CR: char = '\r';
/// A Windows line end.
const CRLF: &str = "\r\n";
/// A line feed.
const LF: &str = "\n";

/// Bytes as Python's text mode reads them: UTF-8 with U+FFFD for bad bytes, then `\r\n` and `\r` as `\n`.
pub fn decode(bytes: &[u8]) -> String {
    universal_newlines(&String::from_utf8_lossy(bytes))
}

/// `\r\n` and a lone `\r` as `\n`, as Python's universal newlines read them.
pub fn universal_newlines(text: &str) -> String {
    if text.contains(CR) {
        text.replace(CRLF, LF).replace(CR, LF)
    } else {
        text.to_owned()
    }
}

/// `str.isspace` for one character.
pub fn is_space(c: char) -> bool {
    c.is_whitespace() || PY_ONLY_SPACE.contains(&c)
}

/// `str.strip()`.
pub fn strip(text: &str) -> &str {
    text.trim_matches(is_space)
}

/// `str.rstrip()`.
pub fn rstrip(text: &str) -> &str {
    text.trim_end_matches(is_space)
}

/// `str.split()` with no separator.
pub fn split_whitespace(text: &str) -> Vec<&str> {
    text.split(is_space).filter(|s| !s.is_empty()).collect()
}

/// `str.splitlines()`: no line ends kept, and no empty last line for a text ending on a break.
pub fn splitlines(text: &str) -> Vec<&str> {
    let mut lines = Vec::new();
    let mut start = 0;
    let mut chars = text.char_indices().peekable();
    while let Some((at, c)) = chars.next() {
        if !LINE_BREAKS.contains(&c) {
            continue;
        }
        lines.push(&text[start..at]);
        start = at + c.len_utf8();
        if c == CR && chars.peek().is_some_and(|&(_, next)| next == '\n') {
            chars.next();
            start += 1;
        }
    }
    if start < text.len() {
        lines.push(&text[start..]);
    }
    lines
}

/// The number of characters in `text` (Python's `len` of a str).
pub fn char_len(text: &str) -> usize {
    text.chars().count()
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Values from CPython 3.9.
    #[test]
    fn matches_python() {
        assert_eq!(
            splitlines("a\nb\r\nc\rd\x0ce\u{2028}f\n"),
            ["a", "b", "c", "d", "e", "f"]
        );
        assert_eq!(splitlines(""), Vec::<&str>::new());
        assert_eq!(splitlines("\n"), [""]);
        assert_eq!(splitlines("a\n\nb"), ["a", "", "b"]);
        assert_eq!(decode(b"a\r\nb\rc\xffd"), "a\nb\nc\u{fffd}d");
        assert_eq!(split_whitespace(" a\x1fb  c "), ["a", "b", "c"]);
        assert_eq!(strip("\x1c x \u{a0}"), "x");
    }
}
