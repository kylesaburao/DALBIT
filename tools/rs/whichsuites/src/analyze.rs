//! The pure core (`analyze`): the suites for a set of changed paths, at their tiers, with the wider set
//! when a Kit change narrows, by key or by section, or deletes, by the deletion's readers ([`crate::kitrule`]), and the
//! process scripts' and the dashboard's own suites ([`crate::process`]).

use std::collections::BTreeSet;

use crate::consts::{
    ATTRIBUTED_EXTS, DOCS_PREFIX, KIT_ENTRY, ends_with_any, is_dash_tool, is_full_suite_file, is_kit_file,
    is_process_script, is_rust_tool, is_seoul_suite,
};
use crate::kitmap::{self, KitChange};
use crate::kitreaders::{KitReaders, deletion_hit, field_hit, kit_hit};
use crate::kitrule::{self, KitRule};
use crate::patterns::Patterns;
use crate::process::{dash_picks, is_dash_suite, process_picks};
use crate::py::path::dirname;
use crate::reads::{Folder, Reader};
use crate::suites::{Suite, build_suite, takes_kit};
use crate::tree::Tree;

/// A tier, in the order the report lists them (`TIERS`).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Tier {
    /// The suite's command or test file is the changed file (`TIER_DIRECT`).
    Direct,
    /// It reads the changed file transitively (`TIER_CLOSURE`).
    Closure,
    /// It reads a changed Kit field (`TIER_KIT`).
    Kit,
    /// It reads a folder holding the changed file by a name it can't resolve (`TIER_FOLDER`).
    Folder,
    /// It is the smoke run for a changed process script ([`crate::process`]); counted only when listed.
    Smoke,
}

impl Tier {
    /// Every tier in report order.
    pub const ALL: [Tier; 5] = [Tier::Direct, Tier::Closure, Tier::Kit, Tier::Folder, Tier::Smoke];

    /// The tier's name as printed.
    pub fn as_str(self) -> &'static str {
        match self {
            Tier::Direct => "direct",
            Tier::Closure => "closure",
            Tier::Kit => "kit-field",
            Tier::Folder => "folder",
            Tier::Smoke => "smoke",
        }
    }
}

/// A suite listed at a tier, with its reason (`Pick`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Pick {
    /// The suite's name.
    pub name: String,
    /// Its tier.
    pub tier: Tier,
    /// Why.
    pub reason: String,
}

/// What `analyze` finds (`Result`).
#[derive(Debug, Clone)]
pub struct Analysis {
    /// The run command's suites.
    pub picks: Vec<Pick>,
    /// How many suites there are.
    pub total: usize,
    /// The changed shared test infrastructure, sorted.
    pub full: Vec<String>,
    /// The changed code or data files no suite reads, sorted.
    pub unread: Vec<String>,
    /// The Kit change, when a Kit file changed.
    pub kit_change: Option<KitChange>,
    /// Suites `--only` would also run for the picks.
    pub extras: Vec<String>,
    /// The whole wider set when a Kit change narrows and it holds more, else empty.
    pub wider: Vec<Pick>,
    /// Which part of docs/BUILDER.md "Heavy runs" item 3a applied, when a Kit file changed.
    pub kit_rule: Option<KitRule>,
    /// Suites `--only` would also run for the wider set.
    pub wider_extras: Vec<String>,
}

/// The first of `paths` in order, and how many more (`_one_reason`).
pub fn one_reason<'a, I: IntoIterator<Item = &'a String>>(paths: I) -> String {
    let ordered: BTreeSet<&String> = paths.into_iter().collect();
    let mut it = ordered.iter();
    let first = it.next().map_or("", |s| s.as_str());
    let more = it.count();
    if more > 0 {
        format!("{first} and {more} more")
    } else {
        first.to_owned()
    }
}

/// The suites for `changed`. `suite_list` is [(name, command)]; `kit_changes` is the Kit files' change (None: no line
/// ranges, so every suite that takes Kit) (`analyze`).
pub fn analyze(
    tree: &Tree<'_>,
    p: &Patterns,
    suite_list: &[(String, String)],
    changed: &[String],
    kit_changes: Option<&KitChange>,
) -> Analysis {
    let mut reader = Reader::new(tree, p);
    let all_changed: BTreeSet<String> = changed.iter().map(|c| tree.real(c)).collect();
    let process: BTreeSet<String> = all_changed.iter().filter(|r| is_process_script(r)).cloned().collect();
    let rust: BTreeSet<String> = all_changed
        .iter()
        .filter(|r| is_rust_tool(r) && !is_process_script(r))
        .cloned()
        .collect();
    let real_changed: BTreeSet<String> = all_changed
        .into_iter()
        .filter(|r| !is_rust_tool(r) && !is_process_script(r))
        .collect();
    let full: Vec<String> = real_changed.iter().filter(|c| is_full_suite_file(c)).cloned().collect();
    let suites: Vec<Suite> = suite_list
        .iter()
        .map(|(name, cmd)| build_suite(tree, p, &mut reader, name, cmd))
        .collect();
    let kit_touched = real_changed.iter().any(|c| is_kit_file(c));
    let plain: BTreeSet<String> = real_changed.iter().filter(|c| !is_kit_file(c)).cloned().collect();
    let every = KitChange::every();
    let change = kit_changes.unwrap_or(&every);
    let all_blocks = kitmap::block_names(p, &tree.text(KIT_ENTRY));
    let mut readers = KitReaders::new(tree, p);
    let narrow = kit_touched && kitmap::narrows(change);
    let kit_rule = kit_touched.then(|| kitrule::decide(tree, p, &mut reader, change));
    let deletion = match &kit_rule {
        Some(KitRule::Deletes(d)) => Some(d),
        _ => None,
    };
    let mut picks = Vec::new();
    let mut wide_picks = Vec::new();
    let mut generic: BTreeSet<&str> = BTreeSet::new();
    let mut read_paths: BTreeSet<String> = full.iter().cloned().collect();
    for suite in &suites {
        let mut wide_reason = None;
        let mut main_reason = None;
        if kit_touched && takes_kit(suite, &mut reader) {
            let hit = kit_hit(suite, &mut readers, change, &all_blocks);
            if !narrow && hit.as_ref().is_some_and(|h| h.generic) {
                generic.insert(&suite.name);
            }
            wide_reason = hit.map(|h| h.reason);
            main_reason = match deletion {
                Some(d) => deletion_hit(suite, &mut readers, d, change, &all_blocks)
                    .map(|h| h.reason)
                    .or_else(|| narrow.then(|| field_hit(suite, &mut readers, change)).flatten()),
                None if narrow => field_hit(suite, &mut readers, change),
                None => wide_reason.clone(),
            };
        }
        let changed = Changed {
            plain: &plain,
            rust: &rust,
        };
        let pick = pick(suite, &changed, main_reason.clone(), &mut read_paths);
        let wide = self::pick(suite, &changed, wide_reason.or(main_reason), &mut read_paths);
        picks.extend(pick);
        wide_picks.extend(wide);
    }
    let not_read: BTreeSet<String> = plain.iter().filter(|p| !read_paths.contains(*p)).cloned().collect();
    let dash = dash_picks(&suites, &not_read, &names_of(&picks));
    let dash_suites = suites.iter().any(|s| is_dash_suite(&s.name));
    let unread = not_read
        .into_iter()
        .filter(|p| needs_a_reader(p) && !(dash_suites && is_dash_tool(p)))
        .collect();
    let names: BTreeSet<&str> = suites.iter().map(|s| s.name.as_str()).collect();
    let mut wider = if wide_picks.len() > picks.len() {
        wide_picks
    } else {
        Vec::new()
    };
    if kit_rule.as_ref().is_some_and(KitRule::narrows) {
        let (left_out, kept): (Vec<Pick>, Vec<Pick>) = picks
            .iter()
            .cloned()
            .partition(|pk| pk.tier == Tier::Kit && (generic.contains(pk.name.as_str()) || is_seoul_suite(&pk.name)));
        if !left_out.is_empty() && wider.is_empty() {
            wider = picks;
        }
        picks = kept;
    }
    let order: Vec<&str> = suites.iter().map(|s| s.name.as_str()).collect();
    let added: Vec<Pick> = dash
        .into_iter()
        .chain(process_picks(
            &mut reader,
            &suites,
            suite_list,
            &process,
            &names_of(&picks),
        ))
        .collect();
    picks = in_suite_order(&order, picks, &added);
    if !wider.is_empty() {
        let fresh: Vec<Pick> = added
            .iter()
            .filter(|a| !names_of(&wider).contains(&a.name))
            .cloned()
            .collect();
        wider = in_suite_order(&order, wider, &fresh);
    }
    Analysis {
        extras: extras(&names, &picks),
        wider_extras: extras(&names, &wider),
        picks,
        total: suites.len(),
        full,
        unread,
        kit_change: kit_touched.then(|| change.clone()),
        wider,
        kit_rule,
    }
}

/// Suites `--only` would also run for `picks`: those whose name holds a selected name (`_extras`).
pub fn extras(names: &BTreeSet<&str>, picks: &[Pick]) -> Vec<String> {
    let selected: BTreeSet<&str> = picks.iter().map(|p| p.name.as_str()).collect();
    names
        .iter()
        .filter(|n| !selected.contains(*n) && selected.iter().any(|s| n.contains(s)))
        .map(|n| (*n).to_owned())
        .collect()
}

/// The names of `picks`.
fn names_of(picks: &[Pick]) -> BTreeSet<String> {
    picks.iter().map(|p| p.name.clone()).collect()
}

/// `picks` and `added` (no name in both) in the order of `order`, the suites' discovery order.
fn in_suite_order(order: &[&str], picks: Vec<Pick>, added: &[Pick]) -> Vec<Pick> {
    let mut all = picks;
    all.extend(added.iter().cloned());
    all.sort_by_key(|pk| order.iter().position(|n| *n == pk.name));
    all
}

/// Whether an unread changed file forces the full run: a code or data file outside docs/. A file under docs/
/// (a docs tool included) that no suite reads selects no suite.
fn needs_a_reader(path: &str) -> bool {
    ends_with_any(path, &ATTRIBUTED_EXTS) && !path.starts_with(DOCS_PREFIX)
}

/// The changed paths a suite is picked by.
struct Changed<'c> {
    /// The changed paths but Kit's files, the process scripts and the Rust tools.
    plain: &'c BTreeSet<String>,
    /// The changed paths under RUST_TOOLS_PREFIX but the process tools': they select only a suite that builds them
    /// ([`Suite::built`]).
    rust: &'c BTreeSet<String>,
}

/// The suite's pick at its first tier that holds a changed path; every changed path it reads at any tier goes into
/// `read_paths` (`_pick`). A changed Rust tool it builds is a closure read.
fn pick(
    suite: &Suite,
    changed: &Changed<'_>,
    kit_reason: Option<String>,
    read_paths: &mut BTreeSet<String>,
) -> Option<Pick> {
    let plain = changed.plain;
    let direct: Vec<&String> = plain.intersection(&suite.roots).collect();
    let closure: Vec<&String> = plain
        .intersection(&suite.files)
        .chain(changed.rust.intersection(&suite.built))
        .collect();
    let in_folder: Vec<&String> = plain.iter().filter(|p| under(p, &suite.reach_folders)).collect();
    read_paths.extend(direct.iter().chain(&closure).chain(&in_folder).map(|p| (*p).clone()));
    let make = |tier, reason| {
        Some(Pick {
            name: suite.name.clone(),
            tier,
            reason,
        })
    };
    if !direct.is_empty() {
        return make(Tier::Direct, one_reason(direct));
    }
    if !closure.is_empty() {
        return make(Tier::Closure, one_reason(closure));
    }
    if let Some(reason) = kit_reason {
        return make(Tier::Kit, reason);
    }
    if !in_folder.is_empty() {
        return make(Tier::Folder, one_reason(in_folder));
    }
    None
}

fn under(path: &str, folders: &BTreeSet<Folder>) -> bool {
    let parent = dirname(path);
    folders.iter().any(|(folder, recursive)| {
        parent == *folder || (*recursive && path.strip_prefix(folder.as_str()).is_some_and(|r| r.starts_with('/')))
    })
}
