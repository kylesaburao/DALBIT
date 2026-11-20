//! The printed lines (`report_lines`, `full_lines`, `numerics_lines`, `proof_lines` and
//! `rust_lines`), from an [`Analysis`] and the tree.

use std::collections::BTreeSet;

use crate::analyze::{Analysis, Pick, Tier, one_reason};
use crate::consts::{
    FULL_ONLY, FULL_REASON, FULL_SHARED, KIT_ENTRY, ONLY, PROOFS, RUN_LINE, RUST_CHECK, STADIUM_DATA, STADIUM_NOTE,
    is_kit_file, is_rust_tool,
};
use crate::kitmap::{self, KitChange, ValuesCheck};
use crate::kitreaders::{KitReaders, kit_hit};
use crate::patterns::Patterns;
use crate::py::shlex::quote;
use crate::reads::Reader;
use crate::suites::Suite;
use crate::tree::Tree;

/// The answer when no suite is listed.
const NO_SUITES: &str = "no suites to run";
/// The Kit line for a change that reaches no one block.
const KIT_EVERY: &str = "Kit: a change reaches no one block, so every suite that takes Kit";
/// The values line when every Kit value is the same at the base and the head.
const KIT_VALUES_SAME: &str = "Kit values: evaluated at the base and the head, all the same, so no Kit reader";
/// The values line when some differ.
const KIT_VALUES_DIFFER: &str =
    "Kit values: evaluated at the base and the head; the blocks below are those whose values differ";
/// The values line's start when they can't be compared.
const KIT_VALUES_UNAVAILABLE: &str = "Kit values: not compared, so Kit's changed lines decide: ";
/// The Kit blocks line's start.
const KIT_BLOCKS: &str = "Kit blocks changed: ";
/// The Kit blocks line when no block changed.
const KIT_NO_BLOCK: &str = "none";
/// The Kit fields line's start.
const KIT_FIELDS: &str = "Kit fields changed, derived ones included: ";
/// The extras note's start.
const EXTRA_NOTE: &str = "note: --only also matches ";
/// The wider line's start: the set a field read generically would need.
const WIDER_FIELD: &str = "wider, if the field is read generically: ";
/// The wider line's start for a deletion ([`crate::kitrule::KitRule::Deletes`]): the set without the deletion rule.
const WIDER_DELETION: &str = "wider, every reader of a block the deletion's lines reach: ";
/// The wider extras note's start.
const WIDER_EXTRA_NOTE: &str = "note: the wider line's --only also matches ";
/// The list separator.
const COMMA: &str = ", ";

/// The run line for `picks` (`run_line`).
pub fn run_line(picks: &[Pick]) -> String {
    let mut parts = vec![RUN_LINE.to_owned()];
    parts.extend(picks.iter().map(|p| format!("{ONLY} {}", quote(&p.name))));
    parts.join(" ")
}

/// The full-suite answer: the plain run line, why, and that it replaces any list (`full_lines`).
pub fn full_lines(reason: &str) -> Vec<String> {
    vec![
        RUN_LINE.to_owned(),
        format!("{FULL_REASON}{reason}"),
        FULL_ONLY.to_owned(),
    ]
}

/// Each tier's count; the smoke tier only when it lists a suite.
fn counts(result: &Analysis) -> String {
    let parts: Vec<String> = Tier::ALL
        .iter()
        .map(|t| (t, result.picks.iter().filter(|p| p.tier == *t).count()))
        .filter(|(t, n)| **t != Tier::Smoke || *n > 0)
        .map(|(t, n)| format!("{n} {}", t.as_str()))
        .collect();
    parts.join(COMMA)
}

/// The lines to print, the run line first; a full-suite answer lists no suites (`report_lines`).
pub fn report_lines(result: &Analysis) -> Vec<String> {
    if !result.full.is_empty() {
        let mut lines = full_lines(&format!("{FULL_SHARED}{}", result.full.join(COMMA)));
        lines.push(format!(
            "{} of {} suites read the change, not listed: the full run covers them ({})",
            result.picks.len(),
            result.total,
            counts(result)
        ));
        lines.extend(kit_lines(result));
        return lines;
    }
    let mut lines = vec![if result.picks.is_empty() {
        NO_SUITES.to_owned()
    } else {
        run_line(&result.picks)
    }];
    if !result.wider.is_empty() {
        let lead = match result.kit_rule {
            Some(crate::kitrule::KitRule::Deletes(_)) => WIDER_DELETION,
            _ => WIDER_FIELD,
        };
        lines.push(format!(
            "{lead}{} suites: {}",
            result.wider.len(),
            run_line(&result.wider)
        ));
    }
    lines.push(format!(
        "{} of {} suites: {}",
        result.picks.len(),
        result.total,
        counts(result)
    ));
    lines.extend(kit_lines(result));
    lines.extend(result.extras.iter().map(|n| format!("{EXTRA_NOTE}{n}")));
    lines.extend(result.wider_extras.iter().map(|n| format!("{WIDER_EXTRA_NOTE}{n}")));
    for tier in Tier::ALL {
        for pick in result.picks.iter().filter(|p| p.tier == tier) {
            lines.push(format!("  {} {}: {}", tier.as_str(), pick.name, pick.reason));
        }
    }
    lines
}

/// The line saying whether Kit's evaluated values decided the change.
fn values_line(change: &KitChange) -> Option<String> {
    match &change.values {
        ValuesCheck::NotRun => None,
        ValuesCheck::Compared if change.values_unchanged() => Some(KIT_VALUES_SAME.to_owned()),
        ValuesCheck::Compared => Some(KIT_VALUES_DIFFER.to_owned()),
        ValuesCheck::Unavailable(why) => Some(format!("{KIT_VALUES_UNAVAILABLE}{why}")),
    }
}

fn kit_lines(result: &Analysis) -> Vec<String> {
    let mut lines = Vec::new();
    if let Some(change) = &result.kit_change {
        lines.extend(values_line(change));
        if change.values_unchanged() {
            return lines;
        }
        if change.every {
            lines.push(KIT_EVERY.to_owned());
        } else {
            let blocks: Vec<&str> = change.blocks.iter().map(String::as_str).collect();
            let named = if blocks.is_empty() {
                KIT_NO_BLOCK.to_owned()
            } else {
                blocks.join(COMMA)
            };
            lines.push(format!("{KIT_BLOCKS}{named}"));
        }
        if kitmap::narrows(change) {
            let fields: Vec<&str> = change.fields.iter().map(String::as_str).collect();
            lines.push(format!("{KIT_FIELDS}{}", fields.join(COMMA)));
        }
    }
    lines.extend(result.kit_rule.as_ref().map(crate::kitrule::KitRule::line));
    lines
}

/// The show inputs and the README's commands, or the repr of the error that stopped the read.
pub type NumericsInputs = Result<(BTreeSet<String>, Vec<String>), String>;

/// The numerics reminder, when `changed` touches a show input (`numerics_lines`).
pub fn numerics_lines(inputs: &NumericsInputs, changed: &BTreeSet<String>) -> Vec<String> {
    let (inputs, commands) = match inputs {
        Ok(found) => found,
        Err(repr) => {
            return vec![format!(
                "which_suites: can't read the numerics inputs, so regenerate if in doubt: {repr}"
            )];
        }
    };
    let touched: Vec<&String> = inputs.intersection(changed).collect();
    if touched.is_empty() {
        return Vec::new();
    }
    let mut lines = vec![format!(
        "numerics show inputs changed ({}): regenerate, then check:",
        one_reason(touched)
    )];
    lines.extend(commands.iter().map(|c| format!("  {c}")));
    lines
}

/// eclipse_proofs.sh and rave_golden.sh, when the diff touches what ECLIPSE's dumps read (`proof_lines`).
pub fn proof_lines(
    tree: &Tree<'_>,
    p: &Patterns,
    changed: &[String],
    kit_change: Option<&KitChange>,
    base: &str,
) -> Vec<String> {
    let mut reader = Reader::new(tree, p);
    let mut readers = KitReaders::new(tree, p);
    let all_blocks = kitmap::block_names(p, &tree.text(KIT_ENTRY));
    let real: BTreeSet<String> = changed.iter().map(|c| tree.real(c)).collect();
    let code: BTreeSet<String> = real
        .iter()
        .filter(|c| !is_kit_file(c) && !STADIUM_DATA.iter().any(|s| c.starts_with(s)))
        .cloned()
        .collect();
    let kit_changed = real.iter().any(|c| is_kit_file(c)) && !kit_change.is_some_and(KitChange::values_unchanged);
    let every = KitChange::every();
    let mut lines = Vec::new();
    for (script, dump) in PROOFS {
        let (files, folders) = reader.closure([dump.to_owned()]);
        let hits: Vec<&String> = code.intersection(&files).collect();
        let mut reason = (!hits.is_empty()).then(|| one_reason(hits));
        let mut note = "";
        if reason.is_none() && kit_changed {
            let probe = Suite {
                name: script.to_owned(),
                roots: BTreeSet::from([dump.to_owned()]),
                folders: BTreeSet::new(),
                takes_kit: true,
                files,
                reach_folders: folders,
                built: BTreeSet::new(),
            };
            reason = kit_hit(&probe, &mut readers, kit_change.unwrap_or(&every), &all_blocks).map(|hit| hit.reason);
            note = STADIUM_NOTE;
        }
        if let Some(reason) = reason {
            lines.push(format!(
                "reminder, not run: sh {script} {base} (the diff touches what ECLIPSE runs: {reason}){note}"
            ));
        }
    }
    lines
}

/// The RUST_CHECK reminder, when `changed` touches the Rust tools (`rust_lines`).
pub fn rust_lines(changed: &BTreeSet<String>) -> Vec<String> {
    let touched: Vec<&String> = changed.iter().filter(|p| is_rust_tool(p)).collect();
    if touched.is_empty() {
        return Vec::new();
    }
    vec![format!(
        "reminder, not run: {RUST_CHECK} (the diff touches the Rust tools: {})",
        one_reason(touched)
    )]
}
