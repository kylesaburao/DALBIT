//! which_suites under a hold (`show_data_prefixes`, `hold_blockers`, `suite_reach`, `apply_hold` and
//! `hold_report`): the run line without the picks that would run a held suite or one reaching it, a LEFT_OUT line per
//! pick left out, the hold's line and the landing verdict.

use std::collections::{BTreeMap, BTreeSet};

use crate::analyze::{Analysis, extras};
use crate::consts::{KIT_FILES, NUMERICS_MANIFEST, NUMERICS_TOOLS, PLAN_FILE};
use crate::discover::suite_script;
use crate::error::Error;
use crate::hold::{self, Hold};
use crate::numerics::numerics_inputs;
use crate::patterns::Patterns;
use crate::py::re::group;
use crate::reads::Reader;
use crate::suites::build_suite;
use crate::tree::Tree;

/// The show data's generator (`SHOW_GENERATOR`).
pub const SHOW_GENERATOR: &str = "docs/detail-notes/45-precomputed-shows/tools/generate.py";
/// The manifests beside it that are show data (`SHOW_MANIFEST_SUFFIX`).
const SHOW_MANIFEST_SUFFIX: &str = "manifest.json";
/// A numerics input `<path>#<part>` hashes part of its path's text (`NUMERICS_INPUT_PART`).
pub const NUMERICS_INPUT_PART: char = '#';
/// The interim rule's folders: a branch touching one lands after the clear (`HOLD_BLOCKED_PREFIXES`).
pub const HOLD_BLOCKED_PREFIXES: [&str; 2] = ["studio/context/", "studio/build/"];

/// A hold blocker for a landing rule input that can't be read (`UNREADABLE_INPUT`).
pub fn unreadable_input(path: &str) -> String {
    format!("{path} (unreadable)")
}

/// The show data folders (SHOW_GENERATOR's GENERATED_SINKS line) and the manifests beside it, as path prefixes; None
/// when the generator's line can't be found (`show_data_prefixes`).
pub fn show_data_prefixes(tree: &Tree<'_>, p: &Patterns) -> Option<Vec<String>> {
    let text = tree.text(SHOW_GENERATOR);
    let line = p.show_sinks_line.find(&text)?.as_str();
    let base = p.show_sink_base.captures(line)?;
    let base = group(&base, 1);
    let mut prefixes: Vec<String> = p
        .show_sink_name
        .captures_iter(line)
        .map(|name| format!("{base}/{}/", group(&name, 1)))
        .collect();
    let mut manifests: Vec<String> = tree
        .in_folder(NUMERICS_TOOLS, false)
        .into_iter()
        .filter(|f| f.ends_with(SHOW_MANIFEST_SUFFIX))
        .collect();
    manifests.sort();
    prefixes.extend(manifests);
    Some(prefixes)
}

/// The changed paths (real) that keep a branch from landing during a hold, an unreadable input first
/// (`hold_blockers`).
pub fn hold_blockers(tree: &Tree<'_>, p: &Patterns, changed: &BTreeSet<String>) -> Result<Vec<String>, Error> {
    let mut files: BTreeSet<String> = KIT_FILES.iter().map(|f| (*f).to_owned()).collect();
    files.insert(PLAN_FILE.to_owned());
    let mut prefixes: Vec<String> = HOLD_BLOCKED_PREFIXES.iter().map(|x| (*x).to_owned()).collect();
    let mut unread = Vec::new();
    match numerics_inputs(tree)? {
        Ok(items) => {
            for item in items {
                let Some(input) = item else {
                    return Err(Error::ManifestType("an input is not text".to_owned()));
                };
                files.insert(input.split(NUMERICS_INPUT_PART).next().unwrap_or_default().to_owned());
            }
        }
        Err(_) => unread.push(unreadable_input(NUMERICS_MANIFEST)),
    }
    match show_data_prefixes(tree, p) {
        Some(found) => prefixes.extend(found),
        None => unread.push(unreadable_input(SHOW_GENERATOR)),
    }
    unread.extend(hold::landing_blockers(changed, &files, &prefixes));
    Ok(unread)
}

/// For each suite of `suite_list` in `names`, the other suites whose own script its closure reads (`suite_reach`).
pub fn suite_reach(
    tree: &Tree<'_>,
    p: &Patterns,
    suite_list: &[(String, String)],
    names: &BTreeSet<String>,
) -> BTreeMap<String, BTreeSet<String>> {
    let mut reader = Reader::new(tree, p);
    let scripts: BTreeMap<String, &str> = suite_list
        .iter()
        .map(|(name, _)| (suite_script(name), name.as_str()))
        .collect();
    let mut reach = BTreeMap::new();
    for (name, cmd) in suite_list {
        if names.contains(name) {
            let files = build_suite(tree, p, &mut reader, name, cmd).files;
            let reached = files
                .iter()
                .filter_map(|f| scripts.get(f))
                .filter(|s| **s != name)
                .map(|s| (*s).to_owned());
            reach.insert(name.clone(), reached.collect());
        }
    }
    reach
}

/// `result` without the picks the hold leaves out, and the lines to print: a LEFT_OUT line per pick, the hold's
/// line and the verdict (`apply_hold`).
pub fn apply_hold(
    result: &Analysis,
    hold: &Hold,
    reach: &BTreeMap<String, BTreeSet<String>>,
    names: &[String],
    blockers: &[String],
) -> (Analysis, Vec<String>) {
    let picked: Vec<String> = result
        .picks
        .iter()
        .chain(&result.wider)
        .map(|p| p.name.clone())
        .collect();
    let out = hold::left_out(hold, &picked, names, reach);
    let kept = |p: &&crate::analyze::Pick| !out.iter().any(|(name, _)| *name == p.name);
    let picks: Vec<_> = result.picks.iter().filter(kept).cloned().collect();
    let wider: Vec<_> = result.wider.iter().filter(kept).cloned().collect();
    let wider = if wider.len() > picks.len() { wider } else { Vec::new() };
    let all: BTreeSet<&str> = names.iter().map(String::as_str).collect();
    let kept = Analysis {
        extras: extras(&all, &picks),
        wider_extras: extras(&all, &wider),
        picks,
        wider,
        ..result.clone()
    };
    let needs_full = !result.full.is_empty() || !result.unread.is_empty();
    let mut lines: Vec<String> = out.into_iter().map(|(_, line)| line).collect();
    lines.push(hold.line());
    lines.push(hold::verdict(hold, needs_full, blockers));
    (kept, lines)
}

/// `apply_hold` under `hold`, or `result` and no lines when there is none (`hold_report`).
pub fn hold_report(
    tree: &Tree<'_>,
    p: &Patterns,
    suite_list: &[(String, String)],
    result: Analysis,
    changed: &BTreeSet<String>,
    hold: Option<&Hold>,
) -> Result<(Analysis, Vec<String>), Error> {
    let Some(hold) = hold else {
        return Ok((result, Vec::new()));
    };
    let names: Vec<String> = suite_list.iter().map(|(name, _)| name.clone()).collect();
    let picked: Vec<String> = result
        .picks
        .iter()
        .chain(&result.wider)
        .map(|p| p.name.clone())
        .collect();
    let reach = suite_reach(tree, p, suite_list, &hold::selected_by(&picked, &names));
    let mut blockers = hold_blockers(tree, p, changed)?;
    let out: BTreeSet<String> = hold::left_out(hold, &picked, &names, &reach)
        .into_iter()
        .map(|(name, _)| name)
        .collect();
    blockers.extend(held_builds(tree, p, suite_list, &out, changed));
    Ok(apply_hold(&result, hold, &reach, &names, &blockers))
}

/// The changed paths a left-out suite builds ([`crate::suites::Suite::built`]), sorted: a crate a held suite's
/// generator is built from changes what that suite checks, as a changed page under HOLD_BLOCKED_PREFIXES does, so the
/// branch lands after the clear (`held_builds`).
pub fn held_builds(
    tree: &Tree<'_>,
    p: &Patterns,
    suite_list: &[(String, String)],
    out: &BTreeSet<String>,
    changed: &BTreeSet<String>,
) -> Vec<String> {
    let mut reader = Reader::new(tree, p);
    let mut found = BTreeSet::new();
    for (name, cmd) in suite_list.iter().filter(|(name, _)| out.contains(name)) {
        let built = build_suite(tree, p, &mut reader, name, cmd).built;
        found.extend(changed.intersection(&built).cloned());
    }
    found.into_iter().collect()
}
