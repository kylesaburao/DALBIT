//! The logger's summary: one `<key> <lost>` line per track it logged, `lost` its batches lost after its re-logs, or
//! negative when the track never loaded.

use regex::Regex;
use trackanalysis::error::{Error, Result};
use trackanalysis::py;

/// A summary line, stripped.
const SUMMARY_LINE: &str = r"^(\w+) (-?\d+)$";

/// What a summary reads as: each key's lost batches in first-seen order (a later line of a key replaces its value),
/// and the lines that don't read.
#[derive(Debug, Default, PartialEq, Eq)]
pub struct Summary {
    pub lost: Vec<(String, i64)>,
    pub unread: Vec<String>,
}

/// Reads a summary's text.
pub fn parse(text: &str) -> Result<Summary> {
    let re = Regex::new(SUMMARY_LINE).map_err(|e| Error(format!("summary pattern: {e}")))?;
    let mut summary = Summary::default();
    for line in py::splitlines(text) {
        let read = re
            .captures(py::strip(line))
            .and_then(|m| m[2].parse::<i64>().ok().map(|n| (m[1].to_owned(), n)));
        let Some((key, n)) = read else {
            summary.unread.push(line.to_owned());
            continue;
        };
        match summary.lost.iter_mut().find(|(k, _)| *k == key) {
            Some(entry) => entry.1 = n,
            None => summary.lost.push((key, n)),
        }
    }
    Ok(summary)
}

/// `text` quoted as Python's `repr` of a str quotes it.
pub fn repr(text: &str) -> String {
    let quote = if text.contains('\'') && !text.contains('"') {
        '"'
    } else {
        '\''
    };
    let mut out = String::from(quote);
    for c in text.chars() {
        match c {
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c == quote => {
                out.push('\\');
                out.push(c);
            }
            c if (c as u32) < 0x20 || c as u32 == 0x7f => out.push_str(&format!("\\x{:02x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push(quote);
    out
}

#[cfg(test)]
#[allow(clippy::unwrap_used)]
mod tests {
    use super::*;

    #[test]
    fn lines_read_in_first_seen_order_with_a_later_value_winning() {
        let s = parse("b 0\n  a 2  \nb -1\nnot a line\n\nc 3").unwrap_or_default();
        assert_eq!(s.lost, [("b".to_owned(), -1), ("a".to_owned(), 2), ("c".to_owned(), 3)]);
        assert_eq!(s.unread, ["not a line", ""]);
    }

    #[test]
    fn repr_quotes_as_python_does() {
        assert_eq!(repr("x 1 2"), "'x 1 2'");
        assert_eq!(repr("it's"), "\"it's\"");
        assert_eq!(repr("a'b\"c"), "'a\\'b\"c'");
        assert_eq!(repr("t\tb\\"), "'t\\tb\\\\'");
        assert_eq!(repr(""), "''");
    }
}
