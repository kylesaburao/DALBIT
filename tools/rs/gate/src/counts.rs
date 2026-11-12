//! The counts read from a file's own text, ported from code_quality_test.py: `count_literals` (literal-string name
//! accesses), `count_any_casts` (`:: any` casts) and `is_strict` (the first line is `--!strict`).

use crate::lex::{Kind, Token, tokens};

/// Methods whose first argument is a name (an attribute, a child, a class or a tag). Python's `NAME_METHODS`.
pub const NAME_METHODS: [&str; 9] = [
    "GetAttribute",
    "SetAttribute",
    "GetAttributeChangedSignal",
    "WaitForChild",
    "FindFirstChild",
    "FindFirstChildOfClass",
    "GetTagged",
    "GetInstanceAddedSignal",
    "GetInstanceRemovedSignal",
];
/// Tag methods called both ways: `inst:HasTag("T")` and `CollectionService:HasTag(inst, "T")`. Python's `TAG_METHODS`.
pub const TAG_METHODS: [&str; 3] = ["HasTag", "AddTag", "RemoveTag"];
/// Python's `NAME_FIELD`.
pub const NAME_FIELD: &str = "Name";
/// Python's `COMPARISONS`.
pub const COMPARISONS: [&str; 2] = ["==", "~="];
/// Python's `CAST`.
pub const CAST: &str = "::";
/// Python's `ANY_TYPE`.
pub const ANY_TYPE: &str = "any";
/// Python's `STRICT_DIRECTIVE`.
pub const STRICT_DIRECTIVE: &str = "--!strict";
/// Bytes `bytes.rstrip()` removes (ASCII whitespace).
const BYTES_SPACE: &[u8] = b" \t\n\r\x0b\x0c";

/// Python's `text in "([{"` for a symbol: one of the opening brackets (or a run of them, which no token is).
fn opens(text: &str) -> bool {
    !text.is_empty() && "([{".contains(text)
}

fn closes(text: &str) -> bool {
    !text.is_empty() && ")]}".contains(text)
}

/// The token starting the second argument of the call whose `(` is at `i`, or `None` (Python's `second_argument`).
fn second_argument(toks: &[Token], i: usize) -> Option<&Token> {
    let mut depth: i64 = 0;
    for j in i..toks.len() {
        let token = &toks[j];
        if token.kind != Kind::Other {
            continue;
        }
        if opens(&token.text) {
            depth += 1;
        } else if closes(&token.text) {
            depth -= 1;
            if depth == 0 {
                return None;
            }
        } else if token.text == "," && depth == 1 {
            return toks.get(j + 1);
        }
    }
    None
}

/// Whether the expression starting at token `j` is a name chain (`a.b[c].Name`) whose last field is `Name` (Python's
/// `chain_ends_in_name`).
fn chain_ends_in_name(toks: &[Token], mut j: usize) -> bool {
    let Some(first) = toks.get(j).filter(|t| t.kind == Kind::Name) else {
        return false;
    };
    let mut last = Some(first.text.as_str());
    j += 1;
    while j < toks.len() {
        let token = &toks[j];
        if token.text == "." && token.kind == Kind::Other && toks.get(j + 1).is_some_and(|t| t.kind == Kind::Name) {
            last = Some(toks[j + 1].text.as_str());
            j += 2;
        } else if token.text == "[" && token.kind == Kind::Other {
            let mut depth: i64 = 0;
            while j < toks.len() {
                if toks[j].is_op("[") {
                    depth += 1;
                } else if toks[j].is_op("]") {
                    depth -= 1;
                    if depth == 0 {
                        break;
                    }
                }
                j += 1;
            }
            last = None;
            j += 1;
        } else {
            break;
        }
    }
    let following = toks.get(j).filter(|t| t.kind == Kind::Other).map(|t| t.text.as_str());
    last == Some(NAME_FIELD) && !matches!(following, Some(":" | "("))
}

/// The file's literal-string name accesses (Python's `count_literals`).
pub fn count_literals(src: &str) -> u64 {
    count_literals_in(&tokens(src))
}

/// [`count_literals`] over tokens already read.
pub fn count_literals_in(toks: &[Token]) -> u64 {
    let mut count = 0;
    for (i, token) in toks.iter().enumerate() {
        let text = token.text.as_str();
        let is_method = NAME_METHODS.contains(&text) || TAG_METHODS.contains(&text);
        if token.kind == Kind::Name && i >= 1 && toks[i - 1].is_op(":") && is_method {
            let next = toks.get(i + 1);
            // inst:WaitForChild"X", or a call whose first argument (or a tag method's second) is a quoted string.
            let sugar = next.is_some_and(|t| t.kind == Kind::Str);
            let call = next.is_some_and(|t| t.is_op("("))
                && (toks.get(i + 2).is_some_and(|t| t.kind == Kind::Str)
                    || (TAG_METHODS.contains(&text)
                        && second_argument(toks, i + 1).is_some_and(|t| t.kind == Kind::Str)));
            if sugar || call {
                count += 1;
            }
        } else if token.kind == Kind::Other && COMPARISONS.contains(&text) && i >= 1 {
            let left = &toks[i - 1];
            let right = toks.get(i + 1);
            let field_first = right.is_some_and(|t| t.kind == Kind::Str)
                && left.is(Kind::Name, NAME_FIELD)
                && i >= 2
                && toks[i - 2].is_op(".");
            if field_first || (left.kind == Kind::Str && chain_ends_in_name(toks, i + 1)) {
                count += 1;
            }
        }
    }
    count
}

/// The file's `:: any` casts (Python's `count_any_casts`).
pub fn count_any_casts(src: &str) -> u64 {
    count_any_casts_in(&tokens(src))
}

/// [`count_any_casts`] over tokens already read.
pub fn count_any_casts_in(toks: &[Token]) -> u64 {
    let pairs = toks
        .windows(2)
        .filter(|w| w[0].is_op(CAST) && w[1].is(Kind::Name, ANY_TYPE));
    pairs.count() as u64
}

/// Whether the file's first line is the strict directive (bytes as read; a BOM in front means it isn't). Python's
/// `is_strict`.
pub fn is_strict(raw: &[u8]) -> bool {
    let first = raw.split(|&b| b == b'\n').next().unwrap_or_default();
    let end = first
        .iter()
        .rposition(|b| !BYTES_SPACE.contains(b))
        .map_or(0, |p| p + 1);
    &first[..end] == STRICT_DIRECTIVE.as_bytes()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn literal_counts() {
        assert_eq!(count_literals("CollectionService:HasTag(x, \"T\")"), 1);
        assert_eq!(count_literals("if \"A\" == x.Name:lower() then end"), 0);
        assert_eq!(count_any_casts("local v = (a :: any) + (b ::any)"), 2);
        assert!(is_strict(b"--!strict\r\nlocal x = 1\n"));
        assert!(!is_strict(b"\xef\xbb\xbf--!strict\n"));
    }
}
