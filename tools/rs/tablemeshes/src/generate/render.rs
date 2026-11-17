//! Luau table literals in StyLua's format (`stylua.toml`: tabs, 120 columns, double quotes): a table that fits on one
//! line within [`INLINE_WIDTH`] is written on one line, any other has one entry per line with a trailing comma. StyLua
//! keeps a multi-line table as written and breaks a single-line one only past 120 columns, so the text is stable under
//! `stylua --check`. Numbers are written by `dump::canon::number`, the one home of the number format.

use crate::dump::canon;

/// A single-line table's longest text, with its indentation (a tab counts four columns) and its key: well inside 120.
pub const INLINE_WIDTH: usize = 100;
/// What a tab counts as in StyLua's column width.
const TAB_WIDTH: usize = 4;
/// Luau's reserved words, which a table key can't be written bare.
const KEYWORDS: [&str; 21] = [
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil", "not", "or",
    "repeat", "return", "then", "true", "until", "while",
];

/// A Luau value.
#[derive(Clone, Debug, PartialEq)]
pub enum Node {
    /// A string.
    Str(String),
    /// A number.
    Num(f64),
    /// A boolean.
    Bool(bool),
    /// A table; an entry with no key is an array item.
    Table(Vec<(Option<String>, Node)>),
}

impl Node {
    /// A string value.
    #[must_use]
    pub fn str(text: &str) -> Self {
        Self::Str(text.to_owned())
    }

    /// An array of `items`.
    #[must_use]
    pub fn array(items: Vec<Node>) -> Self {
        Self::Table(items.into_iter().map(|n| (None, n)).collect())
    }

    /// A table of the `(key, value)` entries in order.
    #[must_use]
    pub fn map(entries: Vec<(&str, Node)>) -> Self {
        Self::Table(entries.into_iter().map(|(k, n)| (Some(k.to_owned()), n)).collect())
    }
}

/// A string as a Luau double-quoted literal: `"`, `\`, newline, carriage return and tab escaped, any other control
/// character as `\ddd`.
#[must_use]
pub fn quote(text: &str) -> String {
    let mut out = String::from("\"");
    for c in text.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c.is_control() => out.push_str(&format!("\\{:03}", u32::from(c))),
            c => out.push(c),
        }
    }
    out.push('"');
    out
}

fn is_identifier(key: &str) -> bool {
    let mut chars = key.chars();
    chars.next().is_some_and(|c| c.is_ascii_alphabetic() || c == '_')
        && chars.all(|c| c.is_ascii_alphanumeric() || c == '_')
        && !KEYWORDS.contains(&key)
}

/// A table key as written before ` = `: bare when it is an identifier, else `["..."]`.
#[must_use]
pub fn key(name: &str) -> String {
    if is_identifier(name) {
        name.to_owned()
    } else {
        format!("[{}]", quote(name))
    }
}

fn entry_prefix(entry_key: Option<&String>) -> String {
    entry_key.map_or_else(String::new, |k| format!("{} = ", key(k)))
}

/// The value on one line.
fn flat(node: &Node) -> Result<String, String> {
    Ok(match node {
        Node::Str(s) => quote(s),
        Node::Num(n) => canon::number(*n)?,
        Node::Bool(b) => b.to_string(),
        Node::Table(entries) if entries.is_empty() => "{}".to_owned(),
        Node::Table(entries) => {
            let parts: Result<Vec<String>, String> = entries
                .iter()
                .map(|(k, v)| Ok(format!("{}{}", entry_prefix(k.as_ref()), flat(v)?)))
                .collect();
            format!("{{ {} }}", parts?.join(", "))
        }
    })
}

/// The value as it follows its key (or `local x: T = `) of `prefix_len` columns, at `indent` tabs: on one line when it
/// fits, else a table with one entry per line.
pub fn render(node: &Node, indent: usize, prefix_len: usize) -> Result<String, String> {
    let line = flat(node)?;
    let Node::Table(entries) = node else {
        return Ok(line);
    };
    if entries.is_empty() || indent * TAB_WIDTH + prefix_len + line.len() <= INLINE_WIDTH {
        return Ok(line);
    }
    let pad = "\t".repeat(indent + 1);
    let mut out = String::from("{\n");
    for (k, v) in entries {
        let prefix = entry_prefix(k.as_ref());
        out.push_str(&format!("{pad}{prefix}{},\n", render(v, indent + 1, prefix.len())?));
    }
    out.push_str(&"\t".repeat(indent));
    out.push('}');
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn vec3() -> Node {
        Node::map(vec![
            ("x", Node::Num(1.0)),
            ("y", Node::Num(0.5)),
            ("z", Node::Num(-0.25)),
        ])
    }

    #[test]
    fn strings_are_escaped() {
        assert_eq!(quote("a\"b\\c\nd\te\u{1}"), "\"a\\\"b\\\\c\\nd\\te\\001\"");
        assert_eq!(quote("é"), "\"é\"");
    }

    #[test]
    fn keys_are_bare_only_when_identifiers() {
        assert_eq!(key("Piece1"), "Piece1");
        assert_eq!(key("Chopsticks/Left"), "[\"Chopsticks/Left\"]");
        assert_eq!(key("end"), "[\"end\"]");
        assert_eq!(key("1a"), "[\"1a\"]");
        assert_eq!(key(""), "[\"\"]");
    }

    #[test]
    fn a_small_table_is_one_line() {
        assert_eq!(render(&vec3(), 0, 0), Ok("{ x = 1, y = 0.5, z = -0.25 }".to_owned()));
        let rot = Node::array(vec![
            Node::array(vec![Node::Num(1.0), Node::Num(0.0)]),
            Node::array(vec![]),
        ]);
        assert_eq!(render(&rot, 0, 0), Ok("{ { 1, 0 }, {} }".to_owned()));
    }

    #[test]
    fn a_wide_table_is_one_entry_per_line_and_its_small_entries_stay_on_theirs() {
        let long = Node::str(&"w".repeat(60));
        let table = Node::map(vec![("a", long.clone()), ("v", vec3()), ("b", long)]);
        let text = render(&table, 1, 0).unwrap_or_default();
        let w = "w".repeat(60);
        assert_eq!(
            text,
            format!("{{\n\t\ta = \"{w}\",\n\t\tv = {{ x = 1, y = 0.5, z = -0.25 }},\n\t\tb = \"{w}\",\n\t}}")
        );
    }

    #[test]
    fn the_same_node_renders_the_same_text() {
        let table = Node::map(vec![("a", vec3()), ("b", Node::Bool(true))]);
        assert_eq!(render(&table, 0, 12), render(&table, 0, 12));
    }

    #[test]
    fn a_non_finite_number_is_an_error() {
        assert!(render(&Node::Num(f64::NAN), 0, 0).is_err());
    }
}
