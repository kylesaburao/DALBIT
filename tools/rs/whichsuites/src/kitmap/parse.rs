//! Kit's text as top-level statements, and the per-line questions the change mapping asks of them (which_suites_kit.py
//! from `code_of` to `_changed_key`).

use std::collections::{BTreeMap, BTreeSet};

use crate::patterns::Patterns;
use crate::py::re::{findall1, group, sub};
use crate::py::text::strip;

/// The words and characters that close a statement at column 0 (`COLUMN_ZERO_CLOSERS`, which_suites_kit.py).
const COLUMN_ZERO_CLOSERS: [&str; 7] = ["}", "end", ")", "]", "else", "elseif", "until"];
/// A Luau comment's start (`COMMENT`).
pub const COMMENT: &str = "--";
/// What a string literal is replaced by in a line's code.
const BARE_STRING: &str = "\"\"";
/// A compound statement's own lines sit one tab in; deeper `x = ...` lines are a nested table's keys
/// (`TOP_LEVEL_INDENT`).
pub const TOP_LEVEL_INDENT: usize = 1;
/// The characters an indent is made of (`INDENT`).
const INDENT_CHARS: [char; 2] = [' ', '\t'];
/// What closes a `Kit.X.y(` call in `KIT_WRITE`'s match.
const CALL_OPEN: &str = "(";

/// A top-level statement's kind.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    /// `Kit.X ...` or `function Kit.x` (`KIND_BLOCK`).
    Block,
    /// `local ...` (`KIND_LOCAL`).
    Local,
    /// Anything else: `do`, `for`, `assert(...)` (`KIND_COMPOUND`).
    Compound,
}

/// A top-level statement: its lines (0-based, inclusive), kind, block and the locals it defines.
#[derive(Debug, Clone)]
pub struct Statement {
    /// Its first line.
    pub start: usize,
    /// Its last line.
    pub end: usize,
    /// Its kind.
    pub kind: Kind,
    /// The block a `Kit.X` statement opens.
    pub block: Option<String>,
    /// The names a `local` statement defines.
    pub locals: Vec<String>,
}

/// What a change defines: a top-level local, or a block at a key (None: the whole block).
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord)]
pub enum Item {
    /// A top-level local's name.
    Local(String),
    /// A block and its key.
    Field(String, Option<String>),
}

/// Kit's text parsed: its lines, statements, and the statement that owns each line.
pub struct Parsed<'t> {
    /// The text split on `\n`.
    pub lines: Vec<&'t str>,
    /// The statements in order.
    pub statements: Vec<Statement>,
    /// The index of the statement holding each line, or of the next one for a comment or blank between statements;
    /// None past the last one.
    pub owner: Vec<Option<usize>>,
}

/// The line without its string literals and trailing comment (`code_of`).
pub fn code_of(p: &Patterns, line: &str) -> String {
    let bare = sub(&p.string, line, BARE_STRING);
    match bare.find(COMMENT) {
        Some(at) => bare[..at].to_owned(),
        None => bare,
    }
}

/// Whether a line is blank or only a comment (`is_comment_or_blank`).
pub fn is_comment_or_blank(line: &str) -> bool {
    let stripped = strip(line);
    stripped.is_empty() || stripped.starts_with(COMMENT)
}

/// The length of the line's leading spaces and tabs (`_indent`).
pub fn indent(line: &str) -> usize {
    line.chars().take_while(|c| INDENT_CHARS.contains(c)).count()
}

fn opens_statement(p: &Patterns, line: &str) -> bool {
    let Some(first) = line.chars().next() else {
        return false;
    };
    if crate::py::text::is_space(first) || line.starts_with(COMMENT) {
        return false;
    }
    let first_text = first.to_string();
    let word = p.word_start.find(line).map_or(first_text.as_str(), |m| m.as_str());
    !COLUMN_ZERO_CLOSERS.contains(&word)
}

fn classify(p: &Patterns, raw: &str) -> (Kind, Option<String>, Vec<String>) {
    let line = code_of(p, raw);
    if let Some(head) = p.kit_head.captures(&line) {
        return (Kind::Block, Some(group(&head, 1).to_owned()), Vec::new());
    }
    if let Some(function) = p.local_function.captures(&line) {
        return (Kind::Local, None, vec![group(&function, 1).to_owned()]);
    }
    if let Some(local) = p.local_names.captures(&line) {
        let names = sub(&p.local_annotation, group(&local, 1), "");
        let found = p.word.find_iter(&names).map(|m| m.as_str().to_owned()).collect();
        return (Kind::Local, None, found);
    }
    (Kind::Compound, None, Vec::new())
}

/// Splits Kit's text into statements (`parse`).
pub fn parse<'t>(p: &Patterns, text: &'t str) -> Parsed<'t> {
    let lines: Vec<&str> = text.split('\n').collect();
    let opens: Vec<usize> = (0..lines.len()).filter(|&i| opens_statement(p, lines[i])).collect();
    let mut statements = Vec::with_capacity(opens.len());
    let mut owner = vec![None; lines.len()];
    for (n, &start) in opens.iter().enumerate() {
        let end = opens.get(n + 1).copied().unwrap_or(lines.len()) - 1;
        let (kind, block, locals) = classify(p, lines[start]);
        statements.push(Statement {
            start,
            end,
            kind,
            block,
            locals,
        });
        for slot in &mut owner[start..=end] {
            *slot = Some(n);
        }
    }
    for (n, &start) in opens.iter().enumerate() {
        for i in (0..start).rev() {
            if !(strip(lines[i]).is_empty() || lines[i].starts_with(COMMENT)) {
                break;
            }
            owner[i] = Some(n);
        }
    }
    Parsed {
        lines,
        statements,
        owner,
    }
}

impl Parsed<'_> {
    /// Line `i`'s code (`code_of(lines[i])`).
    pub fn code(&self, p: &Patterns, i: usize) -> String {
        code_of(p, self.lines[i])
    }

    /// Every top-level local's name.
    pub fn top_locals(&self) -> BTreeSet<String> {
        self.statements.iter().flat_map(|s| s.locals.iter().cloned()).collect()
    }

    /// `{block: {keys}}` a compound statement writes (`_writes`).
    pub fn writes(&self, p: &Patterns, statement: &Statement) -> BTreeMap<String, BTreeSet<String>> {
        let mut found: BTreeMap<String, BTreeSet<String>> = BTreeMap::new();
        for i in statement.start..=statement.end {
            let code = self.code(p, i);
            if let Some(m) = p.kit_write.captures(&code) {
                let keys = found.entry(group(&m, 1).to_owned()).or_default();
                if let Some(last) = p.word.find_iter(group(&m, 2)).last() {
                    keys.insert(last.as_str().to_owned());
                }
            }
        }
        found
    }

    /// The lines around line `i`, nearest first, by indent, down to the statement's first line (`_enclosing_lines`).
    pub fn enclosing_lines(&self, statement: &Statement, i: usize) -> Vec<usize> {
        let mut depth = indent(self.lines[i]);
        let mut found = Vec::new();
        for j in (statement.start..i).rev() {
            if !is_comment_or_blank(self.lines[j]) && indent(self.lines[j]) < depth {
                depth = indent(self.lines[j]);
                found.push(j);
            }
        }
        found
    }

    /// The tables around line `i` and the statement head's keys (`_enclosing_keys`).
    pub fn enclosing_keys(&self, p: &Patterns, statement: &Statement, i: usize) -> BTreeSet<String> {
        let mut keys = BTreeSet::new();
        for j in self.enclosing_lines(statement, i) {
            if let Some(table) = p.table_key.captures(&self.code(p, j)) {
                keys.insert(group(&table, 1).to_owned());
            }
        }
        if let Some(head) = p.kit_head.captures(&self.code(p, statement.start)) {
            keys.extend(p.word.find_iter(group(&head, 2)).map(|m| m.as_str().to_owned()));
        }
        keys
    }

    /// The key a `Kit.X.key` head names, or X with no deeper one; empty for any other statement (`_head_key`).
    pub fn head_key(&self, p: &Patterns, statement: &Statement) -> BTreeSet<String> {
        let code = self.code(p, statement.start);
        let Some(head) = p.kit_head.captures(&code) else {
            return BTreeSet::new();
        };
        let last = p
            .word
            .find_iter(group(&head, 2))
            .last()
            .map_or(group(&head, 1), |m| m.as_str());
        BTreeSet::from([last.to_owned()])
    }

    /// The line of the outermost function whose body holds line `i` (`_outermost_function`).
    pub fn outermost_function(&self, p: &Patterns, statement: &Statement, i: usize) -> Option<usize> {
        let mut found = None;
        for j in self.enclosing_lines(statement, i) {
            if p.function_word.is_match(&self.code(p, j)) {
                found = Some(j);
            }
        }
        found
    }

    /// Whether line `i` sits inside a `Kit.X... =` assignment nested in a compound statement (`_in_kit_write`).
    pub fn in_kit_write(&self, p: &Patterns, statement: &Statement, i: usize) -> bool {
        self.enclosing_lines(statement, i)
            .into_iter()
            .any(|j| write_key(p, &self.code(p, j)).is_some())
    }

    /// The keys a value on line `i` goes to (`_value_keys`).
    pub fn value_keys(&self, p: &Patterns, statement: &Statement, i: usize) -> BTreeSet<String> {
        let i = self.outermost_function(p, statement, i).unwrap_or(i);
        let code = self.code(p, i);
        let mut keys = line_keys(p, &code);
        keys.extend(write_key(p, &code));
        if i == statement.start {
            keys.extend(self.head_key(p, statement));
        }
        if !keys.is_empty() {
            return keys;
        }
        for j in self.enclosing_lines(statement, i) {
            let code = self.code(p, j);
            if let Some(around) = p.line_key.captures(&code) {
                return BTreeSet::from([group(&around, 1).to_owned()]);
            }
            if let Some(key) = write_key(p, &code) {
                return BTreeSet::from([key]);
            }
        }
        self.head_key(p, statement)
    }

    /// What a compound statement defines through line `i` (`_compound_defines`).
    pub fn compound_defines(
        &self,
        p: &Patterns,
        statement: &Statement,
        i: usize,
        top_locals: &BTreeSet<String>,
    ) -> Vec<Item> {
        if let Some(direct) = p.kit_write.captures(&self.code(p, i)) {
            let key = p
                .word
                .find_iter(group(&direct, 2))
                .last()
                .map(|m| m.as_str().to_owned());
            return vec![Item::Field(group(&direct, 1).to_owned(), key)];
        }
        let mut items = Vec::new();
        for (block, keys) in self.writes(p, statement) {
            if keys.is_empty() {
                items.push(Item::Field(block.clone(), None));
            }
            items.extend(keys.into_iter().map(|key| Item::Field(block.clone(), Some(key))));
        }
        for j in statement.start..=statement.end {
            if let Some(plain) = p.plain_assign.captures(&self.code(p, j)) {
                let name = group(&plain, 1);
                if top_locals.contains(name) && indent(self.lines[j]) == TOP_LEVEL_INDENT {
                    items.push(Item::Local(name.to_owned()));
                }
            }
        }
        items
    }

    /// The key line `i` changes, or None for the whole block (`_changed_key`).
    pub fn changed_key(&self, p: &Patterns, statement: &Statement, i: usize) -> Option<String> {
        if let Some(own) = p.line_key.captures(&self.code(p, i)) {
            return Some(group(&own, 1).to_owned());
        }
        let mut depth = indent(self.lines[i]);
        for j in (statement.start + 1..i).rev() {
            if !is_comment_or_blank(self.lines[j]) && indent(self.lines[j]) < depth {
                depth = indent(self.lines[j]);
                if let Some(table) = p.table_key.captures(&self.code(p, j)) {
                    return Some(group(&table, 1).to_owned());
                }
            }
        }
        let code = self.code(p, statement.start);
        let head = p.kit_head.captures(&code)?;
        p.word.find_iter(group(&head, 2)).last().map(|m| m.as_str().to_owned())
    }
}

/// The key a `Kit.X.key =` assignment writes, or X; None for anything else, a call included (`_write_key`).
pub fn write_key(p: &Patterns, code: &str) -> Option<String> {
    let write = p.kit_write.captures(code)?;
    if write.get(0).is_some_and(|m| m.as_str().ends_with(CALL_OPEN)) {
        return None;
    }
    let last = p
        .word
        .find_iter(group(&write, 2))
        .last()
        .map_or(group(&write, 1), |m| m.as_str());
    Some(last.to_owned())
}

/// Every `key =` a line of code names (`_line_keys`).
pub fn line_keys(p: &Patterns, code: &str) -> BTreeSet<String> {
    let mut keys: BTreeSet<String> = findall1(&p.inline_key, code).into_iter().map(str::to_owned).collect();
    if let Some(own) = p.line_key.captures(code) {
        keys.insert(group(&own, 1).to_owned());
    }
    keys
}
