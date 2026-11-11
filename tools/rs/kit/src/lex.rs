//! The tokenizer: Luau's names, numbers, strings, symbols and comments, so a brace or `end` inside a string or a
//! comment never counts. Strings, long brackets and interpolated strings are in [`crate::lex_text`].

use crate::lex_text::{long_bracket_level, read_interp, read_long, read_quoted};
use crate::token::{CompoundOp, Sym, Tok, Token};

/// A tokenizer error: the byte offset and the reason.
pub type LexError = (usize, String);

/// Symbols by their text, longest first so `...` wins over `..` and `.`.
const SYMBOLS: [(&str, Sym); 40] = [
    ("..=", Sym::Compound(CompoundOp::Concat)),
    ("//=", Sym::Compound(CompoundOp::FloorDiv)),
    ("...", Sym::Dots),
    ("+=", Sym::Compound(CompoundOp::Add)),
    ("-=", Sym::Compound(CompoundOp::Sub)),
    ("*=", Sym::Compound(CompoundOp::Mul)),
    ("/=", Sym::Compound(CompoundOp::Div)),
    ("%=", Sym::Compound(CompoundOp::Mod)),
    ("^=", Sym::Compound(CompoundOp::Pow)),
    ("//", Sym::DSlash),
    ("==", Sym::Eq),
    ("~=", Sym::Ne),
    ("<=", Sym::Le),
    (">=", Sym::Ge),
    ("::", Sym::DColon),
    ("..", Sym::Concat),
    ("->", Sym::Arrow),
    ("+", Sym::Plus),
    ("-", Sym::Minus),
    ("*", Sym::Star),
    ("/", Sym::Slash),
    ("%", Sym::Percent),
    ("^", Sym::Caret),
    ("#", Sym::Hash),
    ("<", Sym::Lt),
    (">", Sym::Gt),
    ("=", Sym::Assign),
    ("(", Sym::LParen),
    (")", Sym::RParen),
    ("{", Sym::LBrace),
    ("}", Sym::RBrace),
    ("[", Sym::LBracket),
    ("]", Sym::RBracket),
    (";", Sym::Semi),
    (":", Sym::Colon),
    (",", Sym::Comma),
    (".", Sym::Dot),
    ("|", Sym::Pipe),
    ("&", Sym::Amp),
    ("?", Sym::Question),
];
/// A comment's opener.
const COMMENT: &str = "--";
/// The radix of a hexadecimal literal (`0x`).
const HEX_RADIX: u32 = 16;
/// The radix of a binary literal (`0b`).
const BINARY_RADIX: u32 = 2;
/// A digit separator Luau allows in number literals.
const DIGIT_SEPARATOR: char = '_';

/// Every token of `text`, ending with [`Tok::Eof`].
pub fn tokenize(text: &str) -> Result<Vec<Token>, LexError> {
    let mut tokens = Vec::new();
    let mut at = 0;
    loop {
        at = skip_space_and_comments(text, at)?;
        let Some(token) = next_token(text, at)? else {
            tokens.push(Token {
                tok: Tok::Eof,
                start: text.len(),
                end: text.len(),
            });
            return Ok(tokens);
        };
        at = token.end;
        tokens.push(token);
    }
}

/// The offset of the next byte that isn't white space or part of a comment.
fn skip_space_and_comments(text: &str, mut at: usize) -> Result<usize, LexError> {
    loop {
        let rest = &text[at..];
        let trimmed = rest.trim_start();
        at += rest.len() - trimmed.len();
        if !trimmed.starts_with(COMMENT) {
            return Ok(at);
        }
        let body = at + COMMENT.len();
        at = match long_bracket_level(text, body) {
            Some(level) => read_long(text, body, level)?.1,
            None => text[body..].find('\n').map_or(text.len(), |nl| body + nl),
        };
    }
}

/// The token at `at` (no white space or comment there), or `None` at the end.
pub(crate) fn next_token(text: &str, at: usize) -> Result<Option<Token>, LexError> {
    let Some(first) = text[at..].chars().next() else {
        return Ok(None);
    };
    let token = |tok, end| Ok(Some(Token { tok, start: at, end }));
    if first.is_ascii_alphabetic() || first == '_' {
        let end = at
            + text[at..]
                .find(|c: char| !(c.is_ascii_alphanumeric() || c == '_'))
                .unwrap_or(text.len() - at);
        return token(Tok::Name(text[at..end].to_owned()), end);
    }
    let starts_number =
        first.is_ascii_digit() || (first == '.' && text[at + 1..].chars().next().is_some_and(|c| c.is_ascii_digit()));
    if starts_number {
        let (value, end) = read_number(text, at)?;
        return token(Tok::Number(value), end);
    }
    if first == '"' || first == '\'' {
        let (value, end) = read_quoted(text, at)?;
        return token(Tok::Str(value), end);
    }
    if first == '`' {
        return token(Tok::Interp, read_interp(text, at)?);
    }
    if first == '['
        && let Some(level) = long_bracket_level(text, at)
    {
        let (value, end) = read_long(text, at, level)?;
        return token(Tok::Str(value), end);
    }
    for (spelling, sym) in SYMBOLS {
        if text[at..].starts_with(spelling) {
            return token(Tok::Sym(sym), at + spelling.len());
        }
    }
    Err((at, format!("unexpected character {first:?}")))
}

/// A number literal at `at`: its value and end. Decimal (with a fraction and an exponent), `0x` hexadecimal and
/// `0b` binary, each allowing `_` between digits.
fn read_number(text: &str, at: usize) -> Result<(f64, usize), LexError> {
    let bytes = text.as_bytes();
    let mut end = at;
    while end < bytes.len() {
        let c = char::from(bytes[end]);
        let exponent_sign = (c == '+' || c == '-') && end > at && matches!(bytes[end - 1], b'e' | b'E');
        let hex = text[at..].starts_with("0x") || text[at..].starts_with("0X");
        if c.is_ascii_alphanumeric() || c == '.' || c == DIGIT_SEPARATOR || (exponent_sign && !hex) {
            end += 1;
        } else {
            break;
        }
    }
    let literal: String = text[at..end].chars().filter(|&c| c != DIGIT_SEPARATOR).collect();
    let bad = || (at, format!("malformed number {:?}", &text[at..end]));
    let radix = match literal.get(..2) {
        Some("0x" | "0X") => Some(HEX_RADIX),
        Some("0b" | "0B") => Some(BINARY_RADIX),
        _ => None,
    };
    let value = match radix {
        // Luau reads these as unsigned 64-bit integers, then as a double, as `as f64` does.
        Some(radix) => u64::from_str_radix(&literal[2..], radix).map_err(|_| bad())? as f64,
        None => literal.parse::<f64>().map_err(|_| bad())?,
    };
    Ok((value, end))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn toks(text: &str) -> Vec<Tok> {
        tokenize(text).unwrap().into_iter().map(|t| t.tok).collect()
    }

    #[test]
    fn numbers_in_every_form() {
        let values = toks("1 2.5 .5 1e-9 3E+2 0x1F 0b101 1_000");
        let expected = [1.0, 2.5, 0.5, 1e-9, 300.0, 31.0, 5.0, 1000.0];
        for (tok, want) in values.iter().zip(expected) {
            assert_eq!(*tok, Tok::Number(want));
        }
    }

    #[test]
    fn comments_and_symbols() {
        let got = toks("a --[[ end } ]] .. b -- end\n..= c ~= d // e ...");
        let name = |n: &str| Tok::Name(n.to_owned());
        assert_eq!(
            got,
            vec![
                name("a"),
                Tok::Sym(Sym::Concat),
                name("b"),
                Tok::Sym(Sym::Compound(CompoundOp::Concat)),
                name("c"),
                Tok::Sym(Sym::Ne),
                name("d"),
                Tok::Sym(Sym::DSlash),
                name("e"),
                Tok::Sym(Sym::Dots),
                Tok::Eof
            ]
        );
    }

    #[test]
    fn a_stray_character_is_an_error() {
        assert!(tokenize("a = $").is_err());
        assert!(tokenize("a ~ b").is_err());
        assert!(tokenize("0xZZ").is_err());
    }
}
