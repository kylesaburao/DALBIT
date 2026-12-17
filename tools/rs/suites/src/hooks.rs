//! The result cache and the times around each suite ([`crate::runner::Hooks`]):
//!
//! - unless `--no-cache`, a suite whose key has a stored result prints that result's lines without running (a hit); a
//!   miss runs and, once it ran to an exit of its own, stores its verdict and lines (PASS and FAIL alike);
//! - with `--known-red`, a FAIL whose key has a FAIL stored at a commit on main ([`MAIN_REF`]) prints
//!   `KNOWN RED on main <sha>: <name>` in place of its FAIL line and counts apart in the DONE line; it doesn't fail
//!   the run (the caller decides what it means);
//! - every suite that ran records its seconds ([`Times`]) for the batching, and its line in the times file;
//! - unless `--no-cache`, the DONE line ends on the hits and the suites that ran ([`DONE_CACHE`]), so a caller that
//!   keeps only that line (`tools/land.sh`) can read how well the cache did.

use std::collections::{BTreeMap, BTreeSet};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::{Mutex, PoisonError};

use cache::Fingerprint;

use crate::key::Keyed;
use crate::outcome::{Outcome, Verdict};
use crate::record::{Record, Results, Times};
use crate::repo;
use crate::runner::{Hooks, Ran};
use crate::select::Suite;
use crate::template::fill;
use crate::timing::{SOURCE_HIT, SOURCE_RUN, SuiteTime, Timing};

/// The branch whose commits a known red is judged against.
pub const MAIN_REF: &str = "main";
/// A known red's line, in place of its FAIL line.
pub const KNOWN_RED_LINE: &str = "KNOWN RED on main {sha}: {name}";
/// The DONE line's addition when known reds were found.
pub const DONE_KNOWN_RED: &str = ", {count} known red on main";
/// The DONE line's last addition with the cache on: the suites whose stored result was reused, and the suites that ran.
pub const DONE_CACHE: &str = ", {hits} cached, {ran} run";
/// The hex digits of a sha shown in a known red's line.
const SHORT_SHA_LEN: usize = 9;
/// Starts this tool's warnings on stderr.
const WARN_PREFIX: &str = "run_suites: ";

/// What the hooks do.
#[derive(Debug, Clone, Copy, Default)]
pub struct Modes {
    /// Reuse and store results.
    pub cache: bool,
    /// Judge FAILs against main's stored FAILs.
    pub known_red: bool,
}

/// One suite's key and the files whose change since the commit voids the commit's name on its stored result.
#[derive(Debug, Clone)]
pub struct SuiteKey {
    /// The key, or why it has none.
    pub keyed: Keyed,
    /// Every file the key covers.
    pub files: BTreeSet<String>,
    pub(crate) snapshot: std::sync::Arc<crate::snapshot::Snapshot>,
}

/// The hooks of one run.
pub struct CacheHooks<'a> {
    /// The run's suites.
    pub suites: &'a [Suite],
    /// Each suite's key, `None` when it has no closure.
    pub keys: Vec<Option<SuiteKey>>,
    /// The stored results.
    pub results: Option<Results>,
    /// The stored times.
    pub times: Option<Times>,
    /// The status and times files.
    pub timing: &'a Timing,
    /// What to do.
    pub modes: Modes,
    /// The repo's root.
    pub root: PathBuf,
    /// The commit checked out, and the paths that differ from it.
    pub head: Option<(String, BTreeSet<String>)>,
    looked_up: Mutex<BTreeMap<usize, Record>>,
    on_main: Mutex<BTreeMap<String, bool>>,
    /// The suites whose stored result was reused.
    hits: AtomicUsize,
}

fn warn(what: &str) {
    let _ = writeln!(io::stderr(), "{WARN_PREFIX}{what}");
}

impl<'a> CacheHooks<'a> {
    /// Hooks over `suites` with their keys.
    #[allow(clippy::too_many_arguments)]
    pub fn new(
        suites: &'a [Suite],
        keys: Vec<Option<SuiteKey>>,
        results: Option<Results>,
        times: Option<Times>,
        timing: &'a Timing,
        modes: Modes,
        root: &Path,
        head: Option<(String, BTreeSet<String>)>,
    ) -> Self {
        Self {
            suites,
            keys,
            results,
            times,
            timing,
            modes,
            root: root.to_path_buf(),
            head,
            looked_up: Mutex::new(BTreeMap::new()),
            on_main: Mutex::new(BTreeMap::new()),
            hits: AtomicUsize::new(0),
        }
    }

    /// With the cache on, the hits so far and the rest of `finished` suites (the ones that ran); `None` with
    /// `--no-cache`.
    pub fn cache_counts(&self, finished: usize) -> Option<(usize, usize)> {
        let hits = self.hits.load(Ordering::Relaxed);
        self.modes.cache.then(|| (hits, finished.saturating_sub(hits)))
    }

    fn key(&self, index: usize) -> Option<Fingerprint> {
        match self.keys.get(index)?.as_ref()?.keyed {
            Keyed::Key(key) => Some(key),
            Keyed::Uncacheable(_) => None,
        }
    }

    fn lookup(&self, index: usize, key: &Fingerprint) -> Option<Record> {
        let results = self.results.as_ref()?;
        match results.get(&self.suites[index], key) {
            Ok(found) => found,
            Err(error) => {
                warn(&format!(
                    "the result cache wasn't read for {}: {error}",
                    self.suites[index].name
                ));
                None
            }
        }
    }

    /// Whether `sha` is a commit on [`MAIN_REF`].
    fn is_on_main(&self, sha: &str) -> bool {
        if let Some(found) = self.on_main.lock().unwrap_or_else(PoisonError::into_inner).get(sha) {
            return *found;
        }
        let on = repo::git(&self.root, &["merge-base", "--is-ancestor", sha, MAIN_REF]).is_ok();
        self.on_main
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .insert(sha.to_owned(), on);
        on
    }

    /// The known red verdict for suite `index`'s FAIL `verdict` when `stored` is a FAIL at a commit on main.
    fn known_red(&self, index: usize, verdict: &Verdict, stored: Option<&Record>) -> Option<Verdict> {
        let stored = stored?;
        let sha = stored.sha.as_deref()?;
        if !self.modes.known_red || verdict.outcome != Outcome::Fail || stored.outcome != Outcome::Fail {
            return None;
        }
        if !self.is_on_main(sha) {
            return None;
        }
        let short = sha.get(..SHORT_SHA_LEN).unwrap_or(sha);
        let mut lines = vec![fill(
            KNOWN_RED_LINE,
            &[("sha", short), ("name", &self.suites[index].name)],
        )];
        lines.extend(verdict.lines.iter().skip(1).cloned());
        Some(Verdict {
            outcome: Outcome::KnownRed,
            lines,
        })
    }

    /// The commit a stored result names: the one checked out, when none of the suite's key files differ from it.
    fn sha_for(&self, index: usize) -> Option<String> {
        let (head, dirty) = self.head.as_ref()?;
        let files = &self.keys.get(index)?.as_ref()?.files;
        files.is_disjoint(dirty).then(|| head.clone())
    }

    fn time(&self, index: usize, source: &str, ran: Option<&Ran<'_>>, verdict: &Verdict) {
        self.timing.suite(&SuiteTime {
            name: &self.suites[index].name,
            source,
            seconds: ran.map_or(0.0, |r| r.seconds),
            slot_wait: ran.map_or(0.0, |r| r.slot_wait),
            outcome: verdict.outcome,
            key: self.key(index),
            lines: &verdict.lines,
        });
    }
}

impl Hooks for CacheHooks<'_> {
    fn directory(&self, index: usize) -> Option<&Path> {
        self.key(index)?;
        Some(&self.keys.get(index)?.as_ref()?.snapshot.0)
    }

    fn before(&self, index: usize) -> Option<Verdict> {
        if !self.modes.cache && !self.modes.known_red {
            return None;
        }
        let key = self.key(index)?;
        let stored = self.lookup(index, &key)?;
        if !self.modes.cache {
            self.looked_up
                .lock()
                .unwrap_or_else(PoisonError::into_inner)
                .insert(index, stored);
            return None;
        }
        let verdict = Verdict {
            outcome: stored.outcome,
            lines: stored.lines.clone(),
        };
        let verdict = self.known_red(index, &verdict, Some(&stored)).unwrap_or(verdict);
        self.time(index, SOURCE_HIT, None, &verdict);
        self.hits.fetch_add(1, Ordering::Relaxed);
        Some(verdict)
    }

    fn after(&self, ran: &Ran<'_>, verdict: Verdict) -> Verdict {
        let index = ran.index;
        let suite = &self.suites[index];
        if ran.run.finished
            && let Some(times) = &self.times
            && let Err(error) = times.put(suite, ran.seconds)
        {
            warn(&format!("the time of {} wasn't stored: {error}", suite.name));
        }
        if self.modes.cache
            && ran.run.finished
            && let (Some(key), Some(results)) = (self.key(index), &self.results)
        {
            let record = Record {
                outcome: verdict.outcome,
                sha: self.sha_for(index),
                seconds: ran.seconds,
                lines: verdict.lines.clone(),
            };
            if let Err(error) = results.put(suite, &key, &record) {
                warn(&format!("the result of {} wasn't stored: {error}", suite.name));
            }
        }
        let stored = self
            .looked_up
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .remove(&index);
        let verdict = self.known_red(index, &verdict, stored.as_ref()).unwrap_or(verdict);
        self.time(index, SOURCE_RUN, Some(ran), &verdict);
        verdict
    }
}

/// The DONE line's additions: the known reds among `outcomes` ([`DONE_KNOWN_RED`], none when there are none), then the
/// cache's hits and runs when `cache` holds them ([`CacheHooks::cache_counts`], [`DONE_CACHE`]).
pub fn done_extra(outcomes: &[Outcome], cache: Option<(usize, usize)>) -> String {
    let mut extra = String::new();
    let count = outcomes.iter().filter(|o| **o == Outcome::KnownRed).count();
    if count > 0 {
        extra.push_str(&fill(DONE_KNOWN_RED, &[("count", &count.to_string())]));
    }
    if let Some((hits, ran)) = cache {
        extra.push_str(&fill(
            DONE_CACHE,
            &[("hits", &hits.to_string()), ("ran", &ran.to_string())],
        ));
    }
    extra
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn done_extra_puts_known_reds_before_the_cache() {
        let outcomes = [Outcome::Pass, Outcome::KnownRed];
        assert_eq!(done_extra(&outcomes, None), ", 1 known red on main");
        assert_eq!(done_extra(&[Outcome::Pass], Some((12, 8))), ", 12 cached, 8 run");
        assert_eq!(
            done_extra(&outcomes, Some((1, 1))),
            ", 1 known red on main, 1 cached, 1 run"
        );
        assert_eq!(done_extra(&[Outcome::Pass], None), "");
    }
}
