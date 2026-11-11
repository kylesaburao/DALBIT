//! Python's `str` semantics where the gate's output depends on them: `isspace`, `strip`, `splitlines`, the character
//! classes the tokenizer tests, and `subprocess`'s universal newlines.

/// Characters Python's `str.isspace` accepts (bidirectional class WS, B or S, or category Zs), outside ASCII.
const UNICODE_SPACES: [char; 17] = [
    '\u{85}', '\u{a0}', '\u{1680}', '\u{2000}', '\u{2001}', '\u{2002}', '\u{2003}', '\u{2004}', '\u{2005}', '\u{2006}',
    '\u{2007}', '\u{2008}', '\u{2009}', '\u{200a}', '\u{2028}', '\u{2029}', '\u{202f}',
];
/// The rest of Python's Unicode whitespace.
const MORE_SPACES: [char; 2] = ['\u{205f}', '\u{3000}'];
/// ASCII whitespace for Python's `str.isspace`: tab, line feed, vertical tab, form feed, carriage return, the four
/// information separators (0x1c to 0x1f) and space.
const ASCII_SPACES: &str = "\t\n\u{b}\u{c}\r\u{1c}\u{1d}\u{1e}\u{1f} ";
/// Line boundaries Python's `str.splitlines` splits on (`\r\n` counts as one).
const LINE_BREAKS: &str = "\n\r\u{b}\u{c}\u{1c}\u{1d}\u{1e}\u{85}\u{2028}\u{2029}";
/// A carriage return, which universal newlines turn into a line feed.
const CR: char = '\r';
/// A line feed.
const LF: char = '\n';

/// Python's `str.isspace` for one character.
pub fn is_space(c: char) -> bool {
    if c.is_ascii() {
        return ASCII_SPACES.contains(c);
    }
    UNICODE_SPACES.contains(&c) || MORE_SPACES.contains(&c)
}

/// Python's `str.strip()`: `text` without leading and trailing [`is_space`] characters.
pub fn strip(text: &str) -> &str {
    text.trim_matches(is_space)
}

/// Python's `str.isalpha` for one character: exact for ASCII; outside ASCII, Rust's Alphabetic property, which differs
/// from Python's letter categories only for marks and letter numbers (never reached by valid Luau outside strings).
pub fn is_alpha(c: char) -> bool {
    if c.is_ascii() {
        return c.is_ascii_alphabetic();
    }
    c.is_alphabetic()
}

/// Python's `str.isdigit` for one character: exact for ASCII; outside ASCII, Rust's numeric categories.
pub fn is_digit(c: char) -> bool {
    if c.is_ascii() {
        return c.is_ascii_digit();
    }
    c.is_numeric()
}

/// Python's `str.isalnum` for one character (letters or numbers), with [`is_alpha`]'s note.
pub fn is_alnum(c: char) -> bool {
    if c.is_ascii() {
        return c.is_ascii_alphanumeric();
    }
    c.is_alphanumeric()
}

/// Python's `str.splitlines()`: the lines of `text` without their line boundaries, and no empty last line for a
/// trailing boundary.
pub fn splitlines(text: &str) -> Vec<&str> {
    let mut lines = Vec::new();
    let mut start = 0;
    let mut chars = text.char_indices().peekable();
    while let Some((index, c)) = chars.next() {
        if !LINE_BREAKS.contains(c) {
            continue;
        }
        lines.push(&text[start..index]);
        let mut end = index + c.len_utf8();
        if c == CR
            && let Some(&(next, LF)) = chars.peek()
        {
            chars.next();
            end = next + LF.len_utf8();
        }
        start = end;
    }
    if start < text.len() {
        lines.push(&text[start..]);
    }
    lines
}

/// What `subprocess.run(..., text=True)` gives for a child's output: the bytes decoded as UTF-8 (an invalid sequence
/// becomes U+FFFD; Python would stop with an error there) with universal newlines, `\r\n` and `\r` each read as `\n`.
pub fn decode_output(bytes: &[u8]) -> String {
    let text = String::from_utf8_lossy(bytes);
    let mut out = String::with_capacity(text.len());
    let mut chars = text.chars().peekable();
    while let Some(c) = chars.next() {
        if c == CR {
            if chars.peek() == Some(&LF) {
                chars.next();
            }
            out.push(LF);
        } else {
            out.push(c);
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn splitlines_matches_python() {
        assert_eq!(
            splitlines("a\nb\r\nc\rd\u{b}e\u{85}f\n"),
            vec!["a", "b", "c", "d", "e", "f"]
        );
        assert_eq!(splitlines(""), Vec::<&str>::new());
        assert_eq!(splitlines("\n"), vec![""]);
        assert_eq!(splitlines("a\n\nb"), vec!["a", "", "b"]);
        assert_eq!(splitlines("a\r"), vec!["a"]);
    }

    #[test]
    fn strip_uses_python_whitespace() {
        assert_eq!(strip("\u{1c} x \u{3000}"), "x");
        assert_eq!(strip("\u{feff}x"), "\u{feff}x");
    }

    #[test]
    fn universal_newlines() {
        assert_eq!(decode_output(b"a\r\nb\rc\n"), "a\nb\nc\n");
    }
}
