//! The changed fields, for the narrower run command: each changed line's own keys, then every key derived from them
//! on Kit's other lines (which_suites_kit.py `_line_seed`, `_attribute`, `_read_index` and `_derive`).

use std::collections::{BTreeMap, BTreeSet};

use super::parse::{Item, Kind, Parsed, Statement, is_comment_or_blank, line_keys, write_key};
use crate::patterns::Patterns;
use crate::py::re::{findall1, group, sub_first};

/// A side's changed lines, attributed: (keys, locals, comment-only hunks' blocks, whether every line was attributed).
pub struct Attributed {
    /// The keys the changed lines name.
    pub keys: BTreeSet<String>,
    /// The top-level locals the changed lines define.
    pub locals: BTreeSet<String>,
    /// The blocks of hunks that change only comments or blanks.
    pub comment_blocks: BTreeSet<String>,
    /// Whether every changed line was attributed to a key.
    pub attributed: bool,
}

/// (keys, locals) changed line `i` names, or None when it can't be attributed to a key (`_line_seed`).
fn line_seed(
    p: &Patterns,
    parsed: &Parsed<'_>,
    statement: &Statement,
    i: usize,
) -> Option<(BTreeSet<String>, BTreeSet<String>)> {
    let code = parsed.code(p, i);
    if parsed.outermost_function(p, statement, i).is_some() || p.function_statement.is_match(&code) {
        return None;
    }
    let locals: BTreeSet<String> = statement.locals.iter().cloned().collect();
    if statement.kind == Kind::Compound {
        if let Some(write) = p.kit_write.captures(&code) {
            let last = if write_key(p, &code).is_some() {
                p.word.find_iter(group(&write, 2)).last()
            } else {
                None
            };
            let last = last?;
            let mut keys = line_keys(p, &code);
            keys.insert(last.as_str().to_owned());
            return Some((keys, BTreeSet::new()));
        }
        if !p.line_key.is_match(&code) || !parsed.in_kit_write(p, statement, i) {
            return None;
        }
        return Some((line_keys(p, &code), BTreeSet::new()));
    }
    if i == statement.start {
        let mut head = BTreeSet::new();
        if statement.kind == Kind::Block {
            let deeper = p.kit_head.captures(&code).is_some_and(|h| group(&h, 2).contains('.'));
            if !deeper {
                return None; // a whole block: added, renamed, or a value with no key of its own
            }
            head = parsed.head_key(p, statement);
        }
        let mut keys = line_keys(p, &code);
        keys.extend(head);
        return Some((keys, locals));
    }
    if !p.line_key.is_match(&code) {
        return None;
    }
    Some((line_keys(p, &code), locals))
}

/// Attributes a side's changed lines; a range's count of 0 changes no line on this side (`_attribute`).
pub fn attribute(p: &Patterns, parsed: &Parsed<'_>, ranges: &[(usize, usize)]) -> Attributed {
    let mut out = Attributed {
        keys: BTreeSet::new(),
        locals: BTreeSet::new(),
        comment_blocks: BTreeSet::new(),
        attributed: true,
    };
    for &(first, count) in ranges {
        let start = first.saturating_sub(1);
        let known: Vec<usize> = (start..start + count)
            .filter(|&i| i < parsed.lines.len() && parsed.owner[i].is_some())
            .collect();
        out.attributed = out.attributed && known.len() == count;
        let code_rows: Vec<usize> = known
            .iter()
            .copied()
            .filter(|&i| !is_comment_or_blank(parsed.lines[i]))
            .collect();
        let statement_of = |i: usize| parsed.owner[i].map(|n| &parsed.statements[n]);
        if code_rows.is_empty() {
            out.comment_blocks.extend(
                known
                    .iter()
                    .filter_map(|&i| statement_of(i).and_then(|s| s.block.clone())),
            );
        }
        for i in code_rows {
            if p.closer_only.is_match(&parsed.code(p, i)) {
                continue;
            }
            let Some(statement) = statement_of(i) else {
                continue;
            };
            match line_seed(p, parsed, statement, i) {
                None => out.attributed = false,
                Some((keys, locals)) => {
                    out.keys.extend(keys);
                    out.locals.extend(locals);
                }
            }
        }
    }
    out
}

/// Line indexes by the name they read.
type Index = BTreeMap<String, Vec<usize>>;

/// ({field: lines reading it}, {top-level local: lines naming it}), a write's own target not counting as a read
/// (`_read_index`).
fn read_index(p: &Patterns, parsed: &Parsed<'_>, top_locals: &BTreeSet<String>) -> (Index, Index) {
    let mut members: Index = BTreeMap::new();
    let mut named: Index = BTreeMap::new();
    for (i, line) in parsed.lines.iter().enumerate() {
        if parsed.owner[i].is_none() || is_comment_or_blank(line) {
            continue;
        }
        let code = sub_first(&p.write_target, &parsed.code(p, i), "");
        let mut names: BTreeSet<&str> = findall1(&p.member_read, &code).into_iter().collect();
        names.extend(findall1(&p.quoted_read, line));
        for name in names {
            members.entry(name.to_owned()).or_default().push(i);
        }
        let words: BTreeSet<&str> = p.word.find_iter(&code).map(|m| m.as_str()).collect();
        for word in words.into_iter().filter(|w| top_locals.contains(*w)) {
            named.entry(word.to_owned()).or_default().push(i);
        }
    }
    (members, named)
}

/// Which index a pending name is looked up in.
#[derive(Clone, Copy)]
enum Via {
    Member,
    Local,
}

/// `keys` and every key assigned from them or from `local_names` on Kit's other lines, transitively (`_derive`).
pub fn derive(
    p: &Patterns,
    parsed: &Parsed<'_>,
    keys: &BTreeSet<String>,
    local_names: &BTreeSet<String>,
) -> BTreeSet<String> {
    let top_locals = parsed.top_locals();
    let (members, named) = read_index(p, parsed, &top_locals);
    let mut fields = keys.clone();
    let mut seen_locals = local_names.clone();
    let mut pending: Vec<(Via, String)> = keys.iter().map(|k| (Via::Member, k.clone())).collect();
    pending.extend(local_names.iter().map(|l| (Via::Local, l.clone())));
    while let Some((via, name)) = pending.pop() {
        let index = match via {
            Via::Member => &members,
            Via::Local => &named,
        };
        for &i in index.get(&name).map_or(&[][..], Vec::as_slice) {
            let Some(statement) = parsed.owner[i].map(|n| &parsed.statements[n]) else {
                continue;
            };
            let (new_keys, new_locals) = if statement.kind == Kind::Compound && !parsed.in_kit_write(p, statement, i) {
                let items = parsed.compound_defines(p, statement, i, &top_locals);
                let mut new_keys = BTreeSet::new();
                let mut new_locals = BTreeSet::new();
                for item in items {
                    match item {
                        Item::Field(block, key) => new_keys.insert(key.unwrap_or(block)),
                        Item::Local(name) => new_locals.insert(name),
                    };
                }
                (new_keys, new_locals)
            } else {
                (
                    parsed.value_keys(p, statement, i),
                    statement.locals.iter().cloned().collect(),
                )
            };
            pending.extend(new_keys.difference(&fields).map(|k| (Via::Member, k.clone())));
            pending.extend(new_locals.difference(&seen_locals).map(|l| (Via::Local, l.clone())));
            fields.extend(new_keys);
            seen_locals.extend(new_locals);
        }
    }
    fields
}
