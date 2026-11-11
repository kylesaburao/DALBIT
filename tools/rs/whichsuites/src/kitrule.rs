//! docs/BUILDER.md "Heavy runs" item 3a for a Kit change ([`decide`] and [`KitRule`]): a branch whose Kit edits only
//! change or add values in named sections runs its own suites, those sections' readers, `prepared_freshness` and the
//! gate; the wide Kit set and the Seoul suites run only when a touched section is build-read ([`crate::buildread`]).
//!
//! The rule narrows when the change has line ranges, every changed line is on a section ([`crate::kitmap::sections`]:
//! not a function's code, a whole block's opening, a line in a statement that writes no Kit value, a local that reaches
//! none, or a line past Kit's last statement; a keyless value such as an array item counts for the table that holds
//! it), no hunk deletes a key, section or local, Kit.Palette didn't change, and the build's inputs can be read.
//! Otherwise every Kit reader stays, as without the rule.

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

/// Which part of the rule applies to a Kit change.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum KitRule {
    /// The rule can't narrow: why. Every Kit reader stays.
    Full(String),
    /// The touched sections, none build-read: the wide set and the Seoul suites are left out.
    Narrow(Vec<String>),
    /// The touched sections, and the first build-read one with what reads it: everything stays.
    BuildRead(Vec<String>, String),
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
    if !change.deleted.is_empty() {
        let names: Vec<&str> = change.deleted.iter().map(String::as_str).collect();
        return KitRule::Full(format!("a Kit hunk deletes {}", names.join(COMMA)));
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
        None => KitRule::Narrow(sections),
    }
}
