//! Where a quoted name sits in a Python or sh file's code: whether a quoted Kit block name is on another object
//! ([`PyQuoted::on_another_object`]), so it names no Kit block, and the quoted parents a quoted key sits under
//! ([`PyQuoted::quoted_parents`]). Two positions are on another object:
//! - a value in a `dict(KEY="Name", ...)` name table: the table's data, under its own key;
//! - a subscript key (`base["Name"]`, `base.get("Name"`) on a bare name the file binds only by plain assignments
//!   (`base = ...`, `base += ...`) whose values, with every name of this file they use (its defs' bodies, its
//!   assignments' values, followed in turn), reach no Kit loader (`py_reads_kit`). A table built from another module's
//!   function is that module's; a base the file binds any other way (a parameter, a loop or `with` target, an import,
//!   a tuple target) can't be traced and stays a Kit read.
//!
//! A key in a subscript or `.get(` position has quoted parents when the expression right before its opener ends with
//! `["A"]` or `.get("A")`, read back while they continue (`x["A"].get("B")["Key"]` has A then B); a parent wrapped as
//! `(x.get("A") or {})`, a single operand or an empty dict, counts as `x.get("A")`. The reading stops at anything
//! else (a variable key, a call, another fallback, a line's start), keeping the parents read up to there.

use std::collections::{BTreeMap, BTreeSet};

use regex::Regex;

use crate::error::Error;
use crate::py::re::{compile, group};

/// A keyword argument's `NAME =` right before a value, at the end of the text before it on its line.
const KEYWORD_BEFORE: &str = r"(?:^|[^\w.])[A-Za-z_]\w*\s*=\s*$";
/// The name table's constructor a keyword value sits in.
const NAME_TABLE: &str = r"\bdict\s*$";
/// A subscript or `.get(` opening on a bare name (group 1) right before a key.
const SUBSCRIPT_BEFORE: &str = r"(?:^|[^\w.\])])([A-Za-z_]\w*)\s*(?:\[|\.get\s*\()\s*$";
/// What closes a subscript key, or follows a `.get(` key.
const SUBSCRIPT_AFTER: &str = r"^\s*[\],)]";
/// A key's opener at the end of the text before it: a subscript or a `.get(`.
const KEY_OPEN: &str = r"(?:\[|\.get\s*\()\s*$";
/// A quoted parent at the end of an expression: `["A"]` (group 1) or `.get("A")` (group 2).
const QUOTED_PARENT: &str = r#"(?:\[\s*["']([A-Za-z_]\w*)["']\s*\]|\.get\s*\(\s*["']([A-Za-z_]\w*)["']\s*\))\s*$"#;
/// The tail of a `(value or {})` at the end of an expression, from the `or` to the closing paren.
const EMPTY_FALLBACK: &str = r"\s+or\s*\{\s*\}\s*\)\s*$";
/// A single operand: a name, then attributes, subscripts and calls with no brackets inside them.
const OPERAND: &str = r"^\s*[A-Za-z_]\w*(?:\s*(?:\.\s*[A-Za-z_]\w*|\[[^\[\]()]*\]|\([^()\[\]]*\)))*\s*$";
/// A name.
const NAME: &str = r"[A-Za-z_]\w*";
/// A plain assignment's target (group 1) and the byte its value starts at (group 2's start).
const PLAIN: &str = r"(?m)^[ \t]*([A-Za-z_]\w*)[ \t]*(?::[^=\n]*)?(?:\*\*|//|>>|<<|[-+*/%&|^@])?=([^=]|$)";
/// Text whose names a binding other than a plain assignment binds (group 1): loop targets, `as` names, `global` and
/// `nonlocal` lists, imports, def and class names, walrus targets, tuple targets, parameters.
const OTHER_BINDINGS: [&str; 9] = [
    r"\bfor\s+([^\n]*?)\s+in\b",
    r"\bas\s+([A-Za-z_]\w*)",
    r"\b(?:global|nonlocal)\s+([^\n]*)",
    r"(?m)^\s*(?:from\s+\S+\s+)?import\s+([^\n]*)",
    r"\b(?:def|class)\s+([A-Za-z_]\w*)",
    r"([A-Za-z_]\w*)\s*:=",
    r"(?m)^[ \t]*([^=\n#(\[{]*,[^=\n#]*?)(?:\*\*|//|>>|<<|[-+*/%&|^@])?=(?:[^=]|$)",
    r"(?s)\bdef\s+\w+\s*\(([^)]*)\)",
    r"\blambda\b([^:\n]*):",
];
/// A def's head: its indent (group 1) and name (group 2).
const DEF_HEAD: &str = r"(?m)^([ \t]*)def\s+([A-Za-z_]\w*)\b";

/// The patterns, compiled once for a scan.
pub struct PyQuoted {
    keyword_before: Regex,
    name_table: Regex,
    subscript_before: Regex,
    subscript_after: Regex,
    key_open: Regex,
    quoted_parent: Regex,
    empty_fallback: Regex,
    operand: Regex,
    name: Regex,
    plain: Regex,
    other: Vec<Regex>,
    def_head: Regex,
}

/// One file's bindings, read once when a subscript needs them.
pub struct PyIndex {
    /// Each name's plain assignments' values.
    plain: BTreeMap<String, Vec<String>>,
    /// Names bound any other way.
    other: BTreeSet<String>,
    /// Each def's text, by name.
    defs: BTreeMap<String, String>,
}

impl PyQuoted {
    /// Compiles the patterns.
    pub fn new() -> Result<Self, Error> {
        let c = |text: &str| compile(text).map_err(Error::Pattern);
        Ok(Self {
            keyword_before: c(KEYWORD_BEFORE)?,
            name_table: c(NAME_TABLE)?,
            subscript_before: c(SUBSCRIPT_BEFORE)?,
            subscript_after: c(SUBSCRIPT_AFTER)?,
            key_open: c(KEY_OPEN)?,
            quoted_parent: c(QUOTED_PARENT)?,
            empty_fallback: c(EMPTY_FALLBACK)?,
            operand: c(OPERAND)?,
            name: c(NAME)?,
            plain: c(PLAIN)?,
            other: OTHER_BINDINGS.iter().map(|p| c(p)).collect::<Result<_, _>>()?,
            def_head: c(DEF_HEAD)?,
        })
    }

    /// Whether the quoted name at `at` (its quotes included) in `code` is on another object; `index` holds the
    /// file's bindings once read.
    pub fn on_another_object(
        &self,
        code: &str,
        at: (usize, usize),
        loader: &Regex,
        index: &mut Option<PyIndex>,
    ) -> bool {
        let line_start = code[..at.0].rfind('\n').map_or(0, |n| n + 1);
        let (line_before, after) = (&code[line_start..at.0], &code[at.1..]);
        if self.keyword_before.is_match(line_before)
            && let Some(open) = innermost_open(&code[..at.0])
            && self
                .name_table
                .is_match(&code[code[..open].rfind('\n').map_or(0, |n| n + 1)..open])
        {
            return true;
        }
        let Some(base) = self.subscript_before.captures(line_before) else {
            return false;
        };
        if !self.subscript_after.is_match(after) {
            return false;
        }
        let index = index.get_or_insert_with(|| self.index(code));
        self.traced_off_kit(index, group(&base, 1), loader)
    }

    /// The quoted parents of the quoted key at `at` (its quotes included) in `code`, outermost first; None when it
    /// isn't in a subscript or `.get(` position or no quoted parent is read.
    pub fn quoted_parents(&self, code: &str, at: (usize, usize)) -> Option<Vec<String>> {
        let line_start = code[..at.0].rfind('\n').map_or(0, |n| n + 1);
        let before = &code[line_start..at.0];
        let opener = self.key_open.find(before)?;
        if !self.subscript_after.is_match(&code[at.1..]) {
            return None;
        }
        let mut rest = &before[..opener.start()];
        let mut parents = Vec::new();
        loop {
            if let Some(m) = self.quoted_parent.captures(rest) {
                parents.push(m.get(1).or_else(|| m.get(2)).map_or("", |n| n.as_str()).to_owned());
                rest = &rest[..m.get(0).map_or(0, |whole| whole.start())];
            } else if let Some(inner) = self.fallback_operand(rest) {
                rest = inner;
            } else {
                break;
            }
        }
        parents.reverse();
        (!parents.is_empty()).then_some(parents)
    }

    /// The operand of a `(value or {})` that ends `text`, when it is a single operand in parentheses that open no
    /// call.
    fn fallback_operand<'c>(&self, text: &'c str) -> Option<&'c str> {
        let tail = self.empty_fallback.find(text)?;
        let close = text.trim_end().len() - 1;
        let open = innermost_open(&text[..close])?;
        let inner = &text[open + 1..tail.start()];
        let head = text[..open].trim_end();
        let call = head.ends_with(|c: char| c.is_alphanumeric() || c == '_' || c == ')' || c == ']');
        (!call && self.operand.is_match(inner)).then_some(inner)
    }

    /// The file's bindings.
    fn index(&self, code: &str) -> PyIndex {
        let mut plain: BTreeMap<String, Vec<String>> = BTreeMap::new();
        for m in self.plain.captures_iter(code) {
            let value_start = m.get(2).map_or(code.len(), |v| v.start());
            plain
                .entry(group(&m, 1).to_owned())
                .or_default()
                .push(statement_from(code, value_start));
        }
        let mut other = BTreeSet::new();
        for form in &self.other {
            for m in form.captures_iter(code) {
                other.extend(self.name.find_iter(group(&m, 1)).map(|n| n.as_str().to_owned()));
            }
        }
        let mut defs = BTreeMap::new();
        for m in self.def_head.captures_iter(code) {
            let start = m.get(0).map_or(0, |h| h.start());
            defs.entry(group(&m, 2).to_owned())
                .or_insert_with(|| def_text(code, start, group(&m, 1).len()));
        }
        PyIndex { plain, other, defs }
    }

    /// Whether `base`, bound only by plain assignments, reaches no Kit loader through this file's names.
    fn traced_off_kit(&self, index: &PyIndex, base: &str, loader: &Regex) -> bool {
        if index.other.contains(base) {
            return false;
        }
        let Some(values) = index.plain.get(base) else {
            return false;
        };
        let mut seen: BTreeSet<&str> = BTreeSet::from([base]);
        let mut pending: Vec<&str> = values.iter().map(String::as_str).collect();
        while let Some(text) = pending.pop() {
            if loader.is_match(text) {
                return false;
            }
            for word in self.name.find_iter(text).map(|m| m.as_str()) {
                if !seen.insert(word) {
                    continue;
                }
                if let Some(values) = index.plain.get(word) {
                    pending.extend(values.iter().map(String::as_str));
                }
                if let Some(body) = index.defs.get(word) {
                    pending.push(body);
                }
            }
        }
        true
    }
}

/// The byte of the innermost `(` still open at the end of `text`.
fn innermost_open(text: &str) -> Option<usize> {
    let mut depth = 0usize;
    for (i, c) in text.char_indices().rev() {
        match c {
            ')' => depth += 1,
            '(' if depth == 0 => return Some(i),
            '(' => depth -= 1,
            _ => {}
        }
    }
    None
}

/// The text from `start` to the end of its statement: its line, and the lines after while a bracket stays open.
fn statement_from(code: &str, start: usize) -> String {
    let mut depth = 0isize;
    for (i, c) in code[start..].char_indices() {
        match c {
            '(' | '[' | '{' => depth += 1,
            ')' | ']' | '}' => depth -= 1,
            '\n' if depth <= 0 => return code[start..start + i].to_owned(),
            _ => {}
        }
    }
    code[start..].to_owned()
}

/// A def's text from its head at `start` (indented `indent`): the head line and the deeper or blank lines after it.
fn def_text(code: &str, start: usize, indent: usize) -> String {
    let mut lines = code[start..].split_inclusive('\n');
    let mut end = start + lines.next().map_or(0, str::len);
    for line in lines {
        let blank = line.trim().is_empty();
        let deeper = line.len() - line.trim_start().len() > indent;
        if !blank && !deeper && !line.trim_start().starts_with(')') {
            break;
        }
        end += line.len();
    }
    code[start..end].to_owned()
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]

    use super::PyQuoted;
    use crate::patterns::Patterns;

    /// Whether the first `"Display"` in `code` is on another object.
    fn other(code: &str) -> bool {
        let p = Patterns::new().unwrap();
        let at = code.find("\"Display\"").unwrap();
        PyQuoted::new()
            .unwrap()
            .on_another_object(code, (at, at + "\"Display\"".len()), &p.py_reads_kit, &mut None)
    }

    #[test]
    fn a_name_table_value_and_a_traced_subscript_are_other_objects() {
        assert!(other("PART = dict(\n    CLAMP=\"Clamp\", DISPLAY=\"Display\",\n)\n"));
        let names = "NAMES = os.path.join(REPO, \"LiftNames.luau\")\n\ndef _names():\n    part = KIT.fields(KIT.read_text(NAMES))\n    return part[\"Display\"]\n";
        assert!(other(names));
    }

    #[test]
    fn a_loader_reached_or_an_untraced_base_is_a_kit_read() {
        for code in [
            "def _kit():\n    return parse(kit_text())\n\nkit = _kit()\nx = kit[\"Display\"]\n",
            "def f(kit):\n    return kit[\"Display\"]\n",
            "for kit in tables:\n    x = kit[\"Display\"]\n",
            "a, kit = 1, load()\nx = kit[\"Display\"]\n",
            "x = VALUES.table(\"Display\")\n",
            "DISPLAY = \"Display\"\n",
            "f(table=\"Display\")\n",
            "x = load()[\"Display\"]\n",
        ] {
            assert!(!other(code), "{code}");
        }
    }
}
