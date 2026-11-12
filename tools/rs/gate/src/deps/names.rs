//! The names a file can look an instance up by ([`mentions`]): every name luau-lsp's checker can read from it, so an
//! instance named nothing in this set is never looked up by the file (the crate docs, "The analyze key").
//!
//! A Luau name is a maximal run of ASCII letters, digits and `_` in the source, so every run in the text (code,
//! strings and comments alike) is taken: no lexing decides what is code. A name that isn't such a run (a space, a
//! dash, a dot) can only be written as a string, so every constant string is taken too, decoded as Luau reads it, with
//! each of its `/`-separated parts (a string require walks its path one part at a time). An interpolated string's
//! expressions are read again from each `{`, so a string inside one counts.

use std::collections::BTreeSet;

use super::strings::{Literal, literal};
use crate::lex::{Kind, Token, tokens};

/// Separates the parts of a string require's path (and of `@game/...`).
const PATH_SEPARATOR: char = '/';
/// Starts an interpolated string's expression.
const INTERPOLATION_OPEN: char = '{';
/// Escapes the next character of a string.
const ESCAPE: char = '\\';

/// Whether `c` can be part of a Luau name.
fn is_name_char(c: char) -> bool {
    c.is_ascii_alphanumeric() || c == '_'
}

/// Every name `source` can make luau-lsp look up.
pub fn mentions(source: &str) -> BTreeSet<String> {
    let mut out = BTreeSet::new();
    for run in source.split(|c: char| !is_name_char(c)).filter(|r| !r.is_empty()) {
        out.insert(run.to_owned());
    }
    add_strings(&tokens(source), &mut out);
    out
}

/// Adds every constant string of `toks` and its path parts, reading an interpolated string's expressions again.
fn add_strings(toks: &[Token], out: &mut BTreeSet<String>) {
    for token in toks.iter().filter(|t| matches!(t.kind, Kind::Str | Kind::Long)) {
        match literal(token) {
            Some(Literal::Const(text)) => {
                out.extend(text.split(PATH_SEPARATOR).map(str::to_owned));
                out.insert(text);
            }
            Some(Literal::Interp) => {
                for start in expression_starts(&token.text) {
                    add_strings(&tokens(&token.text[start..]), out);
                }
            }
            Some(Literal::Bad) | None => {}
        }
    }
}

/// The byte offsets of each unescaped `{` in an interpolated string's contents.
fn expression_starts(text: &str) -> Vec<usize> {
    let mut starts = Vec::new();
    let mut escaped = false;
    for (i, c) in text.char_indices() {
        match (escaped, c) {
            (false, ESCAPE) => escaped = true,
            (false, INTERPOLATION_OPEN) => starts.push(i),
            _ => escaped = false,
        }
    }
    starts
}

#[cfg(test)]
mod tests {
    use super::*;

    fn has(source: &str, names: &[&str]) {
        let found = mentions(source);
        for name in names {
            assert!(found.contains(*name), "{name} missing from {found:?}");
        }
    }

    #[test]
    fn names_runs_and_strings() {
        has(
            "local a = script.Parent.Kit -- Hud\nlocal b = x[\"Two Words\"]",
            &["a", "script", "Parent", "Kit", "Hud", "x", "Two Words", "Two", "Words"],
        );
        has("require(\"./Lib/My-Mod\")", &["./Lib/My-Mod", ".", "Lib", "My-Mod"]);
        has("x:FindFirstChild(\"\\65b\")", &["Ab"]);
        assert!(!mentions("local a = 1").contains("b"));
    }

    #[test]
    fn interpolated_expressions_are_read() {
        has(
            "local s = `it's {x:FindFirstChild(\"A b\")} and {y[\"C-d\"]}`",
            &["A b", "C-d", "x", "y"],
        );
        has("local s = `\\{not} {z}`", &["z", "not"]);
    }
}
