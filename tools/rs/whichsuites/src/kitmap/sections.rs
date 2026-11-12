//! Kit's changed lines by section, for docs/BUILDER.md "Heavy runs" item 3a ([`KitSections`]).
//! Pure: text and line ranges in, names out.
//!
//! A section is a path's first two names, `Block.Key` (`Atmosphere.Keys`), or a whole block, `Block`, for a one-name
//! path. A changed line touches the paths it defines ([`super::paths`]): a value's own path, under its statement's or
//! its compound's write. These can't be placed, so the change keeps every Kit reader:
//! - a line past Kit's last statement;
//! - a function's code (its head or body, a Kit function or a local one): code, not a value;
//! - the opening line of a `Kit.A = {` block that runs past it: a block added, renamed or replaced whole;
//! - a line of a compound statement with no write at or above it, in a compound that writes no Kit path;
//! - a top-level `local` whose value reaches no Kit path.
//!
//! Comment, blank and closing-only lines change no value and touch nothing.
//!
//! The spread derives what a touched path changes: a Kit line that reads a path related to it (one a prefix of the
//! other: a read of `Kit.Atmosphere.Keys.Blue.ClockTime` isn't touched by `Keys.Golden...Haze`, a bare read of
//! `Kit.Atmosphere.Keys` is), reads all of Kit, or names a touched top-level local, touches what it defines there: its
//! own paths, a function's own path, a local's names, or for a compound line under no write everything its compound
//! writes, with the top-level locals it assigns. The touched sections are the change's own (its lines' and its locals')
//! and the derived ones.

use std::collections::{BTreeMap, BTreeSet};

use super::Item;
use super::parse::{Kind, Parsed, is_comment_or_blank};
use super::paths::{KIT_NAME, Path, Paths};
use crate::patterns::Patterns;
use crate::py::re::{find_all_not_after, is_word};

/// Joins a section's block and key.
pub const SECTION_DOT: char = '.';
/// How many names of a path make its section.
const SECTION_DEPTH: usize = 2;

/// A side's sections, or why one of its changed lines can't be placed on one.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct SideSections {
    /// The sections its changed lines (and the locals they change) touch.
    pub sections: BTreeSet<String>,
    /// The sections the spread derives from those, beyond them.
    pub derived: BTreeSet<String>,
    /// The first changed line that can't be placed, and why (None: every line placed).
    pub gap: Option<String>,
}

/// What a change touches: a Kit path or a top-level local.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord)]
enum Touch {
    Path(Path),
    Local(String),
}

/// A path's section: its first two names.
pub fn section_of(path: &[String]) -> String {
    let names: Vec<&str> = path.iter().take(SECTION_DEPTH).map(String::as_str).collect();
    names.join(&SECTION_DOT.to_string())
}

/// Whether one path is a prefix of the other.
fn related(a: &[String], b: &[String]) -> bool {
    let n = a.len().min(b.len());
    a[..n] == b[..n]
}

/// `LUAU_WHOLE_KIT.search(code)`: Kit indexed by a variable, or iterated.
pub fn reads_kit_whole(p: &Patterns, code: &str) -> bool {
    let rejects = |c: char| is_word(c) || c == '.';
    !find_all_not_after(&p.luau_whole_kit_index, code, rejects).is_empty() || p.luau_whole_kit_iterate.is_match(code)
}

/// Kit's text indexed by the paths and locals each line reads, for the spread.
pub struct KitSections<'a, 't> {
    p: &'a Patterns,
    parsed: &'a Parsed<'t>,
    paths: Paths<'a, 't>,
    /// head name -> (line, path) of each read.
    by_head: BTreeMap<String, Vec<(usize, Path)>>,
    /// Lines that read all of Kit.
    whole: BTreeSet<usize>,
    /// top-level local -> lines naming it.
    locals: BTreeMap<String, Vec<usize>>,
    top_locals: BTreeSet<String>,
}

impl<'a, 't> KitSections<'a, 't> {
    /// Indexes `parsed`.
    pub fn new(p: &'a Patterns, parsed: &'a Parsed<'t>) -> Self {
        let paths = Paths::new(p, parsed);
        let mut top_locals = parsed.top_locals();
        top_locals.remove(KIT_NAME);
        for alias in paths.global_names() {
            top_locals.remove(alias);
        }
        let mut out = Self {
            p,
            parsed,
            paths,
            by_head: BTreeMap::new(),
            whole: BTreeSet::new(),
            locals: BTreeMap::new(),
            top_locals,
        };
        for (i, line) in parsed.lines.iter().enumerate() {
            if parsed.owner[i].is_none() || is_comment_or_blank(line) {
                continue;
            }
            for path in out.paths.reads(i) {
                match path.first() {
                    None => {
                        out.whole.insert(i);
                    }
                    Some(head) => out.by_head.entry(head.clone()).or_default().push((i, path)),
                }
            }
            let code = parsed.code(p, i);
            let named: BTreeSet<&str> = p.word.find_iter(&code).map(|m| m.as_str()).collect();
            for word in named.into_iter().filter(|w| out.top_locals.contains(*w)) {
                out.locals.entry(word.to_owned()).or_default().push(i);
            }
        }
        out
    }

    /// The lines that read `touch`.
    fn readers(&self, touch: &Touch) -> BTreeSet<usize> {
        match touch {
            Touch::Local(name) => self.locals.get(name).into_iter().flatten().copied().collect(),
            Touch::Path(path) => {
                let mut lines = self.whole.clone();
                let reads = path.first().and_then(|head| self.by_head.get(head));
                lines.extend(
                    reads
                        .into_iter()
                        .flatten()
                        .filter(|(_, r)| related(r, path))
                        .map(|(i, _)| *i),
                );
                lines
            }
        }
    }

    /// Every path statement `s`'s writes define.
    fn statement_writes(&self, start: usize, end: usize) -> Vec<Path> {
        (start..=end)
            .filter(|&j| self.paths.writes_at(j))
            .flat_map(|j| self.paths.defined(j))
            .collect()
    }

    /// What line `i`'s statement defines there.
    fn defines(&self, i: usize) -> Vec<Touch> {
        let (p, parsed) = (self.p, self.parsed);
        let Some(s) = parsed.owner[i].map(|n| &parsed.statements[n]) else {
            return Vec::new();
        };
        if s.kind == Kind::Local {
            return s.locals.iter().cloned().map(Touch::Local).collect();
        }
        if p.function_statement.is_match(&parsed.code(p, s.start)) {
            return self.paths.defined(s.start).into_iter().map(Touch::Path).collect();
        }
        let mut found = self.paths.defined(i);
        if found.is_empty() {
            found = self.statement_writes(s.start, s.end);
        }
        let mut out: Vec<Touch> = found.into_iter().map(Touch::Path).collect();
        if s.kind == Kind::Compound {
            for item in parsed.compound_defines(p, s, i, &self.top_locals) {
                if let Item::Local(name) = item {
                    out.push(Touch::Local(name));
                }
            }
        }
        out
    }

    /// `seeds` and everything the spread reaches from them.
    fn spread<'s>(&self, seeds: impl IntoIterator<Item = &'s Touch>) -> BTreeSet<Touch> {
        let mut seen: BTreeSet<Touch> = seeds.into_iter().cloned().collect();
        let mut pending: Vec<Touch> = seen.iter().cloned().collect();
        while let Some(touch) = pending.pop() {
            for i in self.readers(&touch) {
                for next in self.defines(i) {
                    if seen.insert(next.clone()) {
                        pending.push(next);
                    }
                }
            }
        }
        seen
    }

    /// What changed line `i` touches, or why it can't be placed.
    fn line_touches(&self, i: usize) -> Result<Vec<Touch>, String> {
        let (p, parsed) = (self.p, self.parsed);
        let line_no = i + 1;
        let Some(s) = parsed.owner.get(i).copied().flatten().map(|n| &parsed.statements[n]) else {
            return Err(format!("Kit line {line_no} is past Kit's last statement"));
        };
        let code = parsed.code(p, i);
        if is_comment_or_blank(parsed.lines[i]) || p.closer_only.is_match(&code) {
            return Ok(Vec::new());
        }
        if p.function_statement.is_match(&code) || parsed.outermost_function(p, s, i).is_some() {
            return Err(format!("Kit line {line_no} is a function's code"));
        }
        if s.kind == Kind::Local {
            return Ok(s.locals.iter().cloned().map(Touch::Local).collect());
        }
        let block = s.block.clone().unwrap_or_default();
        let opens_block = s.kind == Kind::Block && i == s.start && self.paths.defined(i).iter().all(|d| d.len() == 1);
        if opens_block && !(s.start + 1..=s.end).all(|j| is_comment_or_blank(parsed.lines[j])) {
            return Err(format!(
                "Kit line {line_no} opens Kit.{block} whole (a block added, renamed or replaced)"
            ));
        }
        let mut found = self.paths.defined(i);
        if found.is_empty() {
            found = self.statement_writes(s.start, s.end);
        }
        if found.is_empty() {
            return Err(format!("Kit line {line_no} is in a statement that writes no Kit value"));
        }
        Ok(found.into_iter().map(Touch::Path).collect())
    }

    /// The sections of `touches`' paths.
    fn sections(touches: &BTreeSet<Touch>) -> BTreeSet<String> {
        touches
            .iter()
            .filter_map(|t| match t {
                Touch::Path(path) => Some(section_of(path)),
                Touch::Local(_) => None,
            })
            .collect()
    }

    /// The Kit paths line `i` defines ([`Paths::defined`]).
    pub fn defined(&self, i: usize) -> Vec<Path> {
        self.paths.defined(i)
    }

    /// The sections line `i` touches itself (its locals' reach included), a function's code touching the function;
    /// None when it touches none.
    pub fn at_line(&self, i: usize) -> Option<BTreeSet<String>> {
        let touches = self.line_touches(i).unwrap_or_else(|_| self.defines(i));
        let own = self.own(&touches.into_iter().collect()).ok()?;
        (!own.is_empty()).then_some(own)
    }

    /// The sections `seeds` touch themselves: their paths', and what each local reaches; Err names a local reaching
    /// none.
    fn own(&self, seeds: &BTreeSet<Touch>) -> Result<BTreeSet<String>, String> {
        let mut own = Self::sections(seeds);
        for seed in seeds {
            if let Touch::Local(name) = seed {
                let reached = Self::sections(&self.spread([seed]));
                if reached.is_empty() {
                    return Err(format!("Kit's local {name} reaches no Kit value"));
                }
                own.extend(reached);
            }
        }
        Ok(own)
    }

    /// The sections a side's changed lines touch; a range's count of 0 changes no line on this side (`side_sections`).
    pub fn side(&self, ranges: &[(usize, usize)]) -> SideSections {
        let mut gap = None;
        let mut seeds = BTreeSet::new();
        for &(first, count) in ranges {
            let start = first.saturating_sub(1);
            for i in start..start + count {
                match self.line_touches(i) {
                    Ok(touches) => seeds.extend(touches),
                    Err(why) => {
                        gap.get_or_insert(why);
                    }
                }
            }
        }
        let sections = self.own(&seeds).unwrap_or_else(|why| {
            gap.get_or_insert(why);
            BTreeSet::new()
        });
        let derived = Self::sections(&self.spread(&seeds))
            .difference(&sections)
            .cloned()
            .collect();
        SideSections { sections, derived, gap }
    }
}
