//! The tokenizer's text forms: quoted strings with their escapes, long brackets (`[[...]]`, `[==[...]==]`, also
//! long comments) and interpolated strings, whose `{...}` parts are tokenized so a brace inside them never closes.

use crate::lex::{LexError, next_token};
use crate::token::{Sym, Tok};

/// The radix of `\x` escapes and `\u{...}`.
const HEX_RADIX: u32 = 16;
/// The radix of `\ddd` escapes.
const DECIMAL_RADIX: u32 = 10;
/// The most digits a `\ddd` escape reads.
const DECIMAL_ESCAPE_DIGITS: usize = 3;
/// The digits a `\x` escape reads.
const HEX_ESCAPE_DIGITS: usize = 2;

/// The level of the long bracket opening at `at` (`[` then `level` `=` then `[`), or `None` if none opens there.
pub fn long_bracket_level(text: &str, at: usize) -> Option<usize> {
    let rest = text.get(at..)?.strip_prefix('[')?;
    let level = rest.len() - rest.trim_start_matches('=').len();
    rest[level..].starts_with('[').then_some(level)
}

/// The long string opening at `at` with this level: its text (a first line break dropped, as Lua does) and its end.
pub fn read_long(text: &str, at: usize, level: usize) -> Result<(String, usize), LexError> {
    let open = at + level + 2;
    let close = format!("]{}]", "=".repeat(level));
    let found = text[open..]
        .find(&close)
        .ok_or_else(|| (at, "unclosed long bracket".to_owned()))?;
    let body = &text[open..open + found];
    let body = body
        .strip_prefix("\r\n")
        .or_else(|| body.strip_prefix('\n'))
        .unwrap_or(body);
    Ok((body.to_owned(), open + found + close.len()))
}

/// The quoted string at `at`: its decoded text and its end.
pub fn read_quoted(text: &str, at: usize) -> Result<(String, usize), LexError> {
    let quote = text.as_bytes()[at];
    let mut out: Vec<u8> = Vec::new();
    let mut i = at + 1;
    let bytes = text.as_bytes();
    let unclosed = || (at, "unclosed string".to_owned());
    loop {
        let &b = bytes.get(i).ok_or_else(unclosed)?;
        match b {
            _ if b == quote => break,
            b'\n' => return Err(unclosed()),
            b'\\' => i = read_escape(text, i, &mut out)?,
            _ => {
                out.push(b);
                i += 1;
            }
        }
    }
    let value = String::from_utf8(out).map_err(|_| (at, "a string's escapes aren't UTF-8".to_owned()))?;
    Ok((value, i + 1))
}

/// Decodes the escape whose `\` is at `at` into `out`; returns the offset after it.
fn read_escape(text: &str, at: usize, out: &mut Vec<u8>) -> Result<usize, LexError> {
    let bytes = text.as_bytes();
    let bad = || (at, "malformed escape".to_owned());
    let &c = bytes.get(at + 1).ok_or_else(bad)?;
    let simple = match c {
        b'a' => Some(0x07),
        b'b' => Some(0x08),
        b'f' => Some(0x0c),
        b'n' => Some(b'\n'),
        b'r' => Some(b'\r'),
        b't' => Some(b'\t'),
        b'v' => Some(0x0b),
        b'\\' | b'"' | b'\'' | b'\n' => Some(c),
        _ => None,
    };
    if let Some(byte) = simple {
        out.push(byte);
        return Ok(at + 2);
    }
    match c {
        b'z' => {
            let rest = &text[at + 2..];
            Ok(at + 2 + rest.len() - rest.trim_start().len())
        }
        b'x' => {
            let digits = text.get(at + 2..at + 2 + HEX_ESCAPE_DIGITS).ok_or_else(bad)?;
            out.push(u8::from_str_radix(digits, HEX_RADIX).map_err(|_| bad())?);
            Ok(at + 2 + HEX_ESCAPE_DIGITS)
        }
        b'u' => {
            let open = at + 2;
            let close = text[open..].find('}').map(|c| open + c).ok_or_else(bad)?;
            let digits = text
                .get(open + 1..close)
                .filter(|_| bytes[open] == b'{')
                .ok_or_else(bad)?;
            let code = u32::from_str_radix(digits, HEX_RADIX).map_err(|_| bad())?;
            let ch = char::from_u32(code).ok_or_else(bad)?;
            out.extend_from_slice(ch.encode_utf8(&mut [0; 4]).as_bytes());
            Ok(close + 1)
        }
        b'0'..=b'9' => {
            let count = text[at + 1..]
                .bytes()
                .take(DECIMAL_ESCAPE_DIGITS)
                .take_while(u8::is_ascii_digit)
                .count();
            let value = u32::from_str_radix(&text[at + 1..at + 1 + count], DECIMAL_RADIX).map_err(|_| bad())?;
            out.push(u8::try_from(value).map_err(|_| bad())?);
            Ok(at + 1 + count)
        }
        _ => Err(bad()),
    }
}

/// The end of the interpolated string opening at `at` (a backquote). Its `{...}` parts are tokenized, counting
/// braces, so strings and braces inside them are read as Luau reads them.
pub fn read_interp(text: &str, at: usize) -> Result<usize, LexError> {
    let bytes = text.as_bytes();
    let mut i = at + 1;
    loop {
        match bytes.get(i) {
            None | Some(b'\n') => return Err((at, "unclosed interpolated string".to_owned())),
            Some(b'`') => return Ok(i + 1),
            Some(b'\\') => i += 2,
            Some(b'{') => i = skip_braced(text, i + 1)?,
            Some(_) => i += 1,
        }
    }
}

/// The offset after the `}` closing a brace whose contents start at `at`.
fn skip_braced(text: &str, mut at: usize) -> Result<usize, LexError> {
    let mut depth = 1usize;
    loop {
        let rest = &text[at..];
        at += rest.len() - rest.trim_start().len();
        let token = next_token(text, at)?.ok_or_else(|| (at, "unclosed `{` in an interpolated string".to_owned()))?;
        match token.tok {
            Tok::Sym(Sym::LBrace) => depth += 1,
            Tok::Sym(Sym::RBrace) => {
                depth -= 1;
                if depth == 0 {
                    return Ok(token.end);
                }
            }
            _ => {}
        }
        at = token.end;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn escapes_decode() {
        let (s, end) = read_quoted(r#""a\n\t\"\65\x41\u{AC00}\z   b" tail"#, 0).unwrap();
        assert_eq!(s, "a\n\t\"AA\u{AC00}b");
        assert_eq!(end, 30);
    }

    #[test]
    fn long_brackets_close_at_their_level() {
        assert_eq!(long_bracket_level("[==[", 0), Some(2));
        assert_eq!(long_bracket_level("[ [", 0), None);
        let text = "[=[\nx ]] y]=] z";
        assert_eq!(read_long(text, 0, 1).unwrap(), ("x ]] y".to_owned(), 13));
    }

    #[test]
    fn interpolation_counts_braces() {
        let text = "`a {t[\"}\"]} {{1}} b` c";
        assert_eq!(read_interp(text, 0).unwrap(), 20);
    }
}
