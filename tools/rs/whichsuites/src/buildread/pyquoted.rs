//! Whether a quoted Kit block name in a Python or sh file's code is on another object ([`on_another_object`]), so it
//! names no Kit block. Two positions are:
//! - a value in a `dict(KEY="Name", ...)` name table: the table's data, under its own key;
//! - a subscript key (`base["Name"]`, `base.get("Name"`) on a bare name the file binds only by plain assignments
//!   (`base = ...`, `base += ...`) whose values, with every name of this file they use (its defs' bodies, its
//!   assignments' values, followed in turn), reach no Kit loader (`py_reads_kit`). A table built from another module's
//!   function is that module's; a base the file binds any other way (a parameter, a loop or `with` target, an import,
//!   a tuple target) can't be traced and stays a Kit read.

use std::collections::BTreeSet;

use regex::Regex;

use crate::error::Error;
use crate::py::re::{compile, group};

/// A keyword argument's `NAME =` right before a value.
const KEYWORD_BEFORE: &str = r"(?:^|[^\w.])[A-Za-z_]\w*\s*=\s*$";
/// The name table's constructor a keyword value sits in.
const NAME_TABLE: &str = r"\bdict\s*$";
/// A subscript or `.get(` opening on a bare name (group 1) right before a key.
const SUBSCRIPT_BEFORE: &str = r"(?:^|[^\w.\])])([A-Za-z_]\w*)\s*(?:\[|\.get\s*\()\s*$";
/// What closes a subscript key, or follows a `.get(` key.
const SUBSCRIPT_AFTER: &str = r"^\s*[\],)]";
/// A name in a value.
const NAME: &str = r"[A-Za-z_]\w*";

/// Whether the quoted name at `at` (its quotes included) in `code` is on another object.
pub fn on_another_object(code: &str, at: (usize, usize), loader: &Regex) -> Result<bool, Error> {
    let (before, after) = (&code[..at.0], &code[at.1..]);
    let pattern = |text: &str| compile(text).map_err(Error::Pattern);
    if pattern(KEYWORD_BEFORE)?.is_match(before)
        && let Some(open) = innermost_open(before)
        && pattern(NAME_TABLE)?.is_match(&before[..open])
    {
        return Ok(true);
    }
    let Some(base) = pattern(SUBSCRIPT_BEFORE)?.captures(before) else {
        return Ok(false);
    };
    if !pattern(SUBSCRIPT_AFTER)?.is_match(after) {
        return Ok(false);
    }
    traced_off_kit(code, group(&base, 1), loader)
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

/// The values of `name`'s plain assignments in `code` (each statement to where its brackets close); None when the
/// file binds it any other way.
fn assigned_values(code: &str, name: &str) -> Result<Option<Vec<String>>, Error> {
    let n = regex::escape(name);
    let other = [
        format!(r"\bfor\s+(?:[^\n]*?[^\w.])?{n}\b[^\n]*?\bin\b"),
        format!(r"\bas\s+{n}\b"),
        format!(r"\b(?:global|nonlocal)\s+[^\n]*\b{n}\b"),
        format!(r"(?m)^\s*(?:from\s+\S+\s+)?import\s+[^\n]*\b{n}\b"),
        format!(r"\b(?:def|class)\s+{n}\b"),
        format!(r"\b{n}\s*:="),
        format!(r"(?m)^[ \t]*{n}[ \t]*,[^=\n]*=[^=]"),
        format!(r"(?m)^[ \t]*[^=\n#]*,[ \t]*{n}[ \t]*(?:,[^=\n]*)?=[^=]"),
    ];
    for form in other {
        if compile(&form).map_err(Error::Pattern)?.is_match(code) {
            return Ok(None);
        }
    }
    let params = compile(r"(?s)\b(?:def\s+\w+\s*\(([^)]*)\)|lambda\b([^:\n]*):)").map_err(Error::Pattern)?;
    let in_params = compile(&format!(r"(?:^|[^\w.]){n}\b")).map_err(Error::Pattern)?;
    for p in params.captures_iter(code) {
        if p.get(1)
            .or_else(|| p.get(2))
            .is_some_and(|list| in_params.is_match(list.as_str()))
        {
            return Ok(None);
        }
    }
    let plain = compile(&format!(
        r"(?m)^[ \t]*{n}[ \t]*(?::[^=\n]*)?(?:\*\*|//|>>|<<|[-+*/%&|^@])?=([^=]|$)"
    ))
    .map_err(Error::Pattern)?;
    Ok(Some(
        plain
            .find_iter(code)
            .map(|m| statement_from(code, m.end().saturating_sub(1)))
            .collect(),
    ))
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

/// A def's text: its head line and the indented lines after it.
fn def_text(code: &str, name: &str) -> Result<Option<String>, Error> {
    let head = compile(&format!(r"(?m)^([ \t]*)def\s+{}\b", regex::escape(name))).map_err(Error::Pattern)?;
    let Some(found) = head.captures(code) else {
        return Ok(None);
    };
    let indent = group(&found, 1).len();
    let start = found.get(0).map_or(0, |m| m.start());
    let mut end = code.len();
    let mut lines = code[start..].split_inclusive('\n');
    let mut at = start + lines.next().map_or(0, str::len);
    for line in lines {
        let blank = line.trim().is_empty();
        let deeper = line.len() - line.trim_start().len() > indent;
        if !blank && !deeper && !line.trim_start().starts_with(')') {
            end = at;
            break;
        }
        at += line.len();
    }
    Ok(Some(code[start..end].to_owned()))
}

/// Whether `base`, bound only by plain assignments, reaches no Kit loader through this file's names.
fn traced_off_kit(code: &str, base: &str, loader: &Regex) -> Result<bool, Error> {
    let Some(values) = assigned_values(code, base)? else {
        return Ok(false);
    };
    if values.is_empty() {
        return Ok(false);
    }
    let name = compile(NAME).map_err(Error::Pattern)?;
    let mut seen: BTreeSet<String> = BTreeSet::from([base.to_owned()]);
    let mut pending = values;
    while let Some(text) = pending.pop() {
        if loader.is_match(&text) {
            return Ok(false);
        }
        for word in name.find_iter(&text).map(|m| m.as_str().to_owned()) {
            if !seen.insert(word.clone()) {
                continue;
            }
            if let Some(body) = def_text(code, &word)? {
                pending.push(body);
            }
            if let Some(more) = assigned_values(code, &word)? {
                pending.extend(more);
            }
        }
    }
    Ok(true)
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]

    use super::on_another_object;
    use crate::patterns::Patterns;

    /// Whether the first `"Display"` in `code` is on another object.
    fn other(code: &str) -> bool {
        let p = Patterns::new().unwrap();
        let at = code.find("\"Display\"").unwrap();
        on_another_object(code, (at, at + "\"Display\"".len()), &p.py_reads_kit).unwrap()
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
            "x = VALUES.table(\"Display\")\n",
            "DISPLAY = \"Display\"\n",
            "f(table=\"Display\")\n",
            "x = load()[\"Display\"]\n",
        ] {
            assert!(!other(code), "{code}");
        }
    }
}
