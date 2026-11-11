//! The reader's lexer: names, numbers, strings and punctuation of the page subset, skipping whitespace and comments
//! (line comments and `--[[ ]]` long ones). Tokens are byte spans of the source; a string is decoded when the parser
//! takes it ([`decode_string`]).

use crate::error::{Error, ReadProblem, Result};

/// A token's kind.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Kind {
    /// A name or keyword.
    Name,
    /// A number's text (without a sign).
    Number,
    /// A quoted string, quotes included.
    Str,
    /// One punctuation byte: `{ } [ ] ( ) = , ; : . ? | -`.
    Punct(u8),
    /// The end of the source.
    Eof,
}

/// A token: its kind and byte span.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Token {
    /// The kind.
    pub kind: Kind,
    /// The first byte.
    pub start: usize,
    /// One past the last byte.
    pub end: usize,
}

/// The punctuation bytes a token can be.
const PUNCTS: &[u8] = b"{}[]()=,;:.?|-";

/// The lexer: a position in the source.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Lexer<'a> {
    /// The source.
    src: &'a [u8],
    /// The next byte to read.
    pos: usize,
}

impl<'a> Lexer<'a> {
    /// A lexer over `src` from byte `pos`.
    pub fn new(src: &'a str, pos: usize) -> Self {
        Self {
            src: src.as_bytes(),
            pos,
        }
    }

    /// Moves to byte `pos` (past a span the parser matched whole).
    pub fn seek(&mut self, pos: usize) {
        self.pos = pos;
    }

    /// The next token.
    pub fn next_token(&mut self) -> Result<Token> {
        self.skip_space()?;
        let start = self.pos;
        let Some(&b) = self.src.get(start) else {
            return Ok(Token {
                kind: Kind::Eof,
                start,
                end: start,
            });
        };
        let kind = if b.is_ascii_alphabetic() || b == b'_' {
            self.pos = self.scan(start, |c| c.is_ascii_alphanumeric() || c == b'_');
            Kind::Name
        } else if b.is_ascii_digit() || (b == b'.' && self.src.get(start + 1).is_some_and(u8::is_ascii_digit)) {
            self.pos = self.scan_number(start);
            Kind::Number
        } else if b == b'"' || b == b'\'' {
            self.pos = self.scan_string(start, b)?;
            Kind::Str
        } else if PUNCTS.contains(&b) {
            self.pos = start + 1;
            Kind::Punct(b)
        } else {
            let c = std::str::from_utf8(&self.src[start..])
                .ok()
                .and_then(|s| s.chars().next())
                .unwrap_or('\u{fffd}');
            return Err(read_error(self.src, start, ReadProblem::UnexpectedChar(c)));
        };
        Ok(Token {
            kind,
            start,
            end: self.pos,
        })
    }

    /// The first byte at or after `from` that `keep` rejects.
    fn scan(&self, from: usize, keep: impl Fn(u8) -> bool) -> usize {
        let mut i = from;
        while self.src.get(i).is_some_and(|&c| keep(c)) {
            i += 1;
        }
        i
    }

    /// The end of a number: digits, letters, `_` and `.`, and a sign right after an exponent's `e`.
    fn scan_number(&self, from: usize) -> usize {
        let mut i = from;
        while let Some(&c) = self.src.get(i) {
            let signed = (c == b'+' || c == b'-') && matches!(self.src.get(i - 1), Some(b'e' | b'E'));
            if c.is_ascii_alphanumeric() || c == b'.' || c == b'_' || signed {
                i += 1;
            } else {
                break;
            }
        }
        i
    }

    /// The end of a string opened by `quote` at `from` (past its closing quote).
    fn scan_string(&self, from: usize, quote: u8) -> Result<usize> {
        let mut i = from + 1;
        loop {
            match self.src.get(i) {
                Some(&c) if c == quote => return Ok(i + 1),
                Some(b'\\') => i += 2,
                Some(b'\n') | None => return Err(read_error(self.src, from, ReadProblem::Unterminated("string"))),
                Some(_) => i += 1,
            }
        }
    }

    /// Skips whitespace and comments.
    fn skip_space(&mut self) -> Result<()> {
        loop {
            match self.src.get(self.pos) {
                Some(b' ' | b'\t' | b'\n' | b'\r') => self.pos += 1,
                Some(b'-') if self.src.get(self.pos + 1) == Some(&b'-') => self.skip_comment()?,
                _ => return Ok(()),
            }
        }
    }

    /// Skips one comment from its `--`.
    fn skip_comment(&mut self) -> Result<()> {
        let start = self.pos;
        self.pos += 2;
        if let Some(level) = self.long_bracket(self.pos) {
            let close: Vec<u8> = std::iter::once(b']')
                .chain(std::iter::repeat_n(b'=', level))
                .chain(*b"]")
                .collect();
            let body = self.pos + level + 2;
            let found = self
                .src
                .get(body..)
                .and_then(|rest| rest.windows(close.len()).position(|w| w == close));
            match found {
                Some(at) => self.pos = body + at + close.len(),
                None => return Err(read_error(self.src, start, ReadProblem::Unterminated("long comment"))),
            }
        } else {
            self.pos = self.scan(self.pos, |c| c != b'\n');
        }
        Ok(())
    }

    /// The level of a long bracket `[`, `=`*, `[` at `at`, if one opens there.
    fn long_bracket(&self, at: usize) -> Option<usize> {
        if self.src.get(at) != Some(&b'[') {
            return None;
        }
        let level = self.scan(at + 1, |c| c == b'=') - (at + 1);
        (self.src.get(at + 1 + level) == Some(&b'[')).then_some(level)
    }
}

/// A read error at byte `pos` of `src`, with its line and column (both from 1; the column in bytes).
pub(crate) fn read_error(src: &[u8], pos: usize, problem: ReadProblem) -> Error {
    let before = src.get(..pos).unwrap_or(src);
    let line = before.iter().filter(|&&c| c == b'\n').count() + 1;
    let line_start = before.iter().rposition(|&c| c == b'\n').map_or(0, |i| i + 1);
    Error::Read {
        line,
        column: pos - line_start + 1,
        problem,
    }
}

/// The decimal escape's most digits (`\ddd`).
const DECIMAL_ESCAPE_DIGITS: usize = 3;
/// The hex escape's digits (`\xXX`).
const HEX_ESCAPE_DIGITS: usize = 2;
/// The radix of hex digits.
const HEX: u32 = 16;
/// The radix of decimal digits.
const DECIMAL: u32 = 10;

/// A string token's text (quotes included) decoded: the escapes `\\ \" \' \n \r \t \a \b \f \v \0`, `\ddd` (one to
/// three decimal digits), `\xXX` and `\u{X...}`. An error on another escape or on bytes that aren't UTF-8.
pub(crate) fn decode_string(src: &str, start: usize, end: usize) -> Result<String> {
    let raw = src.as_bytes().get(start + 1..end - 1).unwrap_or_default();
    if !raw.contains(&b'\\') {
        return std::str::from_utf8(raw)
            .map(str::to_owned)
            .map_err(|_| read_error(src.as_bytes(), start, ReadProblem::BadEscape));
    }
    let bad = || read_error(src.as_bytes(), start, ReadProblem::BadEscape);
    let mut out: Vec<u8> = Vec::with_capacity(raw.len());
    let mut i = 0;
    while let Some(&c) = raw.get(i) {
        i += 1;
        if c != b'\\' {
            out.push(c);
            continue;
        }
        let e = *raw.get(i).ok_or_else(bad)?;
        i += 1;
        match e {
            b'\\' | b'"' | b'\'' => out.push(e),
            b'n' => out.push(b'\n'),
            b'r' => out.push(b'\r'),
            b't' => out.push(b'\t'),
            b'a' => out.push(0x07),
            b'b' => out.push(0x08),
            b'f' => out.push(0x0c),
            b'v' => out.push(0x0b),
            b'0'..=b'9' => {
                let digits = raw[i - 1..]
                    .iter()
                    .take(DECIMAL_ESCAPE_DIGITS)
                    .take_while(|d| d.is_ascii_digit())
                    .count();
                let text = std::str::from_utf8(&raw[i - 1..i - 1 + digits]).map_err(|_| bad())?;
                out.push(u8::try_from(u32::from_str_radix(text, DECIMAL).map_err(|_| bad())?).map_err(|_| bad())?);
                i += digits - 1;
            }
            b'x' => {
                let text = raw
                    .get(i..i + HEX_ESCAPE_DIGITS)
                    .and_then(|h| std::str::from_utf8(h).ok())
                    .ok_or_else(bad)?;
                out.push(u8::from_str_radix(text, HEX).map_err(|_| bad())?);
                i += HEX_ESCAPE_DIGITS;
            }
            b'u' if raw.get(i) == Some(&b'{') => {
                let close = raw[i..].iter().position(|&d| d == b'}').ok_or_else(bad)? + i;
                let text = std::str::from_utf8(&raw[i + 1..close]).map_err(|_| bad())?;
                let ch = u32::from_str_radix(text, HEX)
                    .ok()
                    .and_then(char::from_u32)
                    .ok_or_else(bad)?;
                let mut buf = [0u8; 4];
                out.extend_from_slice(ch.encode_utf8(&mut buf).as_bytes());
                i = close + 1;
            }
            _ => return Err(bad()),
        }
    }
    String::from_utf8(out).map_err(|_| bad())
}
