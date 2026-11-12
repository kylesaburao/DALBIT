//! What a run works out before its suites start, beyond the Python's: the shared cache's stores, each suite's result
//! key, and the work items (which suites share a slot). Every way this loses the cache warns on stderr once and runs
//! the suites uncached, so each suite's lines stay the Python's (the DONE line then counts no hits).

use std::collections::BTreeSet;
use std::io::{self, Write};
use std::path::Path;

use common::machine_lock::Pool;
use whichsuites::consts::{FULL_SUITE_FILES, KIT_FILES};

use crate::batch::{budget, plan, weight};
use crate::closure::Closures;
use crate::hooks::{Modes, SuiteKey};
use crate::key::{KeyContext, Keyed};
use crate::patterns::Patterns;
use crate::record::{Results, Times};
use crate::repo;
use crate::select::Suite;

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

/// Each suite's key, when the modes need keys or `logged` (the times file shows keys with the cache off too, which the
/// replay compares); all `None` otherwise, so a `--no-cache` run without `--known-red` or `--log` walks nothing. The
/// closures are walked here, in-process, for these suites only. Warns once, and runs every suite uncached, when the
/// walk or the key's shared part fails.
pub fn keys(root: &Path, suites: &[Suite], patterns: &Patterns, modes: Modes, logged: bool) -> Vec<Option<SuiteKey>> {
    let none = || suites.iter().map(|_| None).collect();
    if !(modes.cache || modes.known_red || logged) {
        return none();
    }
    let walked = Closures::walk(root, patterns, suites).and_then(|c| Ok((c, KeyContext::new(root)?)));
    let (closures, context) = match walked {
        Ok(found) => found,
        Err(error) => {
            warn(&format!("every suite runs uncached: {error}"));
            return none();
        }
    };
    suites
        .iter()
        .map(|suite| {
            let closure = closures.get(suite)?;
            let keyed = match context.key(suite, closure) {
                Ok(keyed) => keyed,
                Err(error) => Keyed::Uncacheable(error.to_string()),
            };
            let mut files: BTreeSet<String> = closure.files.clone();
            files.extend(FULL_SUITE_FILES.iter().map(|f| (*f).to_owned()));
            if closure.takes_kit {
                files.extend(KIT_FILES.iter().map(|f| (*f).to_owned()));
            }
            Some(SuiteKey { keyed, files })
        })
        .collect()
}

/// Each suite's last measured seconds (`None` when never measured, or when the times can't be read, with a warning).
pub fn measured<'a>(suites: impl IntoIterator<Item = &'a Suite>, times: Option<&Times>) -> Vec<Option<f64>> {
    suites
        .into_iter()
        .map(|suite| {
            times.and_then(|t| match t.get(suite) {
                Ok(found) => found,
                Err(error) => {
                    warn(&format!("the time of {} wasn't read: {error}", suite.name));
                    None
                }
            })
        })
        .collect()
}

/// The work items: light suites batched on one slot by their last measured seconds (`measured`, one per suite) and the
/// pool's free slots now ([`crate::batch`]).
pub fn items(suites: &[Suite], measured: &[Option<f64>], patterns: &Patterns, pool: &Pool) -> Vec<Vec<usize>> {
    let weights: Vec<_> = suites
        .iter()
        .zip(measured)
        .map(|(suite, measured)| weight(*measured, patterns.which.plain_luau.is_match(&suite.cmd)))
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
