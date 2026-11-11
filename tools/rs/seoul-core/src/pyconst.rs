//! `context_plan.py`'s constants as `seoul_plan.py` takes them (`CP["GROUND_Z"]`, `CP["M_PER_STUD"]`,
//! `CP["FALL_Z"]`), read from the file's text: a top-level `NAME = <expr>` line, its expression evaluated over numbers,
//! the names assigned before it, `+ - * /`, parentheses and `P["KEY"]`, the Plan.luau scalars `context_plan.plan_scalars`
//! reads (`^\t([A-Z_0-9]+) = (-?[0-9.]+),$` in `studio/build/Plan.luau`). Anything else in a needed expression is a
//! [`SeoulError::Constant`] naming its line: the value is then only known when Python runs.
//!
//! Each value carries the fingerprint of every line that decides it (its own, those of the names it reads, the
//! Plan.luau lines), so a node reading `GROUND_Z` rebuilds when `ALTITUDE_M`'s line changes.

use std::collections::BTreeMap;
use std::path::Path;

use cache::{Fingerprint, FingerprintBuilder};

use crate::error::{Result, SeoulError, read_text};

/// `context_plan.py` under the repo.
pub const CONTEXT_PLAN: &str = "studio/context/context_plan.py";
/// `Plan.luau` under the repo (`context_plan.PLAN_LUAU`).
pub const PLAN_LUAU: &str = "studio/build/Plan.luau";
/// The name `context_plan.py` holds the Plan.luau scalars under (`P = plan_scalars()`).
pub const PLAN_SCALARS: &str = "P";
/// The domain of a constant's fingerprint.
pub const CONSTANT_DOMAIN: &str = "seoul.context_plan.constant";
/// The constants `seoul_plan.py` reads.
pub const GROUND_Z: &str = "GROUND_Z";
/// Metres a stud.
pub const M_PER_STUD: &str = "M_PER_STUD";
/// The fall height.
pub const FALL_Z: &str = "FALL_Z";
/// How deep a name may chain to others before the reading gives up (a cycle can't happen in Python's order, so this
/// only bounds a malformed file).
const MAX_DEPTH: usize = 64;
/// A Plan.luau scalar line's start (one tab) and end.
const PLAN_INDENT: char = '\t';
/// A Plan.luau scalar line's end.
const PLAN_LINE_END: char = ',';

/// One read constant: its value and the fingerprint of the lines that decide it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PyConstant {
    /// The value.
    pub value: f64,
    /// The fingerprint.
    pub fingerprint: Fingerprint,
}

/// `context_plan.py`'s top-level assignments and Plan.luau's scalars, read once.
#[derive(Clone, Debug)]
pub struct ContextPlan {
    /// Each assignment: (line number from 1, name, expression text, the whole line), in file order.
    assignments: Vec<(usize, String, String, String)>,
    /// Plan.luau's scalars: name -> (value, line).
    scalars: BTreeMap<String, (f64, String)>,
}

impl ContextPlan {
    /// Reads both files under `repo`.
    pub fn load(repo: &Path) -> Result<Self> {
        Ok(Self::from_texts(
            &read_text(&repo.join(CONTEXT_PLAN))?,
            &read_text(&repo.join(PLAN_LUAU))?,
        ))
    }

    /// From the two texts.
    #[must_use]
    pub fn from_texts(context_plan: &str, plan_luau: &str) -> Self {
        let mut assignments = Vec::new();
        for (n, line) in context_plan.lines().enumerate() {
            if let Some((name, expr)) = assignment(line) {
                assignments.push((n + 1, name.to_owned(), expr.to_owned(), line.to_owned()));
            }
        }
        let mut scalars = BTreeMap::new();
        for line in plan_luau.lines() {
            if let Some((name, value)) = plan_scalar(line) {
                scalars.insert(name.to_owned(), (value, line.to_owned()));
            }
        }
        Self { assignments, scalars }
    }

    /// The module-level value of `name` (its last top-level assignment) with its fingerprint.
    pub fn constant(&self, name: &str) -> Result<PyConstant> {
        let at = self.assignments.len();
        let mut lines = Vec::new();
        let value = self.eval_name(name, at, &mut lines, 0)?;
        let mut fp = FingerprintBuilder::new(CONSTANT_DOMAIN).str(name);
        for line in &lines {
            fp = fp.str(line);
        }
        Ok(PyConstant {
            value,
            fingerprint: fp.finish(),
        })
    }

    /// The value of `name` as assigned before assignment `before` (an index into `assignments`).
    fn eval_name(&self, name: &str, before: usize, lines: &mut Vec<String>, depth: usize) -> Result<f64> {
        let err = |reason: String| SeoulError::Constant {
            name: name.to_owned(),
            reason,
        };
        if depth > MAX_DEPTH {
            return Err(err("its names chain too deep".to_owned()));
        }
        let found = self.assignments[..before]
            .iter()
            .enumerate()
            .rev()
            .find(|(_, a)| a.1 == name);
        let Some((i, (line_no, _, expr, line))) = found else {
            return Err(err("has no top-level assignment before its use".to_owned()));
        };
        lines.push(line.clone());
        let mut p = Expr {
            text: expr.as_bytes(),
            at: 0,
            plan: self,
            before: i,
            lines,
            depth,
        };
        let v = p
            .sum()
            .map_err(|why| err(format!("line {line_no} ({}): {why}", line.trim())))?;
        p.skip_space();
        if p.at != p.text.len() {
            return Err(err(format!(
                "line {line_no}: {:?} isn't a plain sum of numbers and names",
                line.trim()
            )));
        }
        Ok(v)
    }
}

/// A top-level `NAME = expr` line (an upper-case name at column 0, the expression without its comment).
fn assignment(line: &str) -> Option<(&str, &str)> {
    let (name, rest) = line.split_once('=')?;
    let name = name.trim_end();
    let upper = name
        .bytes()
        .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b'_');
    let first = name.bytes().next()?;
    if !upper || !(first.is_ascii_uppercase() || first == b'_') || rest.starts_with('=') {
        return None;
    }
    let expr = rest.split_once('#').map_or(rest, |(e, _)| e).trim();
    Some((name, expr))
}

/// A Plan.luau scalar line `\tNAME = -1.5,` (`plan_scalars`' pattern).
fn plan_scalar(line: &str) -> Option<(&str, f64)> {
    let body = line.strip_prefix(PLAN_INDENT)?.strip_suffix(PLAN_LINE_END)?;
    let (name, value) = body.split_once(" = ")?;
    let name_ok = !name.is_empty()
        && name
            .bytes()
            .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b'_');
    let digits = value.strip_prefix('-').unwrap_or(value);
    let value_ok = !digits.is_empty() && digits.bytes().all(|b| b.is_ascii_digit() || b == b'.');
    if !(name_ok && value_ok) {
        return None;
    }
    value.parse().ok().map(|v| (name, v))
}

/// A recursive-descent reader of one expression.
struct Expr<'a, 'l> {
    text: &'a [u8],
    at: usize,
    plan: &'a ContextPlan,
    before: usize,
    lines: &'l mut Vec<String>,
    depth: usize,
}

impl Expr<'_, '_> {
    fn skip_space(&mut self) {
        while self.text.get(self.at).is_some_and(u8::is_ascii_whitespace) {
            self.at += 1;
        }
    }

    fn peek(&mut self) -> Option<u8> {
        self.skip_space();
        self.text.get(self.at).copied()
    }

    /// sum := product (('+' | '-') product)*
    fn sum(&mut self) -> std::result::Result<f64, String> {
        let mut v = self.product()?;
        while let Some(op @ (b'+' | b'-')) = self.peek() {
            self.at += 1;
            let r = self.product()?;
            v = if op == b'+' { v + r } else { v - r };
        }
        Ok(v)
    }

    /// product := unary (('*' | '/') unary)*
    fn product(&mut self) -> std::result::Result<f64, String> {
        let mut v = self.unary()?;
        while let Some(op @ (b'*' | b'/')) = self.peek() {
            if self.text.get(self.at + 1) == Some(&op) {
                return Err("`**` and `//` aren't read".to_owned());
            }
            self.at += 1;
            let r = self.unary()?;
            v = if op == b'*' { v * r } else { v / r };
        }
        Ok(v)
    }

    /// unary := '-' unary | atom
    fn unary(&mut self) -> std::result::Result<f64, String> {
        if self.peek() == Some(b'-') {
            self.at += 1;
            return Ok(-self.unary()?);
        }
        self.atom()
    }

    /// atom := number | NAME | P["KEY"] | '(' sum ')'
    fn atom(&mut self) -> std::result::Result<f64, String> {
        match self.peek() {
            Some(b'(') => {
                self.at += 1;
                let v = self.sum()?;
                if self.peek() != Some(b')') {
                    return Err("an unclosed parenthesis".to_owned());
                }
                self.at += 1;
                Ok(v)
            }
            Some(b) if b.is_ascii_digit() || b == b'.' => {
                let start = self.at;
                while self
                    .text
                    .get(self.at)
                    .is_some_and(|b| b.is_ascii_digit() || *b == b'.' || *b == b'_')
                {
                    self.at += 1;
                }
                let lit: String = String::from_utf8_lossy(&self.text[start..self.at]).replace('_', "");
                lit.parse().map_err(|_| format!("{lit:?} isn't a number"))
            }
            Some(b) if b.is_ascii_alphabetic() || b == b'_' => {
                let start = self.at;
                while self
                    .text
                    .get(self.at)
                    .is_some_and(|b| b.is_ascii_alphanumeric() || *b == b'_')
                {
                    self.at += 1;
                }
                let name = String::from_utf8_lossy(&self.text[start..self.at]).into_owned();
                if name == PLAN_SCALARS && self.peek() == Some(b'[') {
                    return self.plan_scalar();
                }
                if !name
                    .bytes()
                    .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b'_')
                {
                    return Err(format!("{name} isn't a constant's name"));
                }
                self.plan
                    .eval_name(&name, self.before, self.lines, self.depth + 1)
                    .map_err(|e| e.to_string())
            }
            _ => Err("an operand is missing".to_owned()),
        }
    }

    /// `P["KEY"]`, from the `[`.
    fn plan_scalar(&mut self) -> std::result::Result<f64, String> {
        let rest = &self.text[self.at..];
        let close = rest
            .iter()
            .position(|&b| b == b']')
            .ok_or_else(|| "an unclosed P[".to_owned())?;
        let inner = String::from_utf8_lossy(&rest[1..close]).into_owned();
        let key = inner.trim().trim_matches('"').trim_matches('\'').to_owned();
        self.at += close + 1;
        let (v, line) = self
            .plan
            .scalars
            .get(&key)
            .ok_or_else(|| format!("Plan.luau has no scalar {key}"))?;
        self.lines.push(line.clone());
        Ok(*v)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const PLAN: &str = "return {\n\tZ_LOWER = 0,\n\tZ_MAIN = 20,\n}\n";
    const CP: &str = "P = plan_scalars()\nZ_MAIN = P[\"Z_MAIN\"]\nZ_LOWER = P[\"Z_LOWER\"]\n\
M_PER_STUD = 0.3\nALTITUDE_M = 600   # a comment\nGROUND_Z = -ALTITUDE_M / M_PER_STUD\n\
FLOOR = Z_MAIN - Z_LOWER\nFALL_Z = GROUND_Z - (45 + 2 * FLOOR)\n";

    #[test]
    fn reads_the_chain_as_python_evaluates_it() {
        let cp = ContextPlan::from_texts(CP, PLAN);
        assert_eq!(cp.constant(M_PER_STUD).unwrap().value, 0.3);
        assert_eq!(cp.constant(GROUND_Z).unwrap().value, -600.0 / 0.3);
        assert_eq!(cp.constant(FALL_Z).unwrap().value, -600.0 / 0.3 - 85.0);
    }

    #[test]
    fn a_line_that_decides_it_changes_its_fingerprint() {
        let a = ContextPlan::from_texts(CP, PLAN).constant(GROUND_Z).unwrap();
        let b = ContextPlan::from_texts(&CP.replace("# a comment", "# another"), PLAN)
            .constant(GROUND_Z)
            .unwrap();
        assert_eq!(a.value, b.value);
        assert_ne!(a.fingerprint, b.fingerprint);
        let c = ContextPlan::from_texts(CP, PLAN).constant(M_PER_STUD).unwrap();
        let d = ContextPlan::from_texts(&CP.replace("600", "601"), PLAN)
            .constant(M_PER_STUD)
            .unwrap();
        assert_eq!(c, d);
    }

    #[test]
    fn a_call_is_not_static() {
        let cp = ContextPlan::from_texts("X = max(1, 2)\n", PLAN);
        assert!(matches!(cp.constant("X"), Err(SeoulError::Constant { .. })));
        assert!(matches!(cp.constant("Y"), Err(SeoulError::Constant { .. })));
    }
}
