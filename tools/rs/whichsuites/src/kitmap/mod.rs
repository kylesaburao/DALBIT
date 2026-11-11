//! Maps changed lines of Kit's source to the top-level `Kit.X` blocks and the keys they change: a port of
//! studio/gates/which_suites_kit.py, whose docstring is the spec. Pure: it takes text and line ranges.
//!
//! [`kit_change`] gives a side's [`KitChange`]; [`merge`] joins the old side's and the new side's, from
//! [`KitChange::no_change`]. [`palette_change`] spreads Kit.Palette's changed swatches; [`block_names`] lists Kit's
//! blocks; [`narrows`] says the whole change was attributed to fields. A whole-file change has no line ranges:
//! [`KitChange::every`].

mod fields;
mod parse;
mod spread;

use std::collections::BTreeSet;

pub use parse::{Item, code_of};

use crate::patterns::Patterns;
use parse::{Kind, is_comment_or_blank};
use spread::Spread;

/// Kit.Palette's block name (`PALETTE_BLOCK`, which_suites_kit.py).
pub const PALETTE_BLOCK: &str = "Palette";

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
        }
    }

    /// No change, the start of a merge (`NO_CHANGE`).
    pub fn no_change() -> Self {
        Self {
            every: false,
            attributed: true,
            ..Self::every()
        }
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
    }
}

/// Whether the run command can name fields: every changed line was attributed and a key came of it (`narrows`).
pub fn narrows(change: &KitChange) -> bool {
    change.attributed && !change.every && !change.fields.is_empty()
}

/// Every top-level block Kit's text defines (`block_names`).
pub fn block_names(p: &Patterns, text: &str) -> BTreeSet<String> {
    let parsed = parse::parse(p, text);
    let mut names: BTreeSet<String> = parsed.statements.iter().filter_map(|s| s.block.clone()).collect();
    for statement in parsed.statements.iter().filter(|s| s.kind == Kind::Compound) {
        names.extend(parsed.writes(p, statement).into_keys());
    }
    names
}

/// The change of `text`'s changed lines (`kit_change`). `ranges` is [(1-based first line, count)]; a count of 0 means a
/// deletion after that line, which counts as the line itself for blocks and changes no line for fields.
pub fn kit_change(p: &Patterns, text: &str, ranges: &[(usize, usize)]) -> KitChange {
    let parsed = parse::parse(p, text);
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
    KitChange {
        blocks: spread.blocks,
        keys: spread.keys,
        every: unattributed || reached_nothing,
        fields: derived,
        attributed: side.attributed,
        comment_blocks: side.comment_blocks,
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
    }
}
