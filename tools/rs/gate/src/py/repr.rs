//! Python's `repr` and `str` of the values the gate prints: strings, bytes, floats, and the containers the self-test
//! shows (`{x!r}` in an f-string).

use std::fmt::Write as _;

/// Python's single quote, the default for a `repr`.
const SINGLE: char = '\'';
/// Python's double quote, used when the text holds a single quote and no double quote.
const DOUBLE: char = '"';
/// The first non-ASCII code point.
const NON_ASCII: u32 = 0x80;
/// Code points Python's `repr` writes as `\xhh` (below this) rather than `\uhhhh`.
const BYTE_LIMIT: u32 = 0x100;
/// Code points Python's `repr` writes as `\uhhhh` (below this) rather than `\Uhhhhhhhh`.
const BMP_LIMIT: u32 = 0x1_0000;
/// The last printable ASCII byte (`~`); DEL and above are escaped in bytes.
const ASCII_PRINTABLE_LAST: u8 = 0x7e;
/// The first printable ASCII byte (space).
const ASCII_PRINTABLE_FIRST: u8 = 0x20;
/// Non-ASCII ranges Python's `str.isprintable` rejects (controls, format characters, separators other than space),
/// as far as the gate can meet them; anything else outside ASCII is printed as is.
const UNPRINTABLE: [(u32, u32); 12] = [
    (0x80, 0xa0),
    (0xad, 0xad),
    (0x1680, 0x1680),
    (0x2000, 0x200f),
    (0x2028, 0x202f),
    (0x205f, 0x206f),
    (0x3000, 0x3000),
    (0xd800, 0xdfff),
    (0xe000, 0xf8ff),
    (0xfeff, 0xfeff),
    (0xfff9, 0xfffb),
    (0xe0000, 0x10ffff),
];
/// Python's float repr switches to exponent form below this decimal exponent.
const EXP_LOW: i32 = -4;
/// Python's float repr switches to exponent form at or above this decimal exponent.
const EXP_HIGH: i32 = 16;

/// A value printed the way Python prints it.
#[derive(Debug, Clone, PartialEq)]
pub enum Py {
    /// `None`.
    None,
    /// `True` or `False`.
    Bool(bool),
    /// An integer.
    Int(i128),
    /// A float.
    Float(f64),
    /// A `str`.
    Str(String),
    /// A `bytes`.
    Bytes(Vec<u8>),
    /// A `list`.
    List(Vec<Py>),
    /// A `tuple`.
    Tuple(Vec<Py>),
    /// A `dict`, in insertion order.
    Dict(Vec<(Py, Py)>),
}

impl Py {
    /// A `str` value.
    pub fn str(text: &str) -> Self {
        Self::Str(text.to_owned())
    }

    /// Python's `repr(value)`.
    pub fn repr(&self) -> String {
        match self {
            Self::Str(text) => repr_str(text),
            Self::Bytes(bytes) => repr_bytes(bytes),
            Self::List(items) => format!("[{}]", join_repr(items)),
            Self::Tuple(items) if items.len() == 1 => format!("({},)", join_repr(items)),
            Self::Tuple(items) => format!("({})", join_repr(items)),
            Self::Dict(pairs) => {
                let inner: Vec<String> = pairs
                    .iter()
                    .map(|(k, v)| format!("{}: {}", k.repr(), v.repr()))
                    .collect();
                format!("{{{}}}", inner.join(", "))
            }
            other => other.to_str(),
        }
    }

    /// Python's `str(value)`, as an f-string's `{value}` prints it.
    pub fn to_str(&self) -> String {
        match self {
            Self::None => "None".to_owned(),
            Self::Bool(true) => "True".to_owned(),
            Self::Bool(false) => "False".to_owned(),
            Self::Int(n) => n.to_string(),
            Self::Float(x) => float_repr(*x),
            Self::Str(text) => text.clone(),
            other => other.repr(),
        }
    }
}

fn join_repr(items: &[Py]) -> String {
    items.iter().map(Py::repr).collect::<Vec<_>>().join(", ")
}

/// Whether Python's `str.isprintable` holds for a non-ASCII character (see [`UNPRINTABLE`]).
fn printable(c: char) -> bool {
    let code = u32::from(c);
    !UNPRINTABLE.iter().any(|&(low, high)| (low..=high).contains(&code))
}

/// The quote Python's `repr` picks for text that holds `has_single` and `has_double`.
fn quote_for(has_single: bool, has_double: bool) -> char {
    if has_single && !has_double { DOUBLE } else { SINGLE }
}

/// Python's `repr` of a `str`.
pub fn repr_str(text: &str) -> String {
    let quote = quote_for(text.contains(SINGLE), text.contains(DOUBLE));
    let mut out = String::with_capacity(text.len() + 2);
    out.push(quote);
    for c in text.chars() {
        let code = u32::from(c);
        match c {
            '\\' => out.push_str("\\\\"),
            '\t' => out.push_str("\\t"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            _ if c == quote => {
                out.push('\\');
                out.push(c);
            }
            _ if code < u32::from(ASCII_PRINTABLE_FIRST) || code == u32::from(ASCII_PRINTABLE_LAST) + 1 => {
                let _ = write!(out, "\\x{code:02x}");
            }
            _ if code < NON_ASCII || printable(c) => out.push(c),
            _ if code < BYTE_LIMIT => {
                let _ = write!(out, "\\x{code:02x}");
            }
            _ if code < BMP_LIMIT => {
                let _ = write!(out, "\\u{code:04x}");
            }
            _ => {
                let _ = write!(out, "\\U{code:08x}");
            }
        }
    }
    out.push(quote);
    out
}

/// Python's `repr` of a `bytes`.
pub fn repr_bytes(bytes: &[u8]) -> String {
    let quote = quote_for(bytes.contains(&b'\''), bytes.contains(&b'"'));
    let mut out = String::from("b");
    out.push(quote);
    for &byte in bytes {
        match byte {
            b'\\' => out.push_str("\\\\"),
            b'\t' => out.push_str("\\t"),
            b'\n' => out.push_str("\\n"),
            b'\r' => out.push_str("\\r"),
            _ if char::from(byte) == quote => {
                out.push('\\');
                out.push(quote);
            }
            ASCII_PRINTABLE_FIRST..=ASCII_PRINTABLE_LAST => out.push(char::from(byte)),
            _ => {
                let _ = write!(out, "\\x{byte:02x}");
            }
        }
    }
    out.push(quote);
    out
}

/// Python's `repr` of a float (the shortest digits that round-trip; exponent form below 1e-4 and from 1e16).
pub fn float_repr(x: f64) -> String {
    if x.is_nan() {
        return "nan".to_owned();
    }
    if x.is_infinite() {
        return if x > 0.0 { "inf" } else { "-inf" }.to_owned();
    }
    let sci = format!("{x:e}");
    let Some((mantissa, exp)) = sci.split_once('e') else {
        return sci;
    };
    let Ok(exp) = exp.parse::<i32>() else {
        return sci;
    };
    let (sign, mantissa) = mantissa.strip_prefix('-').map_or(("", mantissa), |m| ("-", m));
    let digits: String = mantissa.chars().filter(char::is_ascii_digit).collect();
    if (EXP_LOW..EXP_HIGH).contains(&exp) {
        return format!("{sign}{}", fixed(&digits, exp));
    }
    let tail = if digits.len() > 1 {
        format!(".{}", &digits[1..])
    } else {
        String::new()
    };
    let exp_sign = if exp < 0 { '-' } else { '+' };
    format!("{sign}{}{tail}e{exp_sign}{:02}", &digits[..1], exp.unsigned_abs())
}

/// The digits `d.ddd` times ten to `exp` in fixed notation, with at least one digit after the point.
fn fixed(digits: &str, exp: i32) -> String {
    let point = usize::try_from(exp + 1).unwrap_or(0);
    if exp < 0 {
        let zeros = "0".repeat(usize::try_from(-exp - 1).unwrap_or(0));
        return format!("0.{zeros}{digits}");
    }
    if digits.len() <= point {
        return format!("{digits}{}.0", "0".repeat(point - digits.len()));
    }
    format!("{}.{}", &digits[..point], &digits[point..])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn str_quotes_like_python() {
        assert_eq!(repr_str("x:GetAttribute(\"A\")"), "'x:GetAttribute(\"A\")'");
        assert_eq!(repr_str("it's"), "\"it's\"");
        assert_eq!(repr_str("a'b\"c"), "'a\\'b\"c'");
        assert_eq!(repr_str("a\nb\\"), "'a\\nb\\\\'");
        assert_eq!(repr_str("\u{1}"), "'\\x01'");
    }

    #[test]
    fn bytes_like_python() {
        assert_eq!(repr_bytes(b"--!strict\nlocal x = 1\n"), "b'--!strict\\nlocal x = 1\\n'");
        assert_eq!(repr_bytes(b"\xef\xbb\xbf--!strict\n"), "b'\\xef\\xbb\\xbf--!strict\\n'");
    }

    #[test]
    fn floats_like_python() {
        assert_eq!(float_repr(3.0), "3.0");
        assert_eq!(float_repr(1e16), "1e+16");
        assert_eq!(float_repr(1.5e-7), "1.5e-07");
        assert_eq!(float_repr(0.0001), "0.0001");
        assert_eq!(float_repr(123.25), "123.25");
        assert_eq!(float_repr(-2.5), "-2.5");
        assert_eq!(float_repr(1e15), "1000000000000000.0");
    }

    #[test]
    fn containers_like_python() {
        let tuple = Py::Tuple(vec![Py::str("a"), Py::Int(1)]);
        assert_eq!(tuple.repr(), "('a', 1)");
        assert_eq!(Py::Dict(vec![]).repr(), "{}");
        assert_eq!(Py::Dict(vec![(Py::str("k"), Py::str("4242"))]).repr(), "{'k': '4242'}");
        assert_eq!(Py::Bool(true).to_str(), "True");
    }
}
