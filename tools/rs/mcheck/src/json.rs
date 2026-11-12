//! The JSON mcheck writes and the few fields it reads back. A line is written by [`Object`] with its keys in the
//! order they are added. Reads look for `"<key>":` with the key's quotes unescaped: inside a JSON string every quote
//! is escaped, so a key's pattern can't match inside a text value.

use std::fmt::Write as _;

/// A JSON object being written, keys in the order they are added.
#[derive(Debug)]
pub struct Object {
    text: String,
}

impl Default for Object {
    fn default() -> Self {
        Self::new()
    }
}

impl Object {
    /// An empty object.
    pub fn new() -> Self {
        Self {
            text: String::from("{"),
        }
    }

    fn key(&mut self, key: &str) {
        if self.text.len() > 1 {
            self.text.push(',');
        }
        push_string(&mut self.text, key);
        self.text.push(':');
    }

    /// Adds `key` with a string value.
    pub fn string(&mut self, key: &str, value: &str) -> &mut Self {
        self.key(key);
        push_string(&mut self.text, value);
        self
    }

    /// Adds `key` with an integer value.
    pub fn int(&mut self, key: &str, value: u64) -> &mut Self {
        self.key(key);
        // Writing to a String can't fail.
        let _ = write!(self.text, "{value}");
        self
    }

    /// The object's text as one line, ended by `\n`.
    pub fn line(&self) -> String {
        let mut line = String::with_capacity(self.text.len() + 2);
        line.push_str(&self.text);
        line.push_str("}\n");
        line
    }
}

/// Appends `value` as a JSON string, quoted, escaping quotes, backslashes and every control character.
pub fn push_string(out: &mut String, value: &str) {
    out.push('"');
    for c in value.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            '\u{8}' => out.push_str("\\b"),
            '\u{c}' => out.push_str("\\f"),
            c if c.is_control() && (c as u32) < 0x20 => {
                let _ = write!(out, "\\u{:04x}", c as u32);
            }
            c => out.push(c),
        }
    }
    out.push('"');
}

/// True when `line` (without its newline) looks like one whole object: `{` ... `}`.
pub fn is_object(line: &str) -> bool {
    line.starts_with('{') && line.ends_with('}')
}

/// The text just after `"<key>":` in `line`, at its first occurrence.
fn after_key<'a>(line: &'a str, key: &str) -> Option<&'a str> {
    let pattern = format!("\"{key}\":");
    line.find(&pattern).map(|at| &line[at + pattern.len()..])
}

/// The non-negative integer value of `key` in `line`, when it is one.
pub fn int_field(line: &str, key: &str) -> Option<u64> {
    let rest = after_key(line, key)?;
    let end = rest.find(|c: char| !c.is_ascii_digit()).unwrap_or(rest.len());
    let tail = &rest[end..];
    if end == 0 || !(tail.starts_with(',') || tail.starts_with('}')) {
        return None;
    }
    rest[..end].parse().ok()
}

/// The string value of `key` in `line` when it holds no escape (so its text is the value itself).
pub fn plain_string_field<'a>(line: &'a str, key: &str) -> Option<&'a str> {
    let rest = after_key(line, key)?.strip_prefix('"')?;
    let end = rest.find('"')?;
    let value = &rest[..end];
    (!value.contains('\\')).then_some(value)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_object_keeps_key_order_and_escapes() {
        let mut object = Object::new();
        object
            .string("id", "b4:1")
            .int("seq", 1)
            .string("text", "a \"q\" \\ \t \u{1}");
        assert_eq!(
            object.line(),
            "{\"id\":\"b4:1\",\"seq\":1,\"text\":\"a \\\"q\\\" \\\\ \\t \\u0001\"}\n"
        );
    }

    #[test]
    fn fields_read_back_and_text_cannot_fake_a_key() {
        let mut object = Object::new();
        object.string("id", "b4:7").string("writer", "b4").int("seq", 7);
        object.string("text", "\"seq\":99");
        let line = object.line();
        let line = line.trim_end();
        assert!(is_object(line));
        assert_eq!(int_field(line, "seq"), Some(7));
        assert_eq!(plain_string_field(line, "writer"), Some("b4"));
        assert_eq!(plain_string_field(line, "text"), None);
        assert_eq!(int_field("{\"seq\":12x}", "seq"), None);
    }
}
