//! The raises the user accepted, [`EXCEPTIONS`]: a protected file (the hook denies every agent's write to it; only the
//! user changes it), read from the tree the gate measures. One raise per line, five fields separated by tabs: `<path>`,
//! `<key>`, `<from>`, `<to>` and the user's words with the date.
//!
//! `<key>` is one of the record's keys (`strict`, `literals`, `analyze`, `selene_errors`, `selene_warnings`,
//! `stylua_hunks`, `any_casts`); `<from>` and `<to>` are JSON values as the record holds them (`3`, `true`, `false`,
//! `"too-complex"`). A line applies to a file's key only while the base's value is `<from>`, and allows any value up to
//! `<to>`: once the raise lands the base holds the new value and the line no longer applies, so each accepted raise is
//! used once. A new file's base is strict with every count 0 (`<from>` `true` for `strict`, `0` for a count). Blank
//! lines and lines starting with `#` are skipped; any other line that isn't five non-empty fields with JSON values
//! stops the run.

use std::fs;
use std::io;
use std::path::Path;

use crate::error::GateError;
use crate::py::json::{Value, loads};
use crate::record::KEYS;

/// The file, relative to the repo root.
pub const EXCEPTIONS: &str = "studio/gates/code_quality_exceptions.txt";
/// Starts a comment line.
const COMMENT: char = '#';
/// Separates a line's fields.
const SEPARATOR: char = '\t';
/// The fields of a line.
const FIELDS: usize = 5;

/// One accepted raise.
#[derive(Debug, Clone, PartialEq)]
pub struct Exception {
    /// The file, repo-relative.
    pub path: String,
    /// The record key it raises.
    pub key: String,
    /// The base's value it applies to.
    pub from: Value,
    /// The highest value it allows.
    pub to: Value,
    /// The user's words.
    pub words: String,
}

/// The lines of `text`, or the first bad line's reason.
pub fn parse(text: &str) -> Result<Vec<Exception>, String> {
    let mut out = Vec::new();
    for (index, line) in text.lines().enumerate() {
        let number = index + 1;
        if line.trim().is_empty() || line.trim_start().starts_with(COMMENT) {
            continue;
        }
        let fields: Vec<&str> = line.split(SEPARATOR).map(str::trim).collect();
        if fields.len() != FIELDS || fields.iter().any(|f| f.is_empty()) {
            return Err(format!(
                "{EXCEPTIONS} line {number}: {FIELDS} tab-separated fields are needed: path, key, from, to, the \
                 user's words"
            ));
        }
        if !KEYS.contains(&fields[1]) {
            return Err(format!("{EXCEPTIONS} line {number}: {} is not a record key", fields[1]));
        }
        let value =
            |text: &str| loads(text).ok_or_else(|| format!("{EXCEPTIONS} line {number}: {text} is not a JSON value"));
        out.push(Exception {
            path: fields[0].to_owned(),
            key: fields[1].to_owned(),
            from: value(fields[2])?,
            to: value(fields[3])?,
            words: fields[4].to_owned(),
        });
    }
    Ok(out)
}

/// The file's lines in the tree at `repo`: none when it doesn't exist.
pub fn load(repo: &Path) -> Result<Vec<Exception>, GateError> {
    let path = repo.join(EXCEPTIONS);
    let text = match fs::read_to_string(&path) {
        Ok(text) => text,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(Vec::new()),
        Err(error) => return Err(GateError::io("read", &path, error)),
    };
    parse(&text).map_err(GateError::crash)
}

/// The line for `path`'s `key` whose `<from>` is the base's value `from`, if any.
pub fn find<'a>(all: &'a [Exception], path: &str, key: &str, from: &Value) -> Option<&'a Exception> {
    all.iter().find(|e| e.path == path && e.key == key && e.from == *from)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_lines_and_skips_comments() {
        let text = "# path\tkey\tfrom\tto\twords\n\nstudio/a/B.luau\tliterals\t2\t3\tthe user, 2026-11-18: \"yes\"\n";
        let all = parse(text).unwrap();
        assert_eq!(all.len(), 1);
        assert_eq!(all[0].from, Value::Int(2));
        assert_eq!(all[0].to, Value::Int(3));
        assert!(find(&all, "studio/a/B.luau", "literals", &Value::Int(2)).is_some());
        assert!(find(&all, "studio/a/B.luau", "literals", &Value::Int(1)).is_none());
        assert!(find(&all, "studio/a/B.luau", "any_casts", &Value::Int(2)).is_none());
    }

    #[test]
    fn refuses_bad_lines() {
        assert!(parse("studio/a/B.luau\tliterals\t2\t3\n").is_err());
        assert!(parse("studio/a/B.luau\tcolour\t2\t3\twords\n").is_err());
        assert!(parse("studio/a/B.luau\tliterals\ttwo\t3\twords\n").is_err());
        assert!(parse("studio/a/B.luau\tliterals\t2\t\twords\n").is_err());
    }
}
