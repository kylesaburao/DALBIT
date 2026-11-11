//! Python's `json` module as the gate uses it: `json.loads` (objects keep their key order, a repeated key keeps its
//! first place and its last value; `NaN` and `Infinity` are read) and `json.dumps` (`ensure_ascii`, the default
//! separators, and `indent=1, sort_keys=True` for the analyze dump), plus Python's `str()` of a decoded value.

pub use super::jsonout::{dumps, dumps_indented_sorted, dumps_str, write_string};
use super::repr::Py;

/// A decoded JSON value.
#[derive(Debug, Clone, PartialEq)]
pub enum Value {
    /// `null` (Python's `None`).
    Null,
    /// `true` or `false`.
    Bool(bool),
    /// An integer (Python keeps any size; one past `i128` is read as a float here).
    Int(i128),
    /// A number with a fraction or exponent, or `NaN` and the infinities.
    Float(f64),
    /// A string.
    Str(String),
    /// An array.
    Array(Vec<Value>),
    /// An object, in the order its keys first appeared.
    Object(Vec<(String, Value)>),
}

impl Value {
    /// The value at `key` of an object (`dict.get`), `None` for a missing key or a value that isn't an object.
    pub fn get(&self, key: &str) -> Option<&Value> {
        match self {
            Self::Object(pairs) => pairs.iter().find(|(k, _)| k == key).map(|(_, v)| v),
            _ => None,
        }
    }

    /// The text of a string value.
    pub fn as_str(&self) -> Option<&str> {
        match self {
            Self::Str(text) => Some(text),
            _ => None,
        }
    }

    /// The value as Python prints it (for `repr`, `str` and f-strings).
    pub fn to_py(&self) -> Py {
        match self {
            Self::Null => Py::None,
            Self::Bool(b) => Py::Bool(*b),
            Self::Int(n) => Py::Int(*n),
            Self::Float(x) => Py::Float(*x),
            Self::Str(text) => Py::Str(text.clone()),
            Self::Array(items) => Py::List(items.iter().map(Value::to_py).collect()),
            Self::Object(pairs) => Py::Dict(pairs.iter().map(|(k, v)| (Py::Str(k.clone()), v.to_py())).collect()),
        }
    }

    /// Python's `str(value)`.
    pub fn py_str(&self) -> String {
        self.to_py().to_str()
    }
}

/// JSON's whitespace, the only characters `json.loads` skips.
const JSON_SPACE: &[u8] = b" \t\n\r";
/// Python writes non-finite floats as these names.
pub(crate) const NAN: &str = "NaN";
pub(crate) const INFINITY: &str = "Infinity";
pub(crate) const NEG_INFINITY: &str = "-Infinity";

/// Python's `json.loads(text)`: the value, or `None` where Python raises `JSONDecodeError`.
pub fn loads(text: &str) -> Option<Value> {
    let mut parser = Parser {
        bytes: text.as_bytes(),
        pos: 0,
    };
    parser.skip_space();
    let value = parser.value()?;
    parser.skip_space();
    (parser.pos == parser.bytes.len()).then_some(value)
}

struct Parser<'a> {
    bytes: &'a [u8],
    pos: usize,
}

impl Parser<'_> {
    fn skip_space(&mut self) {
        while self.bytes.get(self.pos).is_some_and(|b| JSON_SPACE.contains(b)) {
            self.pos += 1;
        }
    }

    fn eat(&mut self, word: &str) -> bool {
        if self.bytes[self.pos..].starts_with(word.as_bytes()) {
            self.pos += word.len();
            return true;
        }
        false
    }

    fn value(&mut self) -> Option<Value> {
        match *self.bytes.get(self.pos)? {
            b'{' => self.object(),
            b'[' => self.array(),
            b'"' => self.string().map(Value::Str),
            _ if self.eat("null") => Some(Value::Null),
            _ if self.eat("true") => Some(Value::Bool(true)),
            _ if self.eat("false") => Some(Value::Bool(false)),
            _ if self.eat(NAN) => Some(Value::Float(f64::NAN)),
            _ if self.eat(INFINITY) => Some(Value::Float(f64::INFINITY)),
            _ if self.eat(NEG_INFINITY) => Some(Value::Float(f64::NEG_INFINITY)),
            _ => self.number(),
        }
    }

    fn object(&mut self) -> Option<Value> {
        self.pos += 1;
        let mut pairs: Vec<(String, Value)> = Vec::new();
        self.skip_space();
        if self.eat("}") {
            return Some(Value::Object(pairs));
        }
        loop {
            self.skip_space();
            if self.bytes.get(self.pos) != Some(&b'"') {
                return None;
            }
            let key = self.string()?;
            self.skip_space();
            if !self.eat(":") {
                return None;
            }
            self.skip_space();
            let value = self.value()?;
            match pairs.iter_mut().find(|(k, _)| *k == key) {
                Some(slot) => slot.1 = value,
                None => pairs.push((key, value)),
            }
            self.skip_space();
            if self.eat("}") {
                return Some(Value::Object(pairs));
            }
            if !self.eat(",") {
                return None;
            }
        }
    }

    fn array(&mut self) -> Option<Value> {
        self.pos += 1;
        let mut items = Vec::new();
        self.skip_space();
        if self.eat("]") {
            return Some(Value::Array(items));
        }
        loop {
            self.skip_space();
            items.push(self.value()?);
            self.skip_space();
            if self.eat("]") {
                return Some(Value::Array(items));
            }
            if !self.eat(",") {
                return None;
            }
        }
    }

    fn hex4(&mut self) -> Option<u32> {
        let digits = std::str::from_utf8(self.bytes.get(self.pos..self.pos + 4)?).ok()?;
        self.pos += 4;
        u32::from_str_radix(digits, 16).ok()
    }

    fn string(&mut self) -> Option<String> {
        self.pos += 1;
        let mut out = String::new();
        loop {
            let start = self.pos;
            while self
                .bytes
                .get(self.pos)
                .is_some_and(|&b| b != b'"' && b != b'\\' && b >= b' ')
            {
                self.pos += 1;
            }
            out.push_str(std::str::from_utf8(&self.bytes[start..self.pos]).ok()?);
            match *self.bytes.get(self.pos)? {
                b'"' => {
                    self.pos += 1;
                    return Some(out);
                }
                b'\\' => {
                    self.pos += 1;
                    self.escape(&mut out)?;
                }
                _ => return None,
            }
        }
    }

    fn escape(&mut self, out: &mut String) -> Option<()> {
        let c = *self.bytes.get(self.pos)?;
        self.pos += 1;
        let plain = match c {
            b'"' => '"',
            b'\\' => '\\',
            b'/' => '/',
            b'b' => '\u{8}',
            b'f' => '\u{c}',
            b'n' => '\n',
            b'r' => '\r',
            b't' => '\t',
            b'u' => return self.unicode(out),
            _ => return None,
        };
        out.push(plain);
        Some(())
    }

    /// A `\uXXXX` escape, joining a surrogate pair; a lone surrogate (which Python keeps) becomes U+FFFD.
    fn unicode(&mut self, out: &mut String) -> Option<()> {
        let high = self.hex4()?;
        let mut code = high;
        if (0xd800..0xdc00).contains(&high) && self.bytes[self.pos..].starts_with(b"\\u") {
            let save = self.pos;
            self.pos += 2;
            match self.hex4() {
                Some(low) if (0xdc00..0xe000).contains(&low) => {
                    code = 0x10000 + ((high - 0xd800) << 10) + (low - 0xdc00)
                }
                _ => self.pos = save,
            }
        }
        out.push(char::from_u32(code).unwrap_or(char::REPLACEMENT_CHARACTER));
        Some(())
    }

    fn number(&mut self) -> Option<Value> {
        let start = self.pos;
        let digits = |p: &mut Self| {
            let from = p.pos;
            while p.bytes.get(p.pos).is_some_and(u8::is_ascii_digit) {
                p.pos += 1;
            }
            p.pos - from
        };
        self.eat("-");
        if self.eat("0") {
        } else if self.bytes.get(self.pos).is_some_and(|b| (b'1'..=b'9').contains(b)) {
            digits(self);
        } else {
            return None;
        }
        let int_end = self.pos;
        if self.bytes.get(self.pos) == Some(&b'.') && self.bytes.get(self.pos + 1).is_some_and(u8::is_ascii_digit) {
            self.pos += 1;
            digits(self);
        }
        if matches!(self.bytes.get(self.pos), Some(b'e' | b'E')) {
            let save = self.pos;
            self.pos += 1;
            if matches!(self.bytes.get(self.pos), Some(b'+' | b'-')) {
                self.pos += 1;
            }
            if digits(self) == 0 {
                self.pos = save;
            }
        }
        let text = std::str::from_utf8(&self.bytes[start..self.pos]).ok()?;
        if self.pos == int_end {
            return Some(
                text.parse::<i128>()
                    .map_or_else(|_| Value::Float(text.parse().unwrap_or(f64::NAN)), Value::Int),
            );
        }
        text.parse::<f64>().ok().map(Value::Float)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn loads_keeps_order_and_python_quirks() {
        let v = loads(r#" {"b": 1, "a": [true, null, 2.5], "b": 3} "#).unwrap();
        assert_eq!(
            v,
            Value::Object(vec![
                ("b".into(), Value::Int(3)),
                (
                    "a".into(),
                    Value::Array(vec![Value::Bool(true), Value::Null, Value::Float(2.5)])
                ),
            ])
        );
        assert!(loads("NaN").is_some());
        assert!(loads("{} x").is_none());
        assert!(loads("").is_none());
        assert!(loads("01").is_none());
        assert_eq!(loads(r#""\u00e9\ud83d\ude00""#), Some(Value::Str("é😀".into())));
    }

    #[test]
    fn dumps_like_python() {
        let v = loads(r#"{"z": "é", "a": [1, {"k": null}]}"#).unwrap();
        assert_eq!(dumps(&v), r#"{"z": "\u00e9", "a": [1, {"k": null}]}"#);
        assert_eq!(
            dumps_indented_sorted(&v),
            "{\n \"a\": [\n  1,\n  {\n   \"k\": null\n  }\n ],\n \"z\": \"\\u00e9\"\n}"
        );
        assert_eq!(dumps_str("a\u{1}"), r#""a\u0001""#);
    }

    #[test]
    fn str_of_values() {
        let v = loads(r#"{"a": [1, "x"], "b": false}"#).unwrap();
        assert_eq!(v.py_str(), "{'a': [1, 'x'], 'b': False}");
    }
}
