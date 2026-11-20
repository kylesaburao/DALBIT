//! Maps changed lines of Kit's source to the top-level `Kit.X` blocks and the keys they change. Pure: it takes text and
//! line ranges, and touches neither git nor the disk.
//!
//! Kit's layout: every top-level statement opens at column 0 (`Kit.X = {`, `Kit.X.y = 1`, `function Kit.x(...)`,
//! `local a`, `do`, `for`, `assert(...)`) and closes at column 0 (`}`, `end`, `)`), so a statement runs from one opener
//! to the line before the next. A comment between statements belongs to the statement after it.
//!
//! - A changed line in a `Kit.X...` statement changes block X at the key the line names (without one, the nearest
//!   table around it or the statement's own key; with none of those, the whole block).
//! - A changed `local` changes every statement that names it, and a compound statement (`do`, `for`) changes what it
//!   writes.
//! - A change spreads: a statement that reads the changed `Kit.X.key` (any `Kit.X` when the whole block changed) or a
//!   changed local changes what that statement defines, until nothing new appears. So a block computed from another is
//!   listed with it. A read of a whole `Kit.X` table isn't followed for a key's change, which keeps one field from
//!   reaching every block.
//! - A comment-only change lists the block it sits in and spreads nowhere.
//! - A change that reaches no block (`return Kit`, a local nobody names, a statement that names no block) is
//!   unattributed, which means every suite that takes Kit.
//!
//! Fields, for the narrower run command: a changed line is attributed when it names its own key (`key =`, every one on
//! the line; `Kit.X.key =` as a statement or a compound's write, and any `key =` inside a table a compound writes to
//! Kit) or is a top-level `local`. A line that only closes (`}`, `end`) counts for nothing either way. It isn't
//! attributed when it's an array element or any other value with no key on the line, sits in a function body or a
//! compound's other lines (its own locals and loops), or opens a whole block (`Kit.X =`, so an added or renamed
//! block), or when the change is to Kit.Palette, whose swatches Kit names in strings. Derivation follows the keys and
//! locals: a Kit line that reads `.key` or `["key"]` or names the local adds the keys that line assigns (its own, else
//! the nearest around it, else the statement's; a function's body assigns the function's key) and the top-level local
//! it defines, until nothing new appears. A comment-only hunk stays with its block.
//!
//! Sections, for docs/BUILDER.md "Heavy runs" item 3a: [`sections`] places each changed line on its Kit paths
//! ([`paths`]) and their sections (`Block.Key`, or a whole block), and derives the sections computed from them; a line
//! it can't place is the change's `section_gap`. A hunk whose old side defines a key, section or local its new side
//! doesn't deletes it (`deleted`); the Kit paths its old side defines that the new text doesn't are `deleted_paths`.
//! [`KitChange::section_blocks`] and [`KitChange::deleted_names`] are what a deletion's readers name.
//!
//! A sibling Kit calls as a function (`return function(Kit, Plan) ... end`) is read in the module form first
//! ([`as_module`]), so its sections map as a column-0 module's do.
//!
//! [`kit_change`] gives a side's [`KitChange`]; [`merge`] joins the old side's and the new side's, from
//! [`KitChange::no_change`], and [`file_change`] does both and finds the deletions. [`palette_change`] spreads
//! Kit.Palette's changed swatches; [`block_names`] lists Kit's blocks; [`narrows`] says the whole change was attributed
//! to fields. A whole-file change has no line ranges: [`KitChange::every`].

pub mod deleted;
mod fields;
mod lines;
mod parse;
pub mod paths;
pub mod sections;
mod sibling;
mod spread;

use std::collections::BTreeSet;

pub use parse::{Item, Parsed, code_of, parse};
pub use sibling::as_module;

use crate::patterns::Patterns;
use parse::{Kind, is_comment_or_blank};
use spread::Spread;

/// Kit.Palette's block name (`PALETTE_BLOCK`).
pub const PALETTE_BLOCK: &str = "Palette";
/// The section gap of a change no line range places.
pub const NO_RANGES: &str = "a Kit change with no line ranges (--files, or git can't show a side)";
/// The section gap of a Kit.Palette change.
pub const PALETTE_GAP: &str = "a Kit.Palette swatch changed (Kit names its swatches in strings)";

/// Whether Kit's evaluated values decided a change ([`crate::kitvalues`]).
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ValuesCheck {
    /// Not compared: the change is read from Kit's changed lines alone (`--files`, or a caller with only lines).
    NotRun,
    /// Compared at the base and the head: the change is the paths whose values differ.
    Compared,
    /// Not comparable, for this reason: the change is read from Kit's changed lines.
    Unavailable(String),
}

/// What a Kit change reaches (`KitChange`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct KitChange {
    /// The blocks it changes.
    pub blocks: BTreeSet<String>,
    /// The keys it reaches, for readers of Kit's text.
    pub keys: BTreeSet<String>,
    /// Whether it reaches no one block, so every suite that takes Kit.
    pub every: bool,
    /// The changed and derived keys.
    pub fields: BTreeSet<String>,
    /// Whether no changed line lacked a key.
    pub attributed: bool,
    /// The blocks of comment-only hunks.
    pub comment_blocks: BTreeSet<String>,
    /// The sections its changed lines touch.
    pub sections: BTreeSet<String>,
    /// The sections computed from those, beyond them.
    pub derived_sections: BTreeSet<String>,
    /// The first changed line no section holds, and why (None: every changed line placed).
    pub section_gap: Option<String>,
    /// The keys, sections and locals a hunk deletes.
    pub deleted: BTreeSet<String>,
    /// The Kit paths a hunk deletes, dotted (`Updraft.CourtBlock`).
    pub deleted_paths: BTreeSet<String>,
    /// Whether Kit's evaluated values decided it.
    pub values: ValuesCheck,
}

impl KitChange {
    /// A change no line range can place (`EVERY`).
    pub fn every() -> Self {
        Self {
            blocks: BTreeSet::new(),
            keys: BTreeSet::new(),
            every: true,
            fields: BTreeSet::new(),
            attributed: false,
            comment_blocks: BTreeSet::new(),
            sections: BTreeSet::new(),
            derived_sections: BTreeSet::new(),
            section_gap: Some(NO_RANGES.to_owned()),
            deleted: BTreeSet::new(),
            deleted_paths: BTreeSet::new(),
            values: ValuesCheck::NotRun,
        }
    }

    /// No change, the start of a merge (`NO_CHANGE`).
    pub fn no_change() -> Self {
        Self {
            every: false,
            attributed: true,
            section_gap: None,
            ..Self::every()
        }
    }

    /// The blocks of its touched and derived sections and of its deleted paths: a section's reader names its block.
    pub fn section_blocks(&self) -> BTreeSet<String> {
        let sections = self
            .sections
            .iter()
            .chain(&self.derived_sections)
            .chain(&self.deleted_paths);
        sections
            .filter_map(|s| s.split(sections::SECTION_DOT).next())
            .filter(|block| !block.is_empty())
            .map(str::to_owned)
            .collect()
    }

    /// Whether Kit's values were compared and none differs, so no Kit reader is reached.
    pub fn values_unchanged(&self) -> bool {
        self.values == ValuesCheck::Compared && self.blocks.is_empty() && !self.deletes()
    }

    /// Whether a hunk deletes a key, section or local, or a Kit path.
    pub fn deletes(&self) -> bool {
        !self.deleted.is_empty() || !self.deleted_paths.is_empty()
    }

    /// Each deleted path's own name, its last.
    pub fn deleted_names(&self) -> BTreeSet<String> {
        let last = |path: &String| path.rsplit(sections::SECTION_DOT).next().map(str::to_owned);
        self.deleted_paths.iter().filter_map(last).collect()
    }
}

/// Joins two sides' changes (`merge`).
pub fn merge(a: &KitChange, b: &KitChange) -> KitChange {
    KitChange {
        blocks: a.blocks.union(&b.blocks).cloned().collect(),
        keys: a.keys.union(&b.keys).cloned().collect(),
        every: a.every || b.every,
        fields: a.fields.union(&b.fields).cloned().collect(),
        attributed: a.attributed && b.attributed,
        comment_blocks: a.comment_blocks.union(&b.comment_blocks).cloned().collect(),
        sections: a.sections.union(&b.sections).cloned().collect(),
        derived_sections: a.derived_sections.union(&b.derived_sections).cloned().collect(),
        section_gap: a.section_gap.clone().or_else(|| b.section_gap.clone()),
        deleted: a.deleted.union(&b.deleted).cloned().collect(),
        deleted_paths: a.deleted_paths.union(&b.deleted_paths).cloned().collect(),
        values: if a.values == ValuesCheck::NotRun {
            b.values.clone()
        } else {
            a.values.clone()
        },
    }
}

/// A file's change from its two sides' texts and ranges (paired by order, as `git diff -U0` gives them): the sides'
/// [`merge`], with what its hunks delete.
pub fn file_change(
    p: &Patterns,
    old_text: &str,
    new_text: &str,
    old: &[(usize, usize)],
    new: &[(usize, usize)],
) -> KitChange {
    let (old_text, new_text) = (as_module(old_text), as_module(new_text));
    let mut change = merge(&kit_change(p, &old_text, old), &kit_change(p, &new_text, new));
    change.deleted = deleted::deleted_keys(p, &old_text, &new_text, old, new);
    change.deleted_paths = deleted::deleted_paths(p, &old_text, &new_text, old, new);
    change
}

/// Whether the run command can name fields: every changed line was attributed and a key came of it (`narrows`).
pub fn narrows(change: &KitChange) -> bool {
    change.attributed && !change.every && !change.fields.is_empty()
}

/// Every top-level block Kit's text defines (`block_names`).
pub fn block_names(p: &Patterns, text: &str) -> BTreeSet<String> {
    let text = as_module(text);
    let parsed = parse::parse(p, &text);
    let mut names: BTreeSet<String> = parsed.statements.iter().filter_map(|s| s.block.clone()).collect();
    for statement in parsed.statements.iter().filter(|s| s.kind == Kind::Compound) {
        names.extend(parsed.writes(p, statement).into_keys());
    }
    names
}

/// The change of `text`'s changed lines (`kit_change`). `ranges` is [(1-based first line, count)]; a count of 0 means a
/// deletion after that line, which counts as the line itself for blocks and changes no line for fields.
pub fn kit_change(p: &Patterns, text: &str, ranges: &[(usize, usize)]) -> KitChange {
    let text = as_module(text);
    let parsed = parse::parse(p, &text);
    let mut spread = Spread::new(p, &parsed);
    let mut unattributed = false;
    for &(first, count) in ranges {
        let start = first.saturating_sub(1);
        for i in start..start + count.max(1) {
            let Some(n) = parsed.owner.get(i).copied().flatten() else {
                unattributed = unattributed || count > 0;
                continue;
            };
            if is_comment_or_blank(parsed.lines[i]) {
                spread.seed_comment(i);
            } else if !spread.seed_line(i) && !spread.seed_reads(i) {
                unattributed = true;
            } else {
                let keys = parsed.enclosing_keys(p, &parsed.statements[n], i);
                spread.keys.extend(keys);
            }
        }
    }
    spread.run();
    let reached_nothing = spread.seen.iter().any(|item| matches!(item, Item::Local(_))) && spread.blocks.is_empty();
    let side = fields::attribute(p, &parsed, ranges);
    let derived = fields::derive(p, &parsed, &side.keys, &side.locals);
    let placed = sections::KitSections::new(p, &parsed).side(ranges);
    KitChange {
        blocks: spread.blocks,
        keys: spread.keys,
        every: unattributed || reached_nothing,
        fields: derived,
        attributed: side.attributed,
        comment_blocks: side.comment_blocks,
        sections: placed.sections,
        derived_sections: placed.derived,
        section_gap: placed.gap,
        deleted: BTreeSet::new(),
        deleted_paths: BTreeSet::new(),
        values: ValuesCheck::NotRun,
    }
}

/// Kit.Palette's named swatches spread through Kit's text; never attributed to fields (`palette_change`).
pub fn palette_change(p: &Patterns, text: &str, swatches: &BTreeSet<String>) -> KitChange {
    let parsed = parse::parse(p, text);
    let mut spread = Spread::new(p, &parsed);
    spread.blocks.insert(PALETTE_BLOCK.to_owned());
    for swatch in swatches {
        spread.add(Item::Field(PALETTE_BLOCK.to_owned(), Some(swatch.clone())));
    }
    spread.run();
    KitChange {
        blocks: spread.blocks,
        keys: spread.keys,
        every: swatches.is_empty(),
        fields: BTreeSet::new(),
        attributed: false,
        comment_blocks: BTreeSet::new(),
        sections: BTreeSet::new(),
        derived_sections: BTreeSet::new(),
        section_gap: Some(PALETTE_GAP.to_owned()),
        deleted: BTreeSet::new(),
        deleted_paths: BTreeSet::new(),
        values: ValuesCheck::NotRun,
    }
}
