//! The process scripts' and the dashboard's own suites ([`process_picks`], [`dash_picks`]).
//!
//! A process script ([`crate::consts::PROCESS_SCRIPTS`] and [`crate::consts::PROCESS_CRATES`]) is how suites are held,
//! run and landed, not what they check, so a change to one runs:
//! - its own tests: the suites whose own test file (a root of the suite's command) reads it directly, at the closure
//!   tier; suites that reach it through a module they load (the Seoul suites through seoul_plan.py's hold guard) are
//!   not listed for it. A Rust process tool's own tests are RUST_CHECK's, named by its reminder;
//! - the smoke run: a real run of a few fast suites through run_suites, one per [`SMOKE_KINDS`] runner kind, each the
//!   suite of that kind with the fewest files in its closure (ties by name), at the smoke tier. The rule is static, from
//!   the tree alone, so the same tree always smokes the same suites.
//!
//! The dashboard's tools are a suite root ([`crate::discover::SUITE_ROOTS`]): a tools/dash/ change that no suite is
//! found to read (its pages, or a module its tests load by a name the walk can't follow) runs every suite under it, at
//! the folder tier.

use std::collections::BTreeSet;

use crate::analyze::{Pick, Tier, one_reason};
use crate::consts::{BUNDLE_RUNNER, is_dash_tool};
use crate::reads::Reader;
use crate::suites::Suite;

/// A plain Luau test's command start: run_suites batches these light suites on one slot.
const PLAIN_LUAU: &str = "luau ";
/// A Python suite's command start; a bundled suite's goes on with BUNDLE_RUNNER.
const PYTHON: &str = "python3 ";
/// What separates two commands in one suite's command line: a chained suite is no runner kind of its own.
const CHAINED: &str = "&&";
/// A plain Luau test (light and batched).
const LUAU_KIND: &str = "luau";
/// A bundled Luau test (luau_bundle's Kit and sources).
const BUNDLE_KIND: &str = "luau_bundle";
/// A Python suite.
const PYTHON_KIND: &str = "python3";

/// The runner kinds the smoke run covers, in its order.
pub const SMOKE_KINDS: [&str; 3] = [LUAU_KIND, BUNDLE_KIND, PYTHON_KIND];

/// The runner kind of a suite's command, by its start; None for any other command.
fn kind_of(cmd: &str) -> Option<&'static str> {
    if cmd.contains(CHAINED) {
        None
    } else if cmd.starts_with(PLAIN_LUAU) {
        Some(LUAU_KIND)
    } else if let Some(rest) = cmd.strip_prefix(PYTHON) {
        Some(if rest.starts_with(BUNDLE_RUNNER) {
            BUNDLE_KIND
        } else {
            PYTHON_KIND
        })
    } else {
        None
    }
}

/// The smoke run's suites: per kind, the suite with the fewest closure files, ties by name; `(name, kind)` in
/// [`SMOKE_KINDS`] order.
pub fn smoke_suites(suites: &[Suite], commands: &[(String, String)]) -> Vec<(String, &'static str)> {
    SMOKE_KINDS
        .iter()
        .filter_map(|label| {
            suites
                .iter()
                .zip(commands)
                .filter(|(_, (_, cmd))| kind_of(cmd) == Some(*label))
                .min_by(|(a, _), (b, _)| a.files.len().cmp(&b.files.len()).then_with(|| a.name.cmp(&b.name)))
                .map(|(s, _)| (s.name.clone(), *label))
        })
        .collect()
}

/// The picks a change to the process scripts `process` adds to `picked` (the names already listed): each process
/// script's own tests, then the smoke run, none already picked.
pub fn process_picks(
    reader: &mut Reader<'_, '_>,
    suites: &[Suite],
    commands: &[(String, String)],
    process: &BTreeSet<String>,
    picked: &BTreeSet<String>,
) -> Vec<Pick> {
    if process.is_empty() {
        return Vec::new();
    }
    let mut taken = picked.clone();
    let mut out = Vec::new();
    for suite in suites {
        let read: Vec<&String> = process
            .iter()
            .filter(|path| suite.roots.iter().any(|root| reader.reads(root).files.contains(*path)))
            .collect();
        if !read.is_empty() && taken.insert(suite.name.clone()) {
            out.push(Pick {
                name: suite.name.clone(),
                tier: Tier::Closure,
                reason: one_reason(read),
            });
        }
    }
    let why = one_reason(process);
    for (name, kind) in smoke_suites(suites, commands) {
        if taken.insert(name.clone()) {
            out.push(Pick {
                name,
                tier: Tier::Smoke,
                reason: format!("the {kind} suite with the fewest files, for {why}"),
            });
        }
    }
    out
}

/// Whether a suite's name is one of the dashboard's (named by its full path under DASH_TOOLS).
pub fn is_dash_suite(name: &str) -> bool {
    is_dash_tool(name)
}

/// Every dashboard suite not in `picked`, at the folder tier, for the tools/dash/ paths of `unread` (changed paths
/// no suite is found to read).
pub fn dash_picks(suites: &[Suite], unread: &BTreeSet<String>, picked: &BTreeSet<String>) -> Vec<Pick> {
    let paths: Vec<&String> = unread.iter().filter(|p| is_dash_tool(p)).collect();
    if paths.is_empty() {
        return Vec::new();
    }
    let reason = one_reason(paths);
    suites
        .iter()
        .filter(|s| is_dash_suite(&s.name) && !picked.contains(&s.name))
        .map(|s| Pick {
            name: s.name.clone(),
            tier: Tier::Folder,
            reason: reason.clone(),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::consts::{DASH_TOOLS, LUAU_EXT};

    #[test]
    fn kinds_are_told_by_the_commands_start() {
        let bundle = format!("python3 {BUNDLE_RUNNER} studio/a/tests/x{LUAU_EXT} kit");
        assert_eq!(kind_of(&bundle), Some(BUNDLE_KIND));
        assert_eq!(kind_of("luau studio/a/tests/x.luau"), Some(LUAU_KIND));
        assert_eq!(kind_of("python3 studio/a/tests/x.py"), Some(PYTHON_KIND));
        assert_eq!(kind_of("sh studio/a/tests/x.sh"), None);
        assert_eq!(
            kind_of("luau studio/a/tests/x.luau && luau studio/a/tests/y.luau"),
            None
        );
        assert!(is_dash_suite(&format!("{DASH_TOOLS}/tests/test_x.py")) && !is_dash_suite("a/tests/x.py"));
    }
}
