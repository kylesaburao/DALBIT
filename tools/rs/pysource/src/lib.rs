//! Test support for ports of Python tools (never a runtime dependency: the Rust tools must not read `.py` files once
//! the Python is gone). A Python module's top-level constants read from its text, so a drift test can fail when a
//! ported constant or derivation no longer matches its Python source: statements over several lines
//! (`TIER = dict(...)`), tuple targets (`FIN_R0, FIN_R1 = ...`), strings, tuples, `dict(...)`, `max`/`min` and
//! arithmetic ([`PyValue`]), over names the test binds ([`Binding`]: the Rust port's values, under the names the
//! expression writes, `RF.DEEP`), so a Python formula can be evaluated on the port's inputs and compared with the port's
//! result. [`PySource::expect`] checks a link the port follows by hand (`GLASS_T = ST.KIT_GLASS_T`) is still written that
//! way. A name assigned in an indented block isn't seen; one changed by an augmented assignment is an error.
//! [`class_attr`] reads a class body's `NAME = <literal>` line (`Role.FOOTING`). [`PySource::statement`],
//! [`PySource::expr`] and [`PySource::function_line`] give a statement's line and text for a check of where and how a
//! value is written, and [`numbers`] and [`strings`] scan an expression's literals in order.

mod parse;
mod scan;
mod text;

use std::fmt;
use std::path::Path;

pub use parse::{Binding, PyValue};
pub use scan::{Statement, split_commas};
pub use text::{numbers, strings};

/// A top-level function definition's first word.
const DEF: &str = "def ";

/// A value that can't be read, by file and name.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PySourceError {
    /// The file and name (`<file>:<NAME>`).
    pub name: String,
    /// Why.
    pub reason: String,
}

impl fmt::Display for PySourceError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "pysource: {}: {}", self.name, self.reason)
    }
}

impl std::error::Error for PySourceError {}

/// The crate's result.
pub type Result<T> = std::result::Result<T, PySourceError>;

/// One Python file's top-level assignments.
#[derive(Clone, Debug)]
pub struct PySource {
    /// The file, as given.
    file: String,
    /// Its text.
    text: String,
    /// Its statements, in file order.
    statements: Vec<Statement>,
}

impl PySource {
    /// Reads `file` (a path under `repo`).
    pub fn load(repo: &Path, file: &str) -> Result<Self> {
        let text = std::fs::read_to_string(repo.join(file)).map_err(|e| PySourceError {
            name: file.to_owned(),
            reason: e.to_string(),
        })?;
        Ok(Self::from_text(file, &text))
    }

    /// From the text of `file`.
    #[must_use]
    pub fn from_text(file: &str, text: &str) -> Self {
        Self {
            file: file.to_owned(),
            text: text.to_owned(),
            statements: scan::statements(text),
        }
    }

    /// The file.
    #[must_use]
    pub fn file(&self) -> &str {
        &self.file
    }

    /// The file's text.
    #[must_use]
    pub fn text(&self) -> &str {
        &self.text
    }

    /// The module-level statement that sets `name` last.
    pub fn statement(&self, name: &str) -> Result<&Statement> {
        self.assigned(name).map(|(s, _)| s)
    }

    /// The expression text `name` is given at module level (its part of a tuple target's right side), comments dropped
    /// and newlines as spaces.
    pub fn expr(&self, name: &str) -> Result<String> {
        self.assigned(name).map(|(_, e)| e)
    }

    /// The line (from 1) of the last top-level `def name(`, or `None`.
    #[must_use]
    pub fn function_line(&self, name: &str) -> Option<usize> {
        self.text
            .lines()
            .enumerate()
            .filter(|(_, l)| {
                l.strip_prefix(DEF)
                    .and_then(|rest| rest.strip_prefix(name))
                    .is_some_and(|r| r.starts_with('('))
            })
            .last()
            .map(|(i, _)| i + 1)
    }

    /// The error for `name` in this file.
    fn error(&self, name: &str, reason: impl Into<String>) -> PySourceError {
        PySourceError {
            name: format!("{}:{name}", self.file),
            reason: reason.into(),
        }
    }

    /// The module-level statement that sets `name` last, and the expression text it gives `name` (its part of a
    /// tuple target's right side).
    fn assigned(&self, name: &str) -> Result<(&Statement, String)> {
        let s = self
            .statements
            .iter()
            .rev()
            .find(|s| s.targets.iter().any(|t| t == name))
            .ok_or_else(|| self.error(name, "has no top-level assignment"))?;
        if s.augmented {
            return Err(self.error(name, format!("line {}: an augmented assignment isn't static", s.line)));
        }
        let k = s.targets.iter().position(|t| t == name).unwrap_or_default();
        if s.targets.len() == 1 {
            return Ok((s, s.expr.clone()));
        }
        let mut parts = scan::split_commas(&s.expr);
        if parts.len() == 1 {
            let inner = parts[0].strip_prefix('(').and_then(|p| p.strip_suffix(')'));
            parts = inner.map(scan::split_commas).unwrap_or(parts);
        }
        if parts.len() != s.targets.len() {
            return Err(self.error(
                name,
                format!("line {}: {} targets, {} values", s.line, s.targets.len(), parts.len()),
            ));
        }
        Ok((s, parts[k].to_owned()))
    }

    /// `name`'s module-level value, its expression read with `bindings` for the names it uses.
    pub fn value(&self, name: &str, bindings: &[Binding<'_>]) -> Result<PyValue> {
        let (s, expr) = self.assigned(name)?;
        parse::parse(&expr, bindings).map_err(|why| self.error(name, format!("line {}: {why}", s.line)))
    }

    /// `name`'s value when it is a number.
    pub fn number(&self, name: &str, bindings: &[Binding<'_>]) -> Result<f64> {
        match self.value(name, bindings)? {
            PyValue::Number(n) => Ok(n),
            other => Err(self.error(name, format!("is {other:?}, not a number"))),
        }
    }

    /// `name`'s value when it is a string.
    pub fn string(&self, name: &str) -> Result<String> {
        match self.value(name, &[])? {
            PyValue::Str(s) => Ok(s),
            other => Err(self.error(name, format!("is {other:?}, not a string"))),
        }
    }

    /// Ok when the expression `name` is given is `expected` (whitespace aside): a link of a derivation the port follows
    /// by hand. Anything else is an error naming both.
    pub fn expect(&self, name: &str, expected: &str) -> Result<()> {
        let (s, expr) = self.assigned(name)?;
        let squeeze = |t: &str| t.split_whitespace().collect::<String>();
        if squeeze(&expr) != squeeze(expected) {
            return Err(self.error(
                name,
                format!("line {}: is {expr:?}, where the port follows {expected:?}", s.line),
            ));
        }
        Ok(())
    }

    /// The literal a class body assigns `name` ([`class_attr`] on this file).
    pub fn class_attr(&self, class: &str, name: &str) -> Result<PyValue> {
        class_attr(&self.text, class, name).map_err(|why| self.error(&format!("{class}.{name}"), why))
    }
}

/// The literal `class <class>`'s body assigns `name` on a one-line `    NAME = <literal>` statement (its comment
/// dropped), the body being the blank or indented lines after the class line.
pub fn class_attr(text: &str, class: &str, name: &str) -> std::result::Result<PyValue, String> {
    let header = format!("class {class}");
    let mut lines = text.lines().skip_while(|l| !l.starts_with(&header));
    if lines.next().is_none() {
        return Err(format!("no class {class}"));
    }
    for line in lines.take_while(|l| l.is_empty() || l.starts_with(char::is_whitespace)) {
        let body = scan::statements(line.trim_start());
        if let Some(s) = body.iter().find(|s| s.targets.len() == 1 && s.targets[0] == name) {
            return parse::parse(&s.expr, &[]);
        }
    }
    Err(format!("class {class} assigns no {name}"))
}

impl PyValue {
    /// The number, or `None`.
    #[must_use]
    pub fn as_number(&self) -> Option<f64> {
        match self {
            Self::Number(n) => Some(*n),
            _ => None,
        }
    }

    /// The string, or `None`.
    #[must_use]
    pub fn as_str(&self) -> Option<&str> {
        match self {
            Self::Str(s) => Some(s),
            _ => None,
        }
    }

    /// A tuple's items, or `None`.
    #[must_use]
    pub fn items(&self) -> Option<&[PyValue]> {
        match self {
            Self::Tuple(v) => Some(v),
            _ => None,
        }
    }

    /// A dict's entry by key, or `None`.
    #[must_use]
    pub fn entry(&self, key: &str) -> Option<&PyValue> {
        match self {
            Self::Dict(v) => v.iter().find(|(k, _)| k == key).map(|(_, v)| v),
            _ => None,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const TEXT: &str = "TIER = dict(fin_d=3,\n            glass_in=3, lit=0.25)\nFIN_R0, FIN_R1 = 74.81, 75.6   # m\n\
ARRIVAL = (\"Arrival\", 270.0, \"x.y.001\")\nSET = 2 * SEAM_W / 10\nN = 1\nN += 1\nP, Q = (1, 2)\n\
class Role:\n    \"\"\"Names.\"\"\"\n    PAD = \"independent_foundation\"   # pads\n\n    FOOTING = \"portal_footing\"\n\
X = 1\n";

    #[test]
    fn reads_multi_line_dicts_tuple_targets_and_tuples() {
        let src = PySource::from_text("t.py", TEXT);
        let tier = src.value("TIER", &[]).unwrap();
        assert_eq!(tier.entry("glass_in").and_then(PyValue::as_number), Some(3.0));
        assert_eq!(src.number("FIN_R1", &[]).unwrap(), 75.6);
        assert_eq!(src.number("FIN_R0", &[]).unwrap(), 74.81);
        assert_eq!(src.number("Q", &[]).unwrap(), 2.0);
        let arrival = src.value("ARRIVAL", &[]).unwrap();
        assert_eq!(arrival.items().map(|i| i[1].as_number()), Some(Some(270.0)));
        assert!(src.number("N", &[]).is_err());
        assert!(src.number("SET", &[]).is_err());
        let seam = Binding {
            name: "SEAM_W",
            value: 0.1,
        };
        assert_eq!(src.number("SET", &[seam]).unwrap(), 2.0 * 0.1 / 10.0);
        assert!(src.number("MISSING", &[]).is_err());
    }

    #[test]
    fn reads_a_class_attribute() {
        let src = PySource::from_text("t.py", TEXT);
        assert_eq!(
            src.class_attr("Role", "FOOTING").unwrap(),
            PyValue::Str("portal_footing".into())
        );
        assert_eq!(
            src.class_attr("Role", "PAD").unwrap(),
            PyValue::Str("independent_foundation".into())
        );
        assert!(src.class_attr("Role", "X").is_err());
        assert!(src.class_attr("Other", "PAD").is_err());
    }

    #[test]
    fn reads_assignments_tuples_and_statements() {
        let text = "X = 1.5  # a comment\nA, B = 2.0, -3\nT = ((1.0, 2), (3.5, 4))\nS = (\"a\", 1.0,\n     \"b\")\n\
def f():\n    X = 9\nA: Tuple[float, ...] = (1.0,\n    2.0)\n";
        let src = PySource::from_text("t.py", text);
        assert_eq!(src.number("X", &[]).unwrap(), 1.5);
        assert_eq!(src.number("B", &[]).unwrap(), -3.0);
        assert_eq!(numbers(&src.expr("T").unwrap()), [1.0, 2.0, 3.5, 4.0]);
        let s = src.expr("S").unwrap();
        assert_eq!(strings(&s), ["a", "b"]);
        assert_eq!(numbers(&s), [1.0]);
        assert_eq!(numbers("x2 range(1, 13) -0.5"), [1.0, 13.0, -0.5]);
        assert_eq!(src.statement("S").unwrap().line, 4);
        assert_eq!(src.statement("S").unwrap().text, "S = (\"a\", 1.0,\n     \"b\")");
        assert_eq!(src.function_line("f"), Some(6));
        assert_eq!(src.function_line("g"), None);
        assert!(src.statement("Z").is_err());
        assert_eq!(numbers(&src.expr("A").unwrap()), [1.0, 2.0]);
        assert_eq!(src.statement("A").unwrap().line, 8);
    }

    #[test]
    fn expect_checks_a_link() {
        let src = PySource::from_text("t.py", "G_IN, G_T = ST.TIER[\"glass_in\"], ST.KIT_GLASS_T\n");
        assert!(src.expect("G_T", "ST.KIT_GLASS_T").is_ok());
        assert!(src.expect("G_IN", "ST.TIER[ \"glass_in\" ]").is_ok());
        assert!(src.expect("G_T", "ST.GLASS_T").is_err());
    }
}
