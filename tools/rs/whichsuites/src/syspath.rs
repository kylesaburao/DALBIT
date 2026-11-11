//! Python's import search path entries: the spans of `sys.path.insert(...)` and `sys.path.append(...)` calls. An entry
//! names where imports are looked up, not a file or folder the code reads, so the path literals and `join` calls inside
//! one are not reads; the modules actually imported from it are found by the import-by-stem rule.

use regex::Regex;

/// A call's opening and closing brackets.
const OPEN: u8 = b'(';
/// See [`OPEN`].
const CLOSE: u8 = b')';
/// The quotes a string literal opens with.
const QUOTES: [u8; 2] = *b"\"'";
/// The escape character inside a string literal.
const ESCAPE: u8 = b'\\';

/// The byte spans (start, end) of every call `call` matches in `text`, from the match's start to just past its closing
/// bracket (the end of the text when it has none). `call` ends with the call's opening bracket. Brackets inside string
/// literals don't count.
pub fn call_spans(call: &Regex, text: &str) -> Vec<(usize, usize)> {
    call.find_iter(text)
        .map(|m| (m.start(), close_of(text.as_bytes(), m.end())))
        .collect()
}

/// Just past the bracket that closes the one before `from`, or the text's end.
fn close_of(bytes: &[u8], from: usize) -> usize {
    let mut depth = 1usize;
    let mut quote: Option<u8> = None;
    let mut i = from;
    while i < bytes.len() {
        let b = bytes[i];
        match quote {
            Some(_) if b == ESCAPE => i += 1,
            Some(q) if b == q => quote = None,
            Some(_) => {}
            None if QUOTES.contains(&b) => quote = Some(b),
            None if b == OPEN => depth += 1,
            None if b == CLOSE => {
                depth -= 1;
                if depth == 0 {
                    return i + 1;
                }
            }
            None => {}
        }
        i += 1;
    }
    bytes.len()
}

/// Whether byte offset `at` lies inside one of `spans`.
pub fn inside(spans: &[(usize, usize)], at: usize) -> bool {
    spans.iter().any(|&(start, end)| start <= at && at < end)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::patterns::Patterns;

    #[test]
    fn spans_cover_each_call_to_its_closing_bracket() {
        let p = Patterns::new().unwrap();
        let text = "sys.path.insert(0, os.path.join(REPO, \"a)\", \"b\"))\nX = join(\"c\")\nsys.path.append(\"d\")";
        let spans = call_spans(&p.py_sys_path, text);
        let covered: Vec<&str> = spans.iter().map(|&(s, e)| &text[s..e]).collect();
        assert_eq!(
            covered,
            [
                "sys.path.insert(0, os.path.join(REPO, \"a)\", \"b\"))",
                "sys.path.append(\"d\")"
            ]
        );
        assert!(inside(&spans, text.find("\"b\"").unwrap()));
        assert!(!inside(&spans, text.find("join(\"c\")").unwrap()));
    }

    #[test]
    fn an_unclosed_call_runs_to_the_end() {
        let p = Patterns::new().unwrap();
        let text = "x\nsys.path.insert(0, (\"a\"";
        assert_eq!(call_spans(&p.py_sys_path, text), [(2, text.len())]);
    }
}
