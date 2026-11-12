//! The result cache and the times around each suite ([`crate::runner::Hooks`]):
//!
//! - with `--cache`, a suite whose key has a stored result prints that result's lines without running (a hit); a miss
//!   runs and, once it ran to an exit of its own, stores its verdict and lines (PASS and FAIL alike), and a FAIL with
//!   a commit in the FAIL store too ([`crate::record::fails`]);
//! - with `--known-red`, a FAIL whose key has a FAIL stored at a commit on main ([`MAIN_REF`]), in the FAIL store or
//!   as the suite's result, prints `KNOWN RED on main <sha>: <name>` in place of its FAIL line and counts apart in the
//!   DONE line; it doesn't fail the run (the caller decides what it means). The stored FAIL is the one found before
//!   the suite runs, so a run's own FAIL never makes itself a known red;
//! - every suite that ran records its seconds ([`Times`]) for the batching, and its line in the times file.

use std::collections::{BTreeMap, BTreeSet};
use std::io::{self, Write};
use std::path::{Path, PathBuf};
use std::sync::{Mutex, PoisonError};
use std::time::SystemTime;

use cache::Fingerprint;

use crate::key::Keyed;
use crate::outcome::{Outcome, Verdict};
use crate::record::fails::is_main_fail;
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
    /// Each suite's FAIL on main found before it ran.
    main_fails: Mutex<BTreeMap<usize, Record>>,
    on_main: Mutex<BTreeMap<String, bool>>,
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
            main_fails: Mutex::new(BTreeMap::new()),
            on_main: Mutex::new(BTreeMap::new()),
        }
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

    /// With `--known-red`, the FAIL at a commit on main stored for suite `index` at `key`: the FAIL store's, else
    /// `result` (the suite's stored result) when it is one.
    fn main_fail(&self, index: usize, key: &Fingerprint, result: Option<&Record>) -> Option<Record> {
        if !self.modes.known_red {
            return None;
        }
        let held = self.results.as_ref().and_then(|results| {
            results.fails().get(&self.suites[index], key).unwrap_or_else(|error| {
                warn(&format!(
                    "the FAIL store wasn't read for {}: {error}",
                    self.suites[index].name
                ));
                None
            })
        });
        let on_main = |sha: &str| self.is_on_main(sha);
        [held.as_ref(), result]
            .into_iter()
            .flatten()
            .find(|record| is_main_fail(record, &on_main))
            .cloned()
    }

    /// The known red verdict for suite `index`'s FAIL `verdict` against `main_fail`, a FAIL at a commit on main.
    fn known_red(&self, index: usize, verdict: &Verdict, main_fail: Option<&Record>) -> Option<Verdict> {
        let sha = main_fail?.sha.as_deref()?;
        if !self.modes.known_red || verdict.outcome != Outcome::Fail {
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
    fn before(&self, index: usize) -> Option<Verdict> {
        if !self.modes.cache && !self.modes.known_red {
            return None;
        }
        let key = self.key(index)?;
        let stored = self.lookup(index, &key);
        let main_fail = self.main_fail(index, &key, stored.as_ref());
        let Some(stored) = stored.filter(|_| self.modes.cache) else {
            if let Some(found) = main_fail {
                self.main_fails
                    .lock()
                    .unwrap_or_else(PoisonError::into_inner)
                    .insert(index, found);
            }
            return None;
        };
        let verdict = Verdict {
            outcome: stored.outcome,
            lines: stored.lines.clone(),
        };
        let verdict = self.known_red(index, &verdict, main_fail.as_ref()).unwrap_or(verdict);
        self.time(index, SOURCE_HIT, None, &verdict);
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
            let on_main = |sha: &str| self.is_on_main(sha);
            if let Err(error) = results.fails().put(suite, &key, &record, &on_main, SystemTime::now()) {
                warn(&format!("the FAIL of {} wasn't stored: {error}", suite.name));
            }
        }
        let main_fail = self
            .main_fails
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .remove(&index);
        let verdict = self.known_red(index, &verdict, main_fail.as_ref()).unwrap_or(verdict);
        self.time(index, SOURCE_RUN, Some(ran), &verdict);
        verdict
    }
}

/// The DONE line's addition for the known reds among `outcomes`, empty when there are none.
pub fn done_extra(outcomes: &[Outcome]) -> String {
    let count = outcomes.iter().filter(|o| **o == Outcome::KnownRed).count();
    if count == 0 {
        return String::new();
    }
    fill(DONE_KNOWN_RED, &[("count", &count.to_string())])
}
