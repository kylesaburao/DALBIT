//! Python's `json.dumps` in the three forms the tool needs: the digest form, `json.dumps(obj, sort_keys=True,
//! separators=(",", ":"))` with `ensure_ascii` (every digest of JSON), the manifest form, `json.dumps(obj,
//! sort_keys=True, indent=2)` with `ensure_ascii` (generate_numerics.py's manifest file), and a string with
//! `ensure_ascii=False` (the compiler's data arguments, generate.py `run_compiler`).

use std::collections::BTreeMap;
use std::fmt::Write as _;

use serde_json::Value;

use crate::py::float_repr;

/// The last code point `ensure_ascii` writes as itself (`~`), and the first (space).
const ASCII_LAST: u32 = 0x7e;
const ASCII_FIRST: u32 = 0x20;
/// Python's `json` names for the non-finite floats (`allow_nan`).
const INFINITY: &str = "Infinity";
const NEG_INFINITY: &str = "-Infinity";
const NAN: &str = "NaN";

/// `json.dumps(value, sort_keys=True, separators=(",", ":"))`, `ensure_ascii` on.
#[must_use]
pub fn dumps_sorted(value: &Value) -> String {
    let mut out = String::new();
    write_value(value, &mut out);
    out
}

/// The manifest form: `json.dumps(value, sort_keys=True, indent=2)`, `ensure_ascii` on (default separators with an
/// indent: `,` ends a line and `: ` follows a key; an empty container is `[]` or `{}`). No trailing newline.
#[must_use]
pub fn dumps_indented(value: &Value) -> String {
    let mut out = String::new();
    write_indented(value, 0, &mut out);
    out
}

/// One indent level, in spaces.
const INDENT: usize = 2;

fn write_indented(value: &Value, depth: usize, out: &mut String) {
    let inner = " ".repeat(INDENT * (depth + 1));
    let outer = " ".repeat(INDENT * depth);
    match value {
        Value::Array(items) if !items.is_empty() => {
            out.push_str("[\n");
            for (i, item) in items.iter().enumerate() {
                if i > 0 {
                    out.push_str(",\n");
                }
                out.push_str(&inner);
                write_indented(item, depth + 1, out);
            }
            out.push('\n');
            out.push_str(&outer);
            out.push(']');
        }
        Value::Object(map) if !map.is_empty() => {
            let mut keys: Vec<&String> = map.keys().collect();
            keys.sort();
            out.push_str("{\n");
            for (i, key) in keys.into_iter().enumerate() {
                if i > 0 {
                    out.push_str(",\n");
                }
                out.push_str(&inner);
                write_str(key, true, out);
                out.push_str(": ");
                if let Some(item) = map.get(key) {
                    write_indented(item, depth + 1, out);
                }
            }
            out.push('\n');
            out.push_str(&outer);
            out.push('}');
        }
        Value::Array(_) => out.push_str("[]"),
        Value::Object(_) => out.push_str("{}"),
        scalar => write_value(scalar, out),
    }
}

/// [`dumps_sorted`] of a string-to-string dict.
#[must_use]
pub fn dumps_map(map: &BTreeMap<String, String>) -> String {
    let mut out = String::from("{");
    for (i, (key, item)) in map.iter().enumerate() {
        if i > 0 {
            out.push(',');
        }
        write_str(key, true, &mut out);
        out.push(':');
        write_str(item, true, &mut out);
    }
    out.push('}');
    out
}

/// `json.dumps(text, ensure_ascii=False)`.
#[must_use]
pub fn dumps_str_unicode(text: &str) -> String {
    let mut out = String::new();
    write_str(text, false, &mut out);
    out
}

fn write_value(value: &Value, out: &mut String) {
    match value {
        Value::Null => out.push_str("null"),
        Value::Bool(true) => out.push_str("true"),
        Value::Bool(false) => out.push_str("false"),
        Value::Number(n) => match (n.as_i64(), n.as_u64(), n.as_f64()) {
            (Some(i), _, _) => out.push_str(&i.to_string()),
            (None, Some(u), _) => out.push_str(&u.to_string()),
            (None, None, Some(f)) => out.push_str(&float_text(f)),
            (None, None, None) => out.push_str(&n.to_string()),
        },
        Value::String(text) => write_str(text, true, out),
        Value::Array(items) => {
            out.push('[');
            for (i, item) in items.iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                write_value(item, out);
            }
            out.push(']');
        }
        Value::Object(map) => {
            let mut keys: Vec<&String> = map.keys().collect();
            keys.sort();
            out.push('{');
            for (i, key) in keys.into_iter().enumerate() {
                if i > 0 {
                    out.push(',');
                }
                write_str(key, true, out);
                out.push(':');
                if let Some(item) = map.get(key) {
                    write_value(item, out);
                }
            }
            out.push('}');
        }
    }
}

/// A float as `json` writes it: its `repr`, or the names of the non-finite values.
fn float_text(f: f64) -> String {
    if f.is_nan() {
        NAN.to_owned()
    } else if f.is_infinite() {
        if f > 0.0 { INFINITY } else { NEG_INFINITY }.to_owned()
    } else {
        float_repr(f)
    }
}

/// A JSON string: `"` and `\` escaped, the short escapes for `\b \f \n \r \t`, other controls as `\u00xx`; with
/// `ascii`, everything outside space to `~` too, as `\uxxxx` (a surrogate pair above the BMP).
fn write_str(text: &str, ascii: bool, out: &mut String) {
    out.push('"');
    for c in text.chars() {
        let code = u32::from(c);
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\u{8}' => out.push_str("\\b"),
            '\u{c}' => out.push_str("\\f"),
            _ if code < ASCII_FIRST || (ascii && code > ASCII_LAST) => {
                let mut units = [0u16; 2];
                for unit in c.encode_utf16(&mut units) {
                    let _ = write!(out, "\\u{unit:04x}");
                }
            }
            _ => out.push(c),
        }
    }
    out.push('"');
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    /// Expected texts from Python 3: `json.dumps(v, sort_keys=True, separators=(",", ":"))` and, for the last,
    /// `json.dumps(s, ensure_ascii=False)`.
    #[test]
    fn dumps_match_python() {
        assert_eq!(
            dumps_sorted(&json!({"b": [1, 2.5, null, true, 1e16], "a": "é\u{7f}😀\"\\\n\u{1}"})),
            r#"{"a":"\u00e9\u007f\ud83d\ude00\"\\\n\u0001","b":[1,2.5,null,true,1e+16]}"#
        );
        let map = BTreeMap::from([("z".to_owned(), "1".to_owned()), ("a#reads".to_owned(), "x".to_owned())]);
        assert_eq!(dumps_map(&map), r#"{"a#reads":"x","z":"1"}"#);
        assert_eq!(dumps_str_unicode("a\nb\u{7f}é\u{1f}"), "\"a\\nb\u{7f}é\\u001f\"");
    }

    /// Expected text from Python 3: `json.dumps(v, sort_keys=True, indent=2)`.
    #[test]
    fn the_indented_form_matches_python() {
        assert_eq!(
            dumps_indented(&json!({"b": [1, 2.5, [], {}], "a": {"é": null, "x": [true]}, "c": []})),
            "{\n  \"a\": {\n    \"x\": [\n      true\n    ],\n    \"\\u00e9\": null\n  },\n  \"b\": [\n    1,\n    2.5,\n    [],\n    {}\n  ],\n  \"c\": []\n}"
        );
        assert_eq!(dumps_indented(&json!({})), "{}");
    }

    /// The saved manifest is exactly what the manifest form writes for it (the guard a stamp relies on).
    #[test]
    fn the_real_manifest_round_trips() {
        let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .ancestors()
            .nth(3)
            .unwrap_or(std::path::Path::new("."));
        let text = std::fs::read_to_string(repo.join(crate::names::MANIFEST)).unwrap_or_else(|e| panic!("{e}"));
        let value: Value = serde_json::from_str(&text).unwrap_or_else(|e| panic!("{e}"));
        let again = format!("{}\n", dumps_indented(&value));
        let first = text.bytes().zip(again.bytes()).position(|(a, b)| a != b);
        assert!(
            again == text,
            "first differing byte {first:?}; lengths {} and {}",
            text.len(),
            again.len()
        );
    }
}
