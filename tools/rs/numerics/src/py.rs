//! The Python semantics the check's results depend on, over JSON values: `==` (`1 == 1.0 == True`), `repr` and `str`
//! (in error messages), `str.strip`, iteration and subscripting of a decoded value, and reading a file as
//! `Path.read_text` does (UTF-8 with Python's error words, universal newlines).

use std::fs;
use std::path::Path;

use serde_json::Value;

use crate::error::{self, Error, Result};

/// Python's quotes for a `repr`: single by default, double when the text holds a single quote and no double quote.
const SINGLE: char = '\'';
const DOUBLE: char = '"';
/// The first code point outside ASCII, the last printable ASCII one (`~`) and the first (space).
const NON_ASCII: u32 = 0x80;
const ASCII_PRINTABLE_LAST: u32 = 0x7e;
const ASCII_PRINTABLE_FIRST: u32 = 0x20;
/// Code points a `repr` writes as `\xhh` (below this) or `\uhhhh` (below BMP_LIMIT), else `\Uhhhhhhhh`.
const BYTE_LIMIT: u32 = 0x100;
const BMP_LIMIT: u32 = 0x1_0000;
/// Non-ASCII ranges `str.isprintable` rejects (controls, format characters, separators other than space, private use,
/// unassigned planes); anything else outside ASCII is printed as is.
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
/// A float's `repr` is in exponent form below this decimal exponent and at or above EXP_HIGH.
const EXP_LOW: i32 = -4;
const EXP_HIGH: i32 = 16;
/// The information separators `str.isspace` counts besides Unicode's White_Space.
const SEPARATORS: [char; 4] = ['\u{1c}', '\u{1d}', '\u{1e}', '\u{1f}'];
/// The codec Python names in a decode error.
const CODEC: &str = "utf-8";
/// UTF-8's continuation bytes, and the bytes that start no sequence.
const CONTINUATION: std::ops::RangeInclusive<u8> = 0x80..=0xbf;
const NEVER_START: [u8; 2] = [0xc0, 0xc1];
const FIRST_INVALID: u8 = 0xf5;

/// Python's `repr(text)`.
#[must_use]
pub fn repr_str(text: &str) -> String {
    let quote = if text.contains(SINGLE) && !text.contains(DOUBLE) {
        DOUBLE
    } else {
        SINGLE
    };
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
            _ if code < ASCII_PRINTABLE_FIRST || (code > ASCII_PRINTABLE_LAST && code < NON_ASCII) => {
                out.push_str(&format!("\\x{code:02x}"));
            }
            _ if code >= NON_ASCII && UNPRINTABLE.iter().any(|&(lo, hi)| (lo..=hi).contains(&code)) => {
                out.push_str(&if code < BYTE_LIMIT {
                    format!("\\x{code:02x}")
                } else if code < BMP_LIMIT {
                    format!("\\u{code:04x}")
                } else {
                    format!("\\U{code:08x}")
                });
            }
            _ => out.push(c),
        }
    }
    out.push(quote);
    out
}

/// Python's `repr` of a float.
#[must_use]
pub fn float_repr(x: f64) -> String {
    if x.is_nan() {
        return "nan".to_owned();
    }
    if x.is_infinite() {
        return if x > 0.0 { "inf" } else { "-inf" }.to_owned();
    }
    let sign = if x.is_sign_negative() { "-" } else { "" };
    let sci = format!("{:e}", x.abs());
    let (mantissa, exponent) = sci.split_once('e').unwrap_or((sci.as_str(), "0"));
    let exponent: i32 = exponent.parse().unwrap_or(0);
    let digits: String = mantissa.chars().filter(char::is_ascii_digit).collect();
    let count = i32::try_from(digits.len()).unwrap_or(i32::MAX);
    if !(EXP_LOW..EXP_HIGH).contains(&exponent) {
        let (head, rest) = digits.split_at(1);
        let rest = if rest.is_empty() {
            String::new()
        } else {
            format!(".{rest}")
        };
        let esign = if exponent < 0 { '-' } else { '+' };
        return format!("{sign}{head}{rest}e{esign}{:02}", exponent.abs());
    }
    let body = if exponent < 0 {
        format!("0.{}{digits}", "0".repeat(usize::try_from(-exponent - 1).unwrap_or(0)))
    } else if exponent >= count - 1 {
        format!(
            "{digits}{}.0",
            "0".repeat(usize::try_from(exponent - count + 1).unwrap_or(0))
        )
    } else {
        let point = usize::try_from(exponent + 1).unwrap_or(0);
        format!("{}.{}", &digits[..point], &digits[point..])
    };
    format!("{sign}{body}")
}

/// Python's `repr` of a decoded JSON value (a dict in its key order).
#[must_use]
pub fn repr(value: &Value) -> String {
    match value {
        Value::Null => "None".to_owned(),
        Value::Bool(true) => "True".to_owned(),
        Value::Bool(false) => "False".to_owned(),
        Value::Number(n) => match (n.as_i64(), n.as_u64(), n.as_f64()) {
            (Some(i), _, _) => i.to_string(),
            (None, Some(u), _) => u.to_string(),
            (None, None, Some(f)) => float_repr(f),
            (None, None, None) => n.to_string(),
        },
        Value::String(text) => repr_str(text),
        Value::Array(items) => format!("[{}]", items.iter().map(repr).collect::<Vec<_>>().join(", ")),
        Value::Object(map) => {
            let pairs: Vec<String> = map
                .iter()
                .map(|(k, v)| format!("{}: {}", repr_str(k), repr(v)))
                .collect();
            format!("{{{}}}", pairs.join(", "))
        }
    }
}

/// Python's `str` of a decoded JSON value: a string's own text, else its `repr`.
#[must_use]
pub fn str_of(value: &Value) -> String {
    match value {
        Value::String(text) => text.clone(),
        other => repr(other),
    }
}

/// Python's `repr` of a list of string pairs (`[('a', 'b')]`).
#[must_use]
pub fn repr_pairs(pairs: &[(String, String)]) -> String {
    let items: Vec<String> = pairs
        .iter()
        .map(|(a, b)| format!("({}, {})", repr_str(a), repr_str(b)))
        .collect();
    format!("[{}]", items.join(", "))
}

/// Python's `repr` of a list of strings.
#[must_use]
pub fn repr_strs(items: &[&str]) -> String {
    format!("[{}]", items.iter().map(|s| repr_str(s)).collect::<Vec<_>>().join(", "))
}

/// A number as Python compares it: an int exactly, a float as itself (a bool is the int 0 or 1).
#[derive(Clone, Copy)]
enum Num {
    Int(i128),
    Float(f64),
}

fn num(value: &Value) -> Option<Num> {
    match value {
        Value::Bool(b) => Some(Num::Int(i128::from(*b))),
        Value::Number(n) => n
            .as_i64()
            .map(|i| Num::Int(i128::from(i)))
            .or_else(|| n.as_u64().map(|u| Num::Int(i128::from(u))))
            .or_else(|| n.as_f64().map(Num::Float)),
        _ => None,
    }
}

fn num_eq(a: Num, b: Num) -> bool {
    match (a, b) {
        (Num::Int(x), Num::Int(y)) => x == y,
        (Num::Float(x), Num::Float(y)) => x == y,
        (Num::Int(i), Num::Float(f)) | (Num::Float(f), Num::Int(i)) => int_eq_float(i, f),
    }
}

/// Python's exact int-to-float comparison.
fn int_eq_float(i: i128, f: f64) -> bool {
    if !f.is_finite() || f.fract() != 0.0 {
        return false;
    }
    // i128's range holds every finite integral f64 that can equal an i64 or u64; beyond it nothing is equal.
    let limit = 2f64.powi(127);
    f.abs() < limit && i == f as i128
}

/// Python's `a == b` on decoded JSON values.
#[must_use]
pub fn eq(a: &Value, b: &Value) -> bool {
    if let (Some(x), Some(y)) = (num(a), num(b)) {
        return num_eq(x, y);
    }
    match (a, b) {
        (Value::Null, Value::Null) => true,
        (Value::String(x), Value::String(y)) => x == y,
        (Value::Array(x), Value::Array(y)) => x.len() == y.len() && x.iter().zip(y).all(|(p, q)| eq(p, q)),
        (Value::Object(x), Value::Object(y)) => {
            x.len() == y.len() && x.iter().all(|(k, v)| y.get(k).is_some_and(|w| eq(v, w)))
        }
        _ => false,
    }
}

/// Python's type name of a decoded value, for its error words.
#[must_use]
pub fn type_name(value: &Value) -> &'static str {
    match value {
        Value::Null => "NoneType",
        Value::Bool(_) => "bool",
        Value::Number(n) if n.is_f64() => "float",
        Value::Number(_) => "int",
        Value::String(_) => "str",
        Value::Array(_) => "list",
        Value::Object(_) => "dict",
    }
}

/// `value[key]` for a dict with a string key: a `KeyError` when missing.
pub fn get<'a>(value: &'a Value, key: &str) -> Result<&'a Value> {
    match value {
        Value::Object(map) => map.get(key).ok_or_else(|| error::key(key)),
        Value::Array(_) => Err(error::type_error("list indices must be integers or slices, not str")),
        other => Err(error::type_error(&format!(
            "'{}' object is not subscriptable",
            type_name(other)
        ))),
    }
}

/// `value[key]` for any decoded key: a dict's string key, else a `KeyError` with the key's repr.
pub fn get_by<'a>(value: &'a Value, key: &Value) -> Result<&'a Value> {
    match (value, key) {
        (Value::Object(_), Value::String(name)) => get(value, name),
        (Value::Object(_), other) => Err(Error::Key(repr(other))),
        (other, _) => get(other, ""),
    }
}

/// What `for item in value` gives: a list's items, a dict's keys, a string's characters.
pub fn iter(value: &Value) -> Result<Vec<Value>> {
    match value {
        Value::Array(items) => Ok(items.clone()),
        Value::Object(map) => Ok(map.keys().map(|k| Value::String(k.clone())).collect()),
        Value::String(text) => Ok(text.chars().map(|c| Value::String(c.to_string())).collect()),
        other => Err(error::type_error(&format!(
            "'{}' object is not iterable",
            type_name(other)
        ))),
    }
}

/// `name in value`: a dict's key, a list's item, a substring.
pub fn contains(value: &Value, name: &str) -> Result<bool> {
    match value {
        Value::Object(map) => Ok(map.contains_key(name)),
        Value::Array(items) => Ok(items.iter().any(|item| item.as_str() == Some(name))),
        Value::String(text) => Ok(text.contains(name)),
        other => Err(error::type_error(&format!(
            "argument of type '{}' is not a container or iterable",
            type_name(other)
        ))),
    }
}

/// Whether Python's `str.isspace` holds for `c` (and so whether `\s` matches it).
#[must_use]
pub fn is_space(c: char) -> bool {
    c.is_whitespace() || SEPARATORS.contains(&c)
}

/// `text.strip()`.
#[must_use]
pub fn strip(text: &str) -> &str {
    text.trim_matches(is_space)
}

/// `bytes.decode("utf-8")`, with Python's `UnicodeDecodeError` words (a `ValueError`).
pub fn decode(bytes: Vec<u8>) -> Result<String> {
    String::from_utf8(bytes).map_err(|e| {
        let at = e.utf8_error().valid_up_to();
        let bytes = e.as_bytes();
        let byte = bytes.get(at).copied().unwrap_or(0);
        let reason = if e.utf8_error().error_len().is_none() {
            "unexpected end of data"
        } else if CONTINUATION.contains(&byte) || NEVER_START.contains(&byte) || byte >= FIRST_INVALID {
            "invalid start byte"
        } else {
            "invalid continuation byte"
        };
        Error::Value(format!(
            "'{CODEC}' codec can't decode byte 0x{byte:02x} in position {at}: {reason}"
        ))
    })
}

/// `path.read_bytes()`.
pub fn read_bytes(path: &Path) -> Result<Vec<u8>> {
    fs::read(path).map_err(|e| error::os(&e, Some(path)))
}

/// `path.read_text()`: UTF-8 with universal newlines (`\r\n` and a lone `\r` read as `\n`).
pub fn read_text(path: &Path) -> Result<String> {
    let text = decode(read_bytes(path)?)?;
    Ok(if text.contains('\r') {
        text.replace("\r\n", "\n").replace('\r', "\n")
    } else {
        text
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn reprs_match_python() {
        assert_eq!(repr_str("a"), "'a'");
        assert_eq!(repr_str("it's"), "\"it's\"");
        assert_eq!(repr_str("'\""), "'\\'\"'");
        assert_eq!(repr_str("a\\b\n\x01\u{7f}é\u{a0}"), "'a\\\\b\\n\\x01\\x7fé\\xa0'");
        assert_eq!(repr_pairs(&[("a".into(), "b".into())]), "[('a', 'b')]");
        assert_eq!(repr_strs(&[]), "[]");
        assert_eq!(repr_strs(&["x", "y"]), "['x', 'y']");
        assert_eq!(repr(&json!({"a": [1, 2.5, null, true]})), "{'a': [1, 2.5, None, True]}");
    }

    /// Values from Python's `repr(float)`.
    #[test]
    fn float_reprs_match_python() {
        let cases = [
            (1.0, "1.0"),
            (0.1, "0.1"),
            (-0.0, "-0.0"),
            (1e16, "1e+16"),
            (123_456_789_012_345.6, "123456789012345.6"),
            (1.5e-7, "1.5e-07"),
            (0.0001, "0.0001"),
            (2_349_929_157.0, "2349929157.0"),
            (193.952, "193.952"),
            (1.234_567_890_123_456_7e300, "1.2345678901234567e+300"),
        ];
        for (x, text) in cases {
            assert_eq!(float_repr(x), text, "{x}");
        }
    }

    #[test]
    fn equality_is_pythons() {
        assert!(eq(&json!(1), &json!(1.0)));
        assert!(eq(&json!(true), &json!(1)));
        assert!(!eq(&json!(1), &json!("1")));
        assert!(!eq(&json!(0.5), &json!(0)));
        assert!(eq(&json!({"a": [1, {"b": 2.0}]}), &json!({"a": [1.0, {"b": 2}]})));
        assert!(!eq(&json!({"a": 1}), &json!({"a": 1, "b": 2})));
        assert!(!eq(&json!([]), &json!({})));
    }

    #[test]
    fn decode_errors_use_pythons_words() {
        let fail = |bytes: &[u8]| decode(bytes.to_vec()).err().map(|e| e.to_string());
        assert_eq!(
            fail(b"a\xff").as_deref(),
            Some("'utf-8' codec can't decode byte 0xff in position 1: invalid start byte")
        );
        assert_eq!(
            fail(b"\xe2\x28").as_deref(),
            Some("'utf-8' codec can't decode byte 0xe2 in position 0: invalid continuation byte")
        );
        assert_eq!(
            fail(b"ab\xe2").as_deref(),
            Some("'utf-8' codec can't decode byte 0xe2 in position 2: unexpected end of data")
        );
    }
}
