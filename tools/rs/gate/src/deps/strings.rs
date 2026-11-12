//! A string token's value as Luau reads it (escapes decoded, a long string's brackets and first newline dropped), so
//! the require resolver matches the names luau-lsp sees.

use crate::lex::{Kind, Token};

/// What a string token holds.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Literal {
    /// A constant string.
    Const(String),
    /// An interpolated string (a backtick string with `{`): never a constant.
    Interp,
    /// An escape Luau rejects, or bytes that aren't UTF-8 (no instance has that name).
    Bad,
}

const HEX_RADIX: u32 = 16;
const DEC_RADIX: u32 = 10;
/// Decimal digits a `\ddd` escape reads at most.
const DEC_DIGITS: usize = 3;
/// Hex digits a `\xXX` escape reads.
const HEX_DIGITS: usize = 2;

/// The value of a string token ([`Kind::Str`] or [`Kind::Long`]); `None` for any other token.
pub fn literal(token: &Token) -> Option<Literal> {
    match token.kind {
        Kind::Str => Some(decode(&token.text)),
        Kind::Long if token.backtick => Some(if has_interpolation(&token.text) {
            Literal::Interp
        } else {
            decode(&token.text)
        }),
        Kind::Long => Some(Literal::Const(long_body(&token.text))),
        Kind::Name | Kind::Other => None,
    }
}

/// Whether a backtick string's contents hold an unescaped `{`.
fn has_interpolation(text: &str) -> bool {
    let mut escaped = false;
    for c in text.chars() {
        match (escaped, c) {
            (false, '\\') => escaped = true,
            (false, '{') => return true,
            _ => escaped = false,
        }
    }
    false
}

/// A long string's contents: the brackets dropped, and the newline right after the opening bracket.
fn long_body(text: &str) -> String {
    let level = text.chars().skip(1).take_while(|&c| c == '=').count();
    let open = level + 2;
    let close = format!("]{}]", "=".repeat(level));
    let mut body: &str = text.get(open..).unwrap_or("");
    body = body.strip_suffix(close.as_str()).unwrap_or(body);
    let body = body
        .strip_prefix("\r\n")
        .or_else(|| body.strip_prefix('\n'))
        .or_else(|| body.strip_prefix('\r'))
        .unwrap_or(body);
    body.to_owned()
}

/// A quoted string's contents with Luau's escapes decoded.
fn decode(text: &str) -> Literal {
    let chars: Vec<char> = text.chars().collect();
    let mut out: Vec<u8> = Vec::with_capacity(text.len());
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        i += 1;
        if c != '\\' {
            let mut buf = [0u8; 4];
            out.extend_from_slice(c.encode_utf8(&mut buf).as_bytes());
            continue;
        }
        let Some(&e) = chars.get(i) else { return Literal::Bad };
        i += 1;
        let simple = match e {
            'a' => Some(7u8),
            'b' => Some(8),
            'f' => Some(12),
            'n' | '\n' => Some(b'\n'),
            'r' => Some(b'\r'),
            't' => Some(b'\t'),
            'v' => Some(11),
            '\\' | '"' | '\'' | '`' | '{' => u8::try_from(u32::from(e)).ok(),
            _ => None,
        };
        if let Some(byte) = simple {
            out.push(byte);
            continue;
        }
        match e {
            'z' => {
                while chars.get(i).is_some_and(|c| c.is_ascii_whitespace()) {
                    i += 1;
                }
            }
            'x' => {
                let digits: String = chars.iter().skip(i).take(HEX_DIGITS).collect();
                let Some(byte) = (digits.len() == HEX_DIGITS)
                    .then(|| u8::from_str_radix(&digits, HEX_RADIX).ok())
                    .flatten()
                else {
                    return Literal::Bad;
                };
                out.push(byte);
                i += HEX_DIGITS;
            }
            'u' => match unicode_escape(&chars, &mut i) {
                Some(c) => {
                    let mut buf = [0u8; 4];
                    out.extend_from_slice(c.encode_utf8(&mut buf).as_bytes());
                }
                None => return Literal::Bad,
            },
            d if d.is_ascii_digit() => {
                let mut value = d.to_digit(DEC_RADIX).unwrap_or(0);
                let mut read = 1;
                while read < DEC_DIGITS && chars.get(i).is_some_and(char::is_ascii_digit) {
                    value = value * DEC_RADIX + chars[i].to_digit(DEC_RADIX).unwrap_or(0);
                    i += 1;
                    read += 1;
                }
                let Ok(byte) = u8::try_from(value) else {
                    return Literal::Bad;
                };
                out.push(byte);
            }
            _ => return Literal::Bad,
        }
    }
    String::from_utf8(out).map_or(Literal::Bad, Literal::Const)
}

/// A `\u{XXXX}` escape's character; `i` is just past the `u`.
fn unicode_escape(chars: &[char], i: &mut usize) -> Option<char> {
    if chars.get(*i) != Some(&'{') {
        return None;
    }
    let close = chars[*i..].iter().position(|&c| c == '}')? + *i;
    let digits: String = chars[*i + 1..close].iter().collect();
    *i = close + 1;
    char::from_u32(u32::from_str_radix(&digits, HEX_RADIX).ok()?)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lex::tokens;

    fn lit(src: &str) -> Option<Literal> {
        literal(&tokens(src)[0])
    }

    #[test]
    fn literals_as_luau_reads_them() {
        assert_eq!(lit("\"K\\105t\""), Some(Literal::Const("Kit".into())));
        assert_eq!(lit("'a\\x41\\u{42}'"), Some(Literal::Const("aAB".into())));
        assert_eq!(lit("[==[\nKit]==]"), Some(Literal::Const("Kit".into())));
        assert_eq!(lit("`Kit`"), Some(Literal::Const("Kit".into())));
        assert_eq!(lit("`K{x}`"), Some(Literal::Interp));
        assert_eq!(lit("'\\q'"), Some(Literal::Bad));
    }
}
