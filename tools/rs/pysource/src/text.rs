//! Scans of a Python expression's text a drift test compares with the port's values when the expression is more than
//! [`crate::PyValue`] reads (a table of rows, a call): [`numbers`], every number literal outside its strings, and
//! [`strings`], every double-quoted string literal, each in order.

/// The quote that opens and closes a string literal [`strings`] reads.
const QUOTE: char = '"';

/// Every number literal in `text` outside its double-quoted string literals, in order (a leading minus kept); a digit
/// run that continues a name (`x2`, `FIN_R1`) isn't one.
#[must_use]
pub fn numbers(text: &str) -> Vec<f64> {
    let unquoted: String = text.split(QUOTE).step_by(2).collect::<Vec<_>>().join(" ");
    let mut out = Vec::new();
    let mut cur = String::new();
    let flush = |cur: &mut String, out: &mut Vec<f64>| {
        if let Ok(v) = cur.parse::<f64>() {
            out.push(v);
        }
        cur.clear();
    };
    let mut prev = ' ';
    for c in unquoted.chars() {
        let starts = c == '-' && !prev.is_ascii_alphanumeric() && prev != '_' && prev != ')';
        if c.is_ascii_digit() || (c == '.' && !cur.is_empty()) || (starts && cur.is_empty()) {
            if cur.is_empty() && (prev.is_ascii_alphabetic() || prev == '_') {
                prev = c;
                continue;
            }
            cur.push(c);
        } else {
            flush(&mut cur, &mut out);
        }
        prev = c;
    }
    flush(&mut cur, &mut out);
    out
}

/// Every double-quoted string literal in `text`, in order.
#[must_use]
pub fn strings(text: &str) -> Vec<String> {
    text.split(QUOTE).skip(1).step_by(2).map(str::to_owned).collect()
}
