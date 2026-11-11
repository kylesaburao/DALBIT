//! CPython 3.9's `json.loads` (strict, with its C scanner's rules), for the values and, above all, the error text:
//! a hold file or manifest that isn't JSON is reported in Python's own words, `<message>: line L column C (char P)`,
//! with positions counted in characters.

/// JSON's whitespace (`json.decoder.WHITESPACE`).
const WHITESPACE: [char; 4] = [' ', '\t', '\n', '\r'];
/// The byte-order mark `json.loads` refuses.
const BOM: char = '\u{feff}';
/// What stands in for a lone surrogate, which a Rust string can't hold.
const LONE_SURROGATE: char = char::REPLACEMENT_CHARACTER;
/// The named constants `json` accepts besides `null`, `true` and `false`.
const NAMED: [&str; 3] = ["NaN", "Infinity", "-Infinity"];
/// The digits of a `\u` escape.
const HEX_DIGITS: usize = 4;
/// A surrogate pair's second escape, `\uXXXX`, in characters.
const PAIR_ESCAPE: usize = 6;

/// A decoded value. An object keeps its pairs in order; [`Value::get`] gives the last value of a key, as a dict does.
#[derive(Debug, Clone, PartialEq)]
pub enum Value {
    /// `null`.
    Null,
    /// `true` or `false`.
    Bool(bool),
    /// A number, or NaN or an infinity, as its text.
    Number(String),
    /// A string.
    Str(String),
    /// An array.
    Array(Vec<Value>),
    /// An object's pairs.
    Object(Vec<(String, Value)>),
}

impl Value {
    /// An object's value for `key` (the last pair's), or None.
    pub fn get(&self, key: &str) -> Option<&Value> {
        match self {
            Value::Object(pairs) => pairs.iter().rev().find(|(k, _)| k == key).map(|(_, v)| v),
            _ => None,
        }
    }

    /// The string's text, or None.
    pub fn as_str(&self) -> Option<&str> {
        match self {
            Value::Str(text) => Some(text),
            _ => None,
        }
    }
}

/// `json.JSONDecodeError`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DecodeError {
    /// The message before the position.
    pub msg: String,
    /// The character index.
    pub pos: usize,
    /// The 1-based line.
    pub lineno: usize,
    /// The 1-based column.
    pub colno: usize,
}

impl std::fmt::Display for DecodeError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(
            f,
            "{}: line {} column {} (char {})",
            self.msg, self.lineno, self.colno, self.pos
        )
    }
}

/// A scan's failure: a value that isn't there (`StopIteration(idx)`), or an error.
enum Fail {
    Stop(usize),
    Error(DecodeError),
}

struct Scanner {
    s: Vec<char>,
}

impl Scanner {
    fn error(&self, msg: &str, pos: usize) -> Fail {
        Fail::Error(self.decode_error(msg, pos))
    }

    fn decode_error(&self, msg: &str, pos: usize) -> DecodeError {
        let before = &self.s[..pos.min(self.s.len())];
        let lineno = before.iter().filter(|c| **c == '\n').count() + 1;
        let colno = match before.iter().rposition(|c| *c == '\n') {
            Some(at) => pos - at,
            None => pos + 1,
        };
        DecodeError {
            msg: msg.to_owned(),
            pos,
            lineno,
            colno,
        }
    }

    fn at(&self, i: usize) -> Option<char> {
        self.s.get(i).copied()
    }

    fn skip_ws(&self, mut i: usize) -> usize {
        while self.at(i).is_some_and(|c| WHITESPACE.contains(&c)) {
            i += 1;
        }
        i
    }

    fn starts(&self, i: usize, word: &str) -> bool {
        word.chars().enumerate().all(|(k, c)| self.at(i + k) == Some(c))
    }

    fn scan_once(&self, idx: usize) -> Result<(Value, usize), Fail> {
        let Some(c) = self.at(idx) else {
            return Err(Fail::Stop(idx));
        };
        match c {
            '"' => return self.string(idx + 1).map(|(s, end)| (Value::Str(s), end)),
            '{' => return self.object(idx + 1),
            '[' => return self.array(idx + 1),
            _ => {}
        }
        for (word, value) in [
            ("null", Value::Null),
            ("true", Value::Bool(true)),
            ("false", Value::Bool(false)),
        ] {
            if self.starts(idx, word) {
                return Ok((value, idx + word.len()));
            }
        }
        if let Some(end) = self.number(idx) {
            return Ok((Value::Number(self.s[idx..end].iter().collect()), end));
        }
        for word in NAMED {
            if self.starts(idx, word) {
                return Ok((Value::Number(word.to_owned()), idx + word.len()));
            }
        }
        Err(Fail::Stop(idx))
    }

    /// `NUMBER_RE`'s match end at `idx`: `-?(0|[1-9]\d*)(\.\d+)?([eE][-+]?\d+)?`.
    fn number(&self, idx: usize) -> Option<usize> {
        let digit = |i: usize| self.at(i).is_some_and(|c| c.is_ascii_digit());
        let mut i = idx;
        if self.at(i) == Some('-') {
            i += 1;
        }
        match self.at(i) {
            Some('0') => i += 1,
            Some('1'..='9') => {
                i += 1;
                while digit(i) {
                    i += 1;
                }
            }
            _ => return None,
        }
        if self.at(i) == Some('.') && digit(i + 1) {
            i += 2;
            while digit(i) {
                i += 1;
            }
        }
        if matches!(self.at(i), Some('e' | 'E')) {
            let mut j = i + 1;
            if matches!(self.at(j), Some('-' | '+')) {
                j += 1;
            }
            if digit(j) {
                while digit(j) {
                    j += 1;
                }
                i = j;
            }
        }
        Some(i)
    }

    fn hex(&self, from: usize) -> Option<u32> {
        let mut value = 0;
        for k in 0..HEX_DIGITS {
            value = value * 16 + self.at(from + k)?.to_digit(16)?;
        }
        Some(value)
    }

    /// `scanstring`: the string after its opening quote at `end - 1`, and the index after its closing quote.
    fn string(&self, mut end: usize) -> Result<(String, usize), Fail> {
        let begin = end - 1;
        let mut out = String::new();
        loop {
            let mut next = end;
            let mut found = None;
            while let Some(c) = self.at(next) {
                if c == '"' || c == '\\' {
                    found = Some(c);
                    break;
                }
                if u32::from(c) <= 0x1f {
                    return Err(self.error("Invalid control character at", next));
                }
                next += 1;
            }
            let Some(c) = found else {
                return Err(self.error("Unterminated string starting at", begin));
            };
            out.extend(&self.s[end..next]);
            next += 1;
            if c == '"' {
                return Ok((out, next));
            }
            let Some(escape) = self.at(next) else {
                return Err(self.error("Unterminated string starting at", begin));
            };
            if escape != 'u' {
                end = next + 1;
                let decoded = match escape {
                    '"' | '\\' | '/' => escape,
                    'b' => '\u{8}',
                    'f' => '\u{c}',
                    'n' => '\n',
                    'r' => '\r',
                    't' => '\t',
                    _ => return Err(self.error("Invalid \\escape", end - 2)),
                };
                out.push(decoded);
                continue;
            }
            next += 1;
            end = next + HEX_DIGITS;
            if end >= self.s.len() {
                return Err(self.error("Invalid \\uXXXX escape", next - 1));
            }
            let Some(mut code) = self.hex(next) else {
                return Err(self.error("Invalid \\uXXXX escape", end - 5));
            };
            if (0xD800..0xDC00).contains(&code)
                && end + PAIR_ESCAPE < self.s.len()
                && self.at(end) == Some('\\')
                && self.at(end + 1) == Some('u')
            {
                let Some(low) = self.hex(end + 2) else {
                    return Err(self.error("Invalid \\uXXXX escape", end + PAIR_ESCAPE - 5));
                };
                if (0xDC00..0xE000).contains(&low) {
                    code = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00);
                    end += PAIR_ESCAPE;
                }
            }
            out.push(char::from_u32(code).unwrap_or(LONE_SURROGATE));
        }
    }

    fn object(&self, idx: usize) -> Result<(Value, usize), Fail> {
        let mut pairs = Vec::new();
        let mut idx = self.skip_ws(idx);
        if self.at(idx) == Some('}') {
            return Ok((Value::Object(pairs), idx + 1));
        }
        loop {
            if self.at(idx) != Some('"') {
                return Err(self.error("Expecting property name enclosed in double quotes", idx));
            }
            let (key, next) = self.string(idx + 1)?;
            idx = self.skip_ws(next);
            if self.at(idx) != Some(':') {
                return Err(self.error("Expecting ':' delimiter", idx));
            }
            idx = self.skip_ws(idx + 1);
            let (value, next) = self.scan_once(idx)?;
            pairs.push((key, value));
            idx = self.skip_ws(next);
            if self.at(idx) == Some('}') {
                return Ok((Value::Object(pairs), idx + 1));
            }
            if self.at(idx) != Some(',') {
                return Err(self.error("Expecting ',' delimiter", idx));
            }
            idx = self.skip_ws(idx + 1);
        }
    }

    fn array(&self, idx: usize) -> Result<(Value, usize), Fail> {
        let mut values = Vec::new();
        let mut idx = self.skip_ws(idx);
        if self.at(idx) == Some(']') {
            return Ok((Value::Array(values), idx + 1));
        }
        loop {
            let (value, next) = self.scan_once(idx)?;
            values.push(value);
            idx = self.skip_ws(next);
            if self.at(idx) == Some(']') {
                return Ok((Value::Array(values), idx + 1));
            }
            if self.at(idx) != Some(',') {
                return Err(self.error("Expecting ',' delimiter", idx));
            }
            idx = self.skip_ws(idx + 1);
        }
    }
}

/// `json.loads(text)`.
pub fn loads(text: &str) -> Result<Value, DecodeError> {
    let scanner = Scanner {
        s: text.chars().collect(),
    };
    let fail = |f: Fail| match f {
        Fail::Error(error) => error,
        Fail::Stop(pos) => scanner.decode_error("Expecting value", pos),
    };
    let as_error = |msg: &str, pos: usize| scanner.decode_error(msg, pos);
    if text.starts_with(BOM) {
        return Err(as_error("Unexpected UTF-8 BOM (decode using utf-8-sig)", 0));
    }
    let (value, end) = scanner.scan_once(scanner.skip_ws(0)).map_err(fail)?;
    let end = scanner.skip_ws(end);
    if end != scanner.s.len() {
        return Err(as_error("Extra data", end));
    }
    Ok(value)
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Messages from CPython 3.9's json.loads on the same texts.
    #[test]
    fn errors_match_python() {
        let cases: [(&str, &str); 30] = [
            ("", "Expecting value: line 1 column 1 (char 0)"),
            (" ", "Expecting value: line 1 column 2 (char 1)"),
            ("x", "Expecting value: line 1 column 1 (char 0)"),
            (
                "{",
                "Expecting property name enclosed in double quotes: line 1 column 2 (char 1)",
            ),
            ("[", "Expecting value: line 1 column 2 (char 1)"),
            ("[1", "Expecting ',' delimiter: line 1 column 3 (char 2)"),
            ("[1,", "Expecting value: line 1 column 4 (char 3)"),
            ("[1,]", "Expecting value: line 1 column 4 (char 3)"),
            ("[1 2]", "Expecting ',' delimiter: line 1 column 4 (char 3)"),
            ("{\"a\"", "Expecting ':' delimiter: line 1 column 5 (char 4)"),
            ("{\"a\":", "Expecting value: line 1 column 6 (char 5)"),
            ("{\"a\":1", "Expecting ',' delimiter: line 1 column 7 (char 6)"),
            (
                "{\"a\":1,",
                "Expecting property name enclosed in double quotes: line 1 column 8 (char 7)",
            ),
            (
                "{\"a\":1,}",
                "Expecting property name enclosed in double quotes: line 1 column 8 (char 7)",
            ),
            ("{\"a\" 1}", "Expecting ':' delimiter: line 1 column 6 (char 5)"),
            (
                "{1:2}",
                "Expecting property name enclosed in double quotes: line 1 column 2 (char 1)",
            ),
            ("\"abc", "Unterminated string starting at: line 1 column 1 (char 0)"),
            ("\"a\\x\"", "Invalid \\escape: line 1 column 3 (char 2)"),
            ("\"\\u12\"", "Invalid \\uXXXX escape: line 1 column 3 (char 2)"),
            ("\"\\u12zz\"", "Invalid \\uXXXX escape: line 1 column 3 (char 2)"),
            ("\"a\u{1}\"", "Invalid control character at: line 1 column 3 (char 2)"),
            ("{} x", "Extra data: line 1 column 4 (char 3)"),
            ("nul", "Expecting value: line 1 column 1 (char 0)"),
            ("-", "Expecting value: line 1 column 1 (char 0)"),
            ("1.", "Extra data: line 1 column 2 (char 1)"),
            ("\n\n  {\n\"a\": tru}", "Expecting value: line 4 column 6 (char 11)"),
            (
                "\u{feff}{}",
                "Unexpected UTF-8 BOM (decode using utf-8-sig): line 1 column 1 (char 0)",
            ),
            ("[\"\\u", "Invalid \\uXXXX escape: line 1 column 4 (char 3)"),
            ("\"\\", "Unterminated string starting at: line 1 column 1 (char 0)"),
            ("01", "Extra data: line 1 column 2 (char 1)"),
        ];
        for (text, message) in cases {
            assert_eq!(loads(text).unwrap_err().to_string(), message, "{text:?}");
        }
    }

    #[test]
    fn values_decode() {
        let value = loads("{\"suites\": [\"a\\u00e9\"], \"user\": 1, \"user\": \"b\", \"x\": [-Infinity, NaN, 1.5e3]}")
            .unwrap();
        assert_eq!(
            value.get("suites"),
            Some(&Value::Array(vec![Value::Str("a\u{e9}".to_owned())]))
        );
        assert_eq!(value.get("user"), Some(&Value::Str("b".to_owned())));
        assert_eq!(
            loads("[-]").unwrap_err().to_string(),
            "Expecting value: line 1 column 2 (char 1)"
        );
    }
}
