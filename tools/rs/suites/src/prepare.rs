//! What a run works out before its suites start, beyond the Python's: the shared cache's stores, each suite's result
//! key, and the work items (which suites share a slot). Every way this loses the cache warns on stderr once and runs
//! the suites uncached, so stdout stays the Python's.

use std::collections::BTreeSet;
use std::io::{self, Write};
use std::path::Path;

use common::machine_lock::Pool;

use crate::batch::{budget, plan, weight};
use crate::closure::{ClosureSource, Manifest};
use crate::discover::Suite;
use crate::hooks::{Modes, SuiteKey};
use crate::key::{KeyContext, Keyed};
use crate::patterns::Patterns;
use crate::record::{Results, Times};
use crate::repo;

/// Starts this tool's warnings on stderr.
const WARN_PREFIX: &str = "run_suites: ";

fn warn(what: &str) {
    let _ = writeln!(io::stderr(), "{WARN_PREFIX}{what}");
}

/// The shared cache's results and times for the repo at `root` (the main checkout's `cache/`); none, with a
/// warning, when git can't say where that is.
pub fn stores(root: &Path) -> (Option<Results>, Option<Times>) {
    let shared = match repo::shared_root(root) {
        Ok(shared) => shared,
        Err(error) => {
            warn(&format!("no shared cache, so no times and no results: {error}"));
            return (None, None);
        }
    };
    let opened = Results::open(&shared).and_then(|r| Ok((r, Times::open(&shared)?)));
    match opened {
        Ok((results, times)) => (Some(results), Some(times)),
        Err(error) => {
            warn(&format!("no shared cache: {error}"));
            (None, None)
        }
    }
}

/// Each suite's key whenever there is a manifest (the times file shows keys with the cache off too, which the replay
/// compares); `None` for a suite with no fresh closure. Warns once for a missing manifest when the modes need keys,
/// and once for the suites without a fresh closure.
pub fn keys(root: &Path, suites: &[Suite], manifest: &Result<Manifest, String>, modes: Modes) -> Vec<Option<SuiteKey>> {
    let none = || suites.iter().map(|_| None).collect();
    let needed = modes.cache || modes.known_red;
    let source = match manifest {
        Ok(source) => source,
        Err(why) => {
            if needed {
                warn(&format!("every suite runs uncached: {why}"));
            }
            return none();
        }
    };
    let context = match KeyContext::new(root, source.infra(), source.kit_files()) {
        Ok(context) => context,
        Err(error) => {
            warn(&format!("every suite runs uncached: {error}"));
            return none();
        }
    };
    let mut stale = Vec::new();
    let keys = suites
        .iter()
        .map(|suite| {
            let closure = match source.closure(suite) {
                Ok(closure) => closure,
                Err(why) => {
                    stale.push(why);
                    return None;
                }
            };
            let keyed = match context.key(suite, &closure) {
                Ok(keyed) => keyed,
                Err(error) => Keyed::Uncacheable(error.to_string()),
            };
            let mut files: BTreeSet<String> = closure.files.clone();
            files.extend(source.infra().iter().cloned());
            if closure.takes_kit {
                files.extend(source.kit_files().iter().cloned());
            }
            Some(SuiteKey { keyed, files })
        })
        .collect();
    if let Some(first) = stale.first() {
        warn(&format!(
            "{} suites run uncached, their closure stale or unknown (first: {first})",
            stale.len()
        ));
    }
    keys
}

/// The work items: light suites batched on one slot by their last measured seconds and the pool's free slots now
/// ([`crate::batch`]).
pub fn items(suites: &[Suite], times: Option<&Times>, patterns: &Patterns, pool: &Pool) -> Vec<Vec<usize>> {
    let weights: Vec<_> = suites
        .iter()
        .map(|suite| {
            let measured = times.and_then(|t| match t.get(suite) {
                Ok(found) => found,
                Err(error) => {
                    warn(&format!("the time of {} wasn't read: {error}", suite.name));
                    None
                }
            });
            weight(measured, patterns.plain_luau.is_match(&suite.cmd))
        })
        .collect();
    let free = match pool.probe_held() {
        Ok(held) => pool.size().saturating_sub(held.len()),
        Err(error) => {
            warn(&format!(
                "the pool's free slots weren't read, so batches assume none: {error}"
            ));
            0
        }
    };
    plan(&weights, budget(&weights, free))
}
