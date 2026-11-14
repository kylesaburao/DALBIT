//! kit_reads.py: the fingerprint of the evaluated Kit values the show compiler reads.
//!
//! [`read_digests`] turns KitReads.evaluate's rows into `{read path: digest}`: sha256 of the value's canonical text and,
//! for each function it holds, NUL-joined, that function's source closure from Kit's text ([`function_closure`]), or
//! the whole Kit text when the closure can't be bounded (with a `PHASE kit read <path> hashes the whole Kit text:
//! <reason>` line). [`overall_digest`] is the digest of that map as JSON.
//!
//! Only Kit.luau's top level is parsed ([`statements`]): a statement starts at a token in column 0 other than a
//! closer, and statements that don't balance give up. A closure starts from `function Kit.a.b`'s statement and adds,
//! for each top-level local a statement in it names, its declarations and every statement that could write it; a
//! non-function statement in it that names Kit gives up. Where the Python iterates a set of statement indices to find
//! that statement, this port takes them in ascending order.

use std::collections::{BTreeMap, BTreeSet, HashMap};
use std::io::Write;
use std::sync::LazyLock;

use regex::Regex;
use serde_json::Value;

use crate::deps::sha256_hex;
use crate::error::{self, Error, Result};
use crate::names::keys;
use crate::py;
use crate::pyjson;
use crate::tokens::tokens;

/// Kit's name (kit_reads.py `KIT_NAME`).
const KIT_NAME: &str = "Kit";
/// The openers and their closers, and the tokens that continue a statement from column 0
/// (kit_reads.py `_OPENERS`, `_CLOSERS`, `_STATEMENT_CONTINUES`).
const OPENERS: [(&str, &str); 3] = [("(", ")"), ("{", "}"), ("[", "]")];
const CLOSERS: [&str; 3] = [")", "}", "]"];
const STATEMENT_CONTINUES: [&str; 7] = [")", "}", "]", "end", "else", "elseif", "until"];
/// The keywords and punctuation the statement forms are read by.
const LOCAL: &str = "local";
const FUNCTION: &str = "function";
const DOT: &str = ".";
const COLON: &str = ":";
const COMMA: &str = ",";
const ASSIGN: &str = "=";
const CALL_OPEN: &str = "(";
const CALL_CLOSE: &str = ")";
const GENERIC_OPEN: &str = "<";
/// How many of a statement's tokens a give-up reason shows.
const SHOWN_TOKENS: usize = 6;
/// The separator of a row's value and function sources in its digest.
const NUL: &str = "\0";
/// The function path form (kit_reads.py `_FUNCTION_PATH`, matched whole) and an identifier.
static FUNCTION_PATH: LazyLock<Option<Regex>> =
    LazyLock::new(|| Regex::new(r"\AKit(\.[A-Za-z_][A-Za-z0-9_]*)+\z").ok());
static IDENTIFIER: LazyLock<Option<Regex>> = LazyLock::new(|| Regex::new(r"\A[A-Za-z_][A-Za-z0-9_]*\z").ok());

/// Why a closure can't be bounded (kit_reads.py `Unbounded`), or an exception the Python doesn't catch there.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Fail {
    Unbounded(String),
    Uncaught(Error),
}

/// An `IndexError` the Python would raise on a statement too short for its form.
fn index_error() -> Fail {
    Fail::Uncaught(Error::Uncaught("IndexError: list index out of range".to_owned()))
}

fn unbounded<T>(reason: impl Into<String>) -> std::result::Result<T, Fail> {
    Err(Fail::Unbounded(reason.into()))
}

/// A statement: its tokens.
pub type Statement<'a> = Vec<&'a str>;

/// kit_reads.py `statements`: Kit's top-level statements.
pub fn statements(text: &str) -> std::result::Result<Vec<Statement<'_>>, Fail> {
    let mut result: Vec<Statement<'_>> = Vec::new();
    let mut depth: Vec<&str> = Vec::new();
    for token in tokens(text) {
        if token.line_start && !STATEMENT_CONTINUES.contains(&token.text) {
            if !depth.is_empty() {
                return unbounded(format!("unbalanced top-level statement before {}", token.text));
            }
            result.push(Vec::new());
        }
        let Some(current) = result.last_mut() else {
            return unbounded("Kit's text starts mid-statement");
        };
        current.push(token.text);
        if let Some((_, close)) = OPENERS.iter().find(|(open, _)| *open == token.text) {
            depth.push(close);
        } else if CLOSERS.contains(&token.text) && depth.pop() != Some(token.text) {
            return unbounded(format!("unbalanced top-level statement at {}", token.text));
        }
    }
    if !depth.is_empty() {
        return unbounded("unbalanced end of Kit's text");
    }
    Ok(result)
}

/// kit_reads.py `declared`: the top-level local names a statement declares.
pub fn declared<'a>(statement: &[&'a str]) -> std::result::Result<Vec<&'a str>, Fail> {
    if statement.first() != Some(&LOCAL) {
        return Ok(Vec::new());
    }
    let second = statement.get(1).ok_or_else(index_error)?;
    if *second == FUNCTION {
        return Ok(vec![*statement.get(2).ok_or_else(index_error)?]);
    }
    let mut names = Vec::new();
    let mut index = 1;
    while let Some(name) = statement.get(index) {
        names.push(*name);
        index += 1;
        if statement.get(index) == Some(&COLON) {
            while statement.get(index).is_some_and(|t| *t != COMMA && *t != ASSIGN) {
                index += 1;
            }
        }
        if statement.get(index) != Some(&COMMA) {
            break;
        }
        index += 1;
    }
    Ok(names)
}

/// kit_reads.py `_named`: the identifiers a statement names; a field after `.` or `:` isn't one.
fn named<'a>(statement: &[&'a str]) -> BTreeSet<&'a str> {
    let is_identifier = |t: &str| IDENTIFIER.as_ref().is_some_and(|re| re.is_match(t));
    statement
        .iter()
        .enumerate()
        .filter(|(i, t)| is_identifier(t) && (*i == 0 || !matches!(statement[i - 1], DOT | COLON)))
        .map(|(_, t)| *t)
        .collect()
}

fn is_function(statement: &[&str]) -> bool {
    statement.first() == Some(&FUNCTION) || statement.starts_with(&[LOCAL, FUNCTION])
}

/// `Kit.x = ...`, `function Kit.x` and `local ...` statements write only what they name on their left.
fn is_read_only_form(statement: &[&str]) -> bool {
    statement.first() == Some(&LOCAL)
        || statement.starts_with(&[FUNCTION, KIT_NAME])
        || statement.first() == Some(&KIT_NAME)
}

fn passes_bare(statement: &[&str], name: &str) -> bool {
    (1..statement.len().saturating_sub(1)).any(|i| {
        statement[i] == name
            && matches!(statement[i - 1], CALL_OPEN | COMMA)
            && matches!(statement[i + 1], CALL_CLOSE | COMMA)
    })
}

fn writes(statement: &[&str], name: &str) -> bool {
    named(statement).contains(name) && (!is_read_only_form(statement) || passes_bare(statement, name))
}

/// kit_reads.py `function_closure` over Kit's statements `every`: the tokens of `function <path>`'s statement and of
/// everything it needs, in Kit's order.
pub fn function_closure<'a>(every: &[Statement<'a>], path: &str) -> std::result::Result<Vec<&'a str>, Fail> {
    let head: Vec<&str> = path.split('.').collect();
    let form: Vec<&str> = head
        .iter()
        .flat_map(|piece| [*piece, DOT])
        .take(head.len() * 2 - 1)
        .collect();
    let mut root = Vec::new();
    for (index, statement) in every.iter().enumerate() {
        let slice = statement.get(1..).unwrap_or(&[]);
        let slice = &slice[..slice.len().min(form.len())];
        if statement.first() == Some(&FUNCTION) && slice == form.as_slice() {
            let next = statement.get(2 * head.len()).ok_or_else(index_error)?;
            if *next == CALL_OPEN || *next == GENERIC_OPEN {
                root.push(index);
            }
        }
    }
    if root.len() != 1 {
        return unbounded(format!("{} function statements for {path}", root.len()));
    }
    let assigns = Regex::new(&format!(r"(^|[^.\w]){}=[^=]", regex::escape(path)))
        .map_err(|e| Fail::Uncaught(Error::Uncaught(format!("re.error: {e}"))))?;
    for (index, statement) in every.iter().enumerate() {
        let joined = statement.concat();
        if !root.contains(&index) && joined.contains(path) && assigns.is_match(&joined) {
            return unbounded(format!("another statement assigns {path}"));
        }
    }
    let mut locals_at: HashMap<&str, Vec<usize>> = HashMap::new();
    for (index, statement) in every.iter().enumerate() {
        for name in declared(statement)? {
            locals_at.entry(name).or_default().push(index);
        }
    }
    let mut included: BTreeSet<usize> = root.iter().copied().collect();
    let mut pending = root;
    while let Some(at) = pending.pop() {
        for name in named(&every[at]) {
            let Some(declarations) = locals_at.get(name) else {
                continue;
            };
            if name == KIT_NAME {
                continue;
            }
            let writers = (0..every.len()).filter(|i| writes(&every[*i], name));
            for index in declarations.iter().copied().chain(writers) {
                if included.insert(index) {
                    pending.push(index);
                }
            }
        }
    }
    for index in &included {
        let statement = &every[*index];
        if !is_function(statement) && named(statement).contains(KIT_NAME) {
            let shown = statement[..statement.len().min(SHOWN_TOKENS)].join(" ");
            return unbounded(format!("{path} needs a statement computed from Kit values: {shown}"));
        }
    }
    Ok(included.iter().flat_map(|i| every[*i].iter().copied()).collect())
}

/// Kit's statements, parsed once for every function a check reads (the Python parses them per function).
pub struct KitText<'a> {
    whole: &'a str,
    every: std::result::Result<Vec<Statement<'a>>, Fail>,
}

impl<'a> KitText<'a> {
    /// `text` is Kit.luau's, `whole` every Kit source's, concatenated.
    #[must_use]
    pub fn new(text: &'a str, whole: &'a str) -> Self {
        Self {
            whole,
            every: statements(text),
        }
    }

    /// kit_reads.py `function_closure(text, path)`: the path's form first, then the statements, then the closure.
    pub fn closure(&self, path: &str) -> std::result::Result<Vec<&'a str>, Fail> {
        if !FUNCTION_PATH.as_ref().is_some_and(|re| re.is_match(path)) {
            return unbounded(format!("no function statement form for {path}"));
        }
        match &self.every {
            Ok(every) => function_closure(every, path),
            Err(fail) => Err(fail.clone()),
        }
    }

    /// kit_reads.py `function_text`: the closure's tokens space-joined, or the whole Kit text with a PHASE line.
    pub fn function_text(&self, path: &str, out: &mut dyn Write) -> Result<String> {
        match self.closure(path) {
            Ok(tokens) => Ok(tokens.join(" ")),
            Err(Fail::Unbounded(reason)) => {
                let line = format!("PHASE kit read {path} hashes the whole Kit text: {reason}");
                writeln!(out, "{line}")
                    .and_then(|()| out.flush())
                    .map_err(|e| error::os(&e, None))?;
                Ok(self.whole.to_owned())
            }
            Err(Fail::Uncaught(error)) => Err(error),
        }
    }
}

/// kit_reads.py `read_digests`: `{read path: sha256 of its value and function sources}` from KitReads.evaluate's rows.
pub fn read_digests(rows: &[Value], kit: &KitText<'_>, out: &mut dyn Write) -> Result<BTreeMap<String, String>> {
    let mut digests = BTreeMap::new();
    for row in rows {
        let mut parts = vec![text_of(py::get(row, keys::VALUE)?)?];
        for function in py::iter(py::get(row, keys::FUNCTIONS)?)? {
            parts.push(kit.function_text(&py::str_of(&function), out)?);
        }
        let path = text_of(py::get(row, keys::PATH)?)?;
        digests.insert(path, sha256_hex(parts.join(NUL).as_bytes()));
    }
    Ok(digests)
}

/// A value the Python joins or keys as a string.
fn text_of(value: &Value) -> Result<String> {
    value.as_str().map(str::to_owned).ok_or_else(|| {
        error::type_error(&format!(
            "sequence item 0: expected str instance, {} found",
            py::type_name(value)
        ))
    })
}

/// kit_reads.py `overall_digest`: sha256 of the reads map as sorted compact JSON.
#[must_use]
pub fn overall_digest(digests: &Value) -> String {
    sha256_hex(pyjson::dumps_sorted(digests).as_bytes())
}

#[cfg(test)]
mod tests {
    use super::*;

    const KIT: &str = "local Kit = {}\nlocal helper = 2\nlocal other = 3\nKit.A = 1\nfunction Kit.F.g(x)\n\treturn x * helper\nend\nfunction Kit.H(x)\n\treturn Kit.A + x\nend\nlocal bad = Kit.A\nfunction Kit.B()\n\treturn bad\nend\nhelper = 5\nreturn Kit\n";

    fn closure(path: &str) -> String {
        match KitText::new(KIT, KIT).closure(path) {
            Ok(tokens) => tokens.join(" "),
            Err(Fail::Unbounded(reason)) => format!("UNBOUNDED {reason}"),
            Err(Fail::Uncaught(e)) => format!("UNCAUGHT {e}"),
        }
    }

    /// Expected values from kit_reads.py on the same text: `" ".join(function_closure(KIT, path))`, or the
    /// `Unbounded` reason.
    #[test]
    fn closures_match_the_python() {
        assert_eq!(
            closure("Kit.F.g"),
            "local helper = 2 function Kit . F . g ( x ) return x * helper end helper = 5"
        );
        assert_eq!(closure("Kit.H"), "function Kit . H ( x ) return Kit . A + x end");
        assert_eq!(
            closure("Kit.B"),
            "UNBOUNDED Kit.B needs a statement computed from Kit values: local bad = Kit . A"
        );
        assert_eq!(closure("Kit.Z"), "UNBOUNDED 0 function statements for Kit.Z");
        assert_eq!(closure("Other.x"), "UNBOUNDED no function statement form for Other.x");
        let unbalanced = KitText::new("x = (\ny = 1\n", "");
        assert_eq!(
            unbalanced.closure("Kit.a").err(),
            Some(Fail::Unbounded("unbalanced top-level statement before y".to_owned()))
        );
    }

    #[test]
    fn declarations_match_the_python() {
        let decl = |text: &str| -> Vec<String> {
            let every = statements(text).unwrap_or_default();
            every
                .first()
                .map(|s| declared(s).unwrap_or_default())
                .unwrap_or_default()
                .into_iter()
                .map(str::to_owned)
                .collect()
        };
        assert_eq!(decl("local a: number, b = 1, 2"), ["a", "b"]);
        assert_eq!(decl("local function f() end"), ["f"]);
        assert_eq!(decl("Kit.x = 1"), Vec::<String>::new());
    }

    /// Expected digests from kit_reads.py `read_digests` and `overall_digest` on the same rows and text.
    #[test]
    fn digests_match_the_python() {
        let rows = serde_json::json!([
            {"path": "A", "value": "1", "functions": {}},
            {"path": "F.g", "value": "<function>", "functions": ["Kit.F.g"]},
            {"path": "B", "value": "<function>", "functions": ["Kit.B"]},
        ]);
        let mut out = Vec::new();
        let kit = KitText::new(KIT, "WHOLE");
        let digests =
            read_digests(rows.as_array().map_or(&[], Vec::as_slice), &kit, &mut out).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(
            String::from_utf8_lossy(&out),
            "PHASE kit read Kit.B hashes the whole Kit text: Kit.B needs a statement computed from Kit values: local bad = Kit . A\n"
        );
        let expected = [
            ("A", "6b86b273ff34fce19d6b804eff5a3f5747ada4eaa22f1d49c01e52ddb7875b4b"),
            ("B", "4369084d8cbccd9e88e3a9df84ba6e381f21604910813ad50c9b0e3e61a7df73"),
            (
                "F.g",
                "6434e9138af74cfa625a4114f26da760aa9a30951fb5921eed0de5be91941bcb",
            ),
        ];
        let got: Vec<(&str, &str)> = digests.iter().map(|(k, v)| (k.as_str(), v.as_str())).collect();
        assert_eq!(got, expected);
        let map = serde_json::to_value(&digests).unwrap_or(Value::Null);
        assert_eq!(
            overall_digest(&map),
            "a9e57ee8b88fb73c415101ec26305744fc3d25f95a32f9eb033087749b31b348"
        );
    }
}
