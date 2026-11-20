//! docs/BUILDER.md "Heavy runs" item 3a for a Kit change ([`decide`] and [`KitRule`]): a branch whose Kit edits only
//! change or add values in named sections runs its own suites, those sections' readers and the gate; the wide Kit set
//! and the Seoul suites run only when a touched section is build-read ([`crate::buildread`]).
//!
//! The rule narrows when the change was decided by Kit's values ([`crate::kitvalues`]: its sections are those whose
//! values differ), or when it has line ranges, every changed line is on a section ([`crate::kitmap::sections`]:
//! not a function's code, a whole block's opening, a line in a statement that writes no Kit value, a local that reaches
//! none, or a line past Kit's last statement; a keyless value such as an array item counts for the table that holds
//! it), Kit.Palette didn't change, and the build's inputs can be read. Otherwise every Kit reader stays, as without the
//! rule. When a hunk deletes a key, section, local or Kit path and nothing is build-read ([`KitRule::Deletes`]), the
//! Kit-field suites are the readers of the touched sections' blocks or of a deleted path's own name, and every reader
//! Kit's names can't clear (it indexes or iterates Kit, reads a whole tree or names no block), Seoul suites among them
//! ([`crate::kitreaders::deletion_hit`]); a change that deletes nothing keeps the value rule's picks.

use std::collections::BTreeSet;

use crate::buildread::{BuildReads, build_files};
use crate::consts::KIT_ENTRY;
use crate::kitmap::KitChange;
use crate::patterns::Patterns;
use crate::reads::Reader;
use crate::tree::Tree;

/// The rule's name in the printed line.
const RULE: &str = "BUILDER.md 3a";
/// The full rule's reason when a change reaches no one block and names no line.
const NO_ONE_BLOCK: &str = "a Kit change reaches no one block";
/// The section list when no value line changed.
const NO_SECTION: &str = "none (no value line changed)";
/// Marks a build-read section the change derives rather than touches.
const DERIVED: &str = ", computed from the change";
/// Joins names in the printed line.
const COMMA: &str = ", ";
/// The deletion line's blocks when no section holds one.
const NO_BLOCK: &str = "no block";
/// Joins block names in the printed line.
const BLOCK_JOIN: &str = ", Kit.";

/// A deleting change the build doesn't read: what it deletes and touches, and what its readers name.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Deletion {
    /// The deleted Kit paths, dotted, or the deleted names when no path is placed.
    pub deleted: Vec<String>,
    /// The touched sections.
    pub sections: Vec<String>,
    /// The sections' blocks a reader names to be kept.
    pub blocks: BTreeSet<String>,
    /// The deleted paths' own names a reader names to be kept.
    pub names: BTreeSet<String>,
}

/// Which part of the rule applies to a Kit change.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum KitRule {
    /// The rule can't narrow: why. Every Kit reader stays.
    Full(String),
    /// The touched sections, none build-read: the wide set and the Seoul suites are left out.
    Narrow(Vec<String>),
    /// The touched sections, and the first build-read one with what reads it: everything stays.
    BuildRead(Vec<String>, String),
    /// A hunk deletes, nothing build-read: the deletion's readers and every generic Kit reader stay.
    Deletes(Deletion),
}

impl KitRule {
    /// Whether the run command leaves out the wide set and the Seoul suites.
    pub fn narrows(&self) -> bool {
        matches!(self, Self::Narrow(_))
    }

    /// The line saying which part of the rule applied.
    pub fn line(&self) -> String {
        let list = |sections: &[String]| {
            if sections.is_empty() {
                NO_SECTION.to_owned()
            } else {
                sections.join(COMMA)
            }
        };
        match self {
            Self::Full(why) => {
                format!("kit: {why}: every Kit reader kept ({RULE} narrows only value changes in named sections)")
            }
            Self::Narrow(sections) => format!(
                "kit: sections {}; not build-read: wide set and Seoul suites left out ({RULE})",
                list(sections)
            ),
            Self::BuildRead(sections, by) => format!(
                "kit: sections {}; build-read ({by}): wide set and Seoul suites kept ({RULE})",
                list(sections)
            ),
            Self::Deletes(d) => {
                let blocks: Vec<&str> = d.blocks.iter().map(String::as_str).collect();
                let named = if blocks.is_empty() {
                    NO_BLOCK.to_owned()
                } else {
                    format!("Kit.{}", blocks.join(BLOCK_JOIN))
                };
                format!(
                    "kit: a Kit hunk deletes {}; sections {}; not build-read: only readers of {named} or a deleted \
                     name, and every generic Kit reader, kept ({RULE} deletions)",
                    d.deleted.join(COMMA),
                    list(&d.sections),
                )
            }
        }
    }
}

/// The rule for `change` on `tree`.
pub fn decide(tree: &Tree<'_>, p: &Patterns, reader: &mut Reader<'_, '_>, change: &KitChange) -> KitRule {
    if let Some(gap) = &change.section_gap {
        return KitRule::Full(gap.clone());
    }
    if change.every {
        return KitRule::Full(NO_ONE_BLOCK.to_owned());
    }
    let files = match build_files(tree, reader) {
        Ok(Ok(files)) => files,
        Ok(Err(why)) => return KitRule::Full(why),
        Err(error) => return KitRule::Full(format!("the build's files can't be listed ({error})")),
    };
    let reads = match BuildReads::scan(tree, p, &files, &tree.text(KIT_ENTRY)) {
        Ok(reads) => reads,
        Err(error) => return KitRule::Full(format!("the build's reads can't be scanned ({error})")),
    };
    let sections: Vec<String> = change.sections.iter().cloned().collect();
    let derived = change.derived_sections.iter().map(|s| (s, DERIVED));
    let touched = change.sections.iter().map(|s| (s, "")).chain(derived);
    match touched
        .into_iter()
        .find_map(|(s, note)| reads.reader_of(s).map(|by| format!("{s}{note}: {by}")))
    {
        Some(by) => KitRule::BuildRead(sections, by),
        None if !change.deletes() => KitRule::Narrow(sections),
        None => KitRule::Deletes(deletion(change, sections)),
    }
}

/// What a deleting change's readers name.
fn deletion(change: &KitChange, sections: Vec<String>) -> Deletion {
    let shown = if change.deleted_paths.is_empty() {
        &change.deleted
    } else {
        &change.deleted_paths
    };
    Deletion {
        deleted: shown.iter().cloned().collect(),
        sections,
        blocks: change.section_blocks(),
        names: change.deleted_names(),
    }
}
