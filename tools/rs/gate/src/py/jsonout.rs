//! Python's `json.dumps` as the gate uses it: `ensure_ascii`, the default separators, and `indent=1, sort_keys=True`
//! for the analyze dump.

use std::fmt::Write as _;

use super::json::{INFINITY, NAN, NEG_INFINITY, Value};
use super::repr::float_repr;

/// Python's `json.dumps(value)` (`ensure_ascii`, separators `", "` and `": "`).
pub fn dumps(value: &Value) -> String {
    let mut out = String::new();
    write_compact(value, &mut out);
    out
}

fn write_compact(value: &Value, out: &mut String) {
    match value {
        Value::Array(items) => {
            out.push('[');
            for (i, item) in items.iter().enumerate() {
                if i > 0 {
                    out.push_str(", ");
                }
                write_compact(item, out);
            }
            out.push(']');
        }
        Value::Object(pairs) => {
            out.push('{');
            for (i, (key, item)) in pairs.iter().enumerate() {
                if i > 0 {
                    out.push_str(", ");
                }
                write_string(key, out);
                out.push_str(": ");
                write_compact(item, out);
            }
            out.push('}');
        }
        scalar => write_scalar(scalar, out),
    }
}

/// Python's `json.dump(value, f, indent=1, sort_keys=True)` (no trailing newline).
pub fn dumps_indented_sorted(value: &Value) -> String {
    let mut out = String::new();
    write_indented(value, 1, &mut out);
    out
}

fn write_indented(value: &Value, depth: usize, out: &mut String) {
    let inner = " ".repeat(depth);
    let outer = " ".repeat(depth - 1);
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
            let _ = write!(out, "\n{outer}]");
        }
        Value::Object(pairs) if !pairs.is_empty() => {
            let mut sorted: Vec<&(String, Value)> = pairs.iter().collect();
            sorted.sort_by(|a, b| a.0.cmp(&b.0));
            out.push_str("{\n");
            for (i, (key, item)) in sorted.into_iter().enumerate() {
                if i > 0 {
                    out.push_str(",\n");
                }
                out.push_str(&inner);
                write_string(key, out);
                out.push_str(": ");
                write_indented(item, depth + 1, out);
            }
            let _ = write!(out, "\n{outer}}}");
        }
        Value::Array(_) => out.push_str("[]"),
        Value::Object(_) => out.push_str("{}"),
        scalar => write_scalar(scalar, out),
    }
}

fn write_scalar(value: &Value, out: &mut String) {
    match value {
        Value::Null => out.push_str("null"),
        Value::Bool(true) => out.push_str("true"),
        Value::Bool(false) => out.push_str("false"),
        Value::Int(n) => {
            let _ = write!(out, "{n}");
        }
        Value::Float(x) if x.is_nan() => out.push_str(NAN),
        Value::Float(x) if x.is_infinite() => out.push_str(if *x > 0.0 { INFINITY } else { NEG_INFINITY }),
        Value::Float(x) => out.push_str(&float_repr(*x)),
        Value::Str(text) => write_string(text, out),
        Value::Array(_) | Value::Object(_) => write_compact(value, out),
    }
}

/// A JSON string as Python's `ensure_ascii` encoder writes it.
pub fn write_string(text: &str, out: &mut String) {
    out.push('"');
    for c in text.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\u{8}' => out.push_str("\\b"),
            '\u{c}' => out.push_str("\\f"),
            ' '..='~' => out.push(c),
            _ => {
                let mut units = [0u16; 2];
                for unit in c.encode_utf16(&mut units) {
                    let _ = write!(out, "\\u{unit:04x}");
                }
            }
        }
    }
    out.push('"');
}

/// A JSON string literal of `text` (Python's `json.dumps(text)`).
pub fn dumps_str(text: &str) -> String {
    let mut out = String::new();
    write_string(text, &mut out);
    out
}
