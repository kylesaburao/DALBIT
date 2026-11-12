//! A file's measured record (Python's per-file dict) and its analyze record.

use crate::py::json::Value;

/// Python's `STRICT`.
pub const STRICT: &str = "strict";
/// Python's `LITERALS`.
pub const LITERALS: &str = "literals";
/// Python's `ANALYZE`.
pub const ANALYZE: &str = "analyze";
/// Python's `SELENE_ERRORS`.
pub const SELENE_ERRORS: &str = "selene_errors";
/// Python's `SELENE_WARNINGS`.
pub const SELENE_WARNINGS: &str = "selene_warnings";
/// Python's `STYLUA_HUNKS`.
pub const STYLUA_HUNKS: &str = "stylua_hunks";
/// Python's `ANY_CASTS`.
pub const ANY_CASTS: &str = "any_casts";
/// Python's `COUNTS`, in order.
pub const COUNTS: [&str; 6] = [
    LITERALS,
    ANALYZE,
    SELENE_ERRORS,
    SELENE_WARNINGS,
    STYLUA_HUNKS,
    ANY_CASTS,
];
/// [`STRICT`] then [`COUNTS`]: a baseline row's keys, in order.
pub const KEYS: [&str; 7] = [
    STRICT,
    LITERALS,
    ANALYZE,
    SELENE_ERRORS,
    SELENE_WARNINGS,
    STYLUA_HUNKS,
    ANY_CASTS,
];
/// Python's `TOO_COMPLEX`.
pub const TOO_COMPLEX: &str = "too-complex";
/// Python's `ANALYZE_FAILED`: a failed luau-lsp run's record starts with it.
pub const ANALYZE_FAILED: &str = "luau-lsp failed: ";

/// A file's analyze record.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Analyzed {
    /// The diagnostics on the file's own lines.
    Count(u64),
    /// luau-lsp reported the file too complex to typecheck ([`TOO_COMPLEX`]).
    TooComplex,
    /// The luau-lsp run failed: [`ANALYZE_FAILED`] and the reason.
    Failed(String),
    /// The file's own run timed out (Python's `None`).
    TimedOut,
}

impl Analyzed {
    /// True for a failed run (Python's `is_failed`).
    pub fn is_failed(&self) -> bool {
        matches!(self, Self::Failed(_))
    }

    /// The record as Python holds it: an int, `"too-complex"`, the failure text, or `None`.
    pub fn to_value(&self) -> Value {
        match self {
            Self::Count(n) => Value::Int(i128::from(*n)),
            Self::TooComplex => Value::Str(TOO_COMPLEX.to_owned()),
            Self::Failed(why) => Value::Str(why.clone()),
            Self::TimedOut => Value::Null,
        }
    }
}

/// A file's measured record (Python's dict of [`KEYS`]).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Record {
    /// The first line is `--!strict`.
    pub strict: bool,
    /// Literal-string name accesses.
    pub literals: u64,
    /// The analyze record.
    pub analyze: Analyzed,
    /// selene's errors.
    pub selene_errors: u64,
    /// selene's warnings.
    pub selene_warnings: u64,
    /// StyLua's hunks.
    pub stylua_hunks: u64,
    /// `:: any` casts.
    pub any_casts: u64,
}

impl Record {
    /// The value at `key` (one of [`KEYS`]), as Python holds it.
    pub fn get(&self, key: &str) -> Value {
        let int = |n: u64| Value::Int(i128::from(n));
        match key {
            STRICT => Value::Bool(self.strict),
            LITERALS => int(self.literals),
            ANALYZE => self.analyze.to_value(),
            SELENE_ERRORS => int(self.selene_errors),
            SELENE_WARNINGS => int(self.selene_warnings),
            STYLUA_HUNKS => int(self.stylua_hunks),
            _ => int(self.any_casts),
        }
    }

    /// The record as a dict of [`KEYS`] in order (Python's `dict(rec)`).
    pub fn to_value(&self) -> Value {
        Value::Object(KEYS.iter().map(|key| ((*key).to_owned(), self.get(key))).collect())
    }
}
