//! What the shared cache holds for suites (docs/ops/rules.md "Computed-result cache", the main checkout's `cache/`):
//!
//! - [`Results`] (`cache/run_suites/`): one entry per suite (its name and command), keyed by its result key
//!   ([`crate::key`]): the verdict, the lines it printed, its seconds, and the commit it ran at when every file of its
//!   key was as that commit has it (else none). A FAIL is stored as a PASS is, so a red suite costs seconds.
//! - [`Fails`] (`cache/run_suites_fails/`, [`fails`]): every FAIL stored with a commit, one entry per suite and key,
//!   so a run at another key never evicts main's FAIL; [`Results::fails`] holds it, and its bound is in [`fails`].
//! - [`Times`] (`cache/run_suites_times/`): one entry per suite, keyed by its command alone: its last measured seconds,
//!   which decide whether it is light ([`crate::batch`]). Times are written by every run that has a cache root.

use std::fmt::Write as _;
use std::io::{self, Write};
use std::path::Path;

use cache::{Cache, Fingerprint, FingerprintBuilder, Lookup};

use crate::error::Error;
use crate::outcome::Outcome;
use crate::select::Suite;

pub mod fails;

pub use fails::Fails;

/// The results' tool folder under `cache/`.
pub const RESULTS_TOOL: &str = "run_suites";
/// The times' tool folder under `cache/`.
pub const TIMES_TOOL: &str = "run_suites_times";
/// A stored result's first line.
const RECORD_HEADER: &str = "run_suites result 1";
/// Field names of a stored result.
const FIELD_OUTCOME: &str = "outcome";
const FIELD_SHA: &str = "sha";
const FIELD_SECONDS: &str = "seconds";
const FIELD_LINES: &str = "lines";
/// A stored result's sha when the suite's files were not all as the commit has them.
const NO_SHA: &str = "-";
/// Separates a field's name from its value.
const FIELD_SEPARATOR: char = ' ';
/// Joins a suite's name and its command's short hash into a cache item, and that item and a key's short hex into a
/// FAIL store item.
const ITEM_JOIN: &str = "#";
/// Fingerprint domains.
const COMMAND_DOMAIN: &str = "suites.command";
/// Starts this tool's warnings on stderr.
const WARN_PREFIX: &str = "run_suites: ";

/// One stored result.
#[derive(Debug, Clone, PartialEq)]
pub struct Record {
    /// Its verdict.
    pub outcome: Outcome,
    /// The commit it ran at, when every file of its key was as that commit has it.
    pub sha: Option<String>,
    /// Its run's seconds.
    pub seconds: f64,
    /// The lines it printed.
    pub lines: Vec<String>,
}

impl Record {
    /// The record's bytes.
    pub fn encode(&self) -> Vec<u8> {
        let mut text = String::new();
        let sha = self.sha.as_deref().unwrap_or(NO_SHA);
        let _ = writeln!(text, "{RECORD_HEADER}");
        let _ = writeln!(text, "{FIELD_OUTCOME} {}", self.outcome.as_str());
        let _ = writeln!(text, "{FIELD_SHA} {sha}");
        let _ = writeln!(text, "{FIELD_SECONDS} {}", self.seconds);
        let _ = writeln!(text, "{FIELD_LINES} {}", self.lines.len());
        for line in &self.lines {
            let _ = writeln!(text, "{line}");
        }
        text.into_bytes()
    }

    /// A record from its bytes; `None` when they aren't one.
    pub fn decode(bytes: &[u8]) -> Option<Self> {
        let text = std::str::from_utf8(bytes).ok()?;
        let mut lines = text.split('\n');
        if lines.next()? != RECORD_HEADER {
            return None;
        }
        let mut field = |name: &str| {
            let line = lines.next()?;
            let (key, value) = line.split_once(FIELD_SEPARATOR)?;
            (key == name).then(|| value.to_owned())
        };
        let outcome = Outcome::parse(&field(FIELD_OUTCOME)?)?;
        let sha = field(FIELD_SHA).filter(|s| s != NO_SHA);
        let seconds = field(FIELD_SECONDS)?.parse().ok()?;
        let count: usize = field(FIELD_LINES)?.parse().ok()?;
        let body: Vec<String> = lines.take(count).map(str::to_owned).collect();
        (body.len() == count).then_some(Self {
            outcome,
            sha,
            seconds,
            lines: body,
        })
    }
}

/// A suite's cache item: its name and its command's short hash, so two suites of one name never share an entry.
pub fn item(suite: &Suite) -> String {
    let command = FingerprintBuilder::new(COMMAND_DOMAIN).str(&suite.cmd).finish();
    format!("{}{ITEM_JOIN}{}", suite.name, command.short())
}

fn warn(what: &str) {
    let _ = writeln!(io::stderr(), "{WARN_PREFIX}{what}");
}

/// Reads an entry: a hit's bytes, `None` for a miss; a corrupt entry is a miss with a warning.
fn read(cache: &Cache, item: &str, key: &Fingerprint) -> Result<Option<Vec<u8>>, Error> {
    match cache.get(item, key)? {
        Lookup::Hit { bytes, .. } => Ok(Some(bytes)),
        Lookup::Miss => Ok(None),
        Lookup::Corrupt(warning) => {
            warn(&format!("a corrupt cache entry is a miss: {warning}"));
            Ok(None)
        }
    }
}

/// The stored results, and the FAIL store beside them.
#[derive(Debug)]
pub struct Results {
    cache: Cache,
    fails: Fails,
}

impl Results {
    /// The results and the FAIL store under the shared root `root`.
    ///
    /// # Errors
    /// Never for these tool names.
    pub fn open(root: &Path) -> Result<Self, Error> {
        Ok(Self {
            cache: Cache::open(root, RESULTS_TOOL)?,
            fails: Fails::open(root)?,
        })
    }

    /// The FAIL store.
    pub fn fails(&self) -> &Fails {
        &self.fails
    }

    /// The result stored for the suite at exactly `key`.
    ///
    /// # Errors
    /// When the entry can't be read.
    pub fn get(&self, suite: &Suite, key: &Fingerprint) -> Result<Option<Record>, Error> {
        let Some(bytes) = read(&self.cache, &item(suite), key)? else {
            return Ok(None);
        };
        let record = Record::decode(&bytes);
        if record.is_none() {
            warn(&format!(
                "a cache entry for {} isn't a result; it is a miss",
                suite.name
            ));
        }
        Ok(record)
    }

    /// Stores the suite's result at `key`, replacing its other entries.
    ///
    /// # Errors
    /// When the entry can't be written.
    pub fn put(&self, suite: &Suite, key: &Fingerprint, record: &Record) -> Result<(), Error> {
        self.cache.put(&item(suite), key, &record.encode())?;
        Ok(())
    }
}

/// The last measured seconds of each suite.
#[derive(Debug)]
pub struct Times {
    cache: Cache,
}

impl Times {
    /// The times under the shared root `root`.
    ///
    /// # Errors
    /// Never for this tool name.
    pub fn open(root: &Path) -> Result<Self, Error> {
        Ok(Self {
            cache: Cache::open(root, TIMES_TOOL)?,
        })
    }

    fn key(suite: &Suite) -> Fingerprint {
        FingerprintBuilder::new(COMMAND_DOMAIN).str(&suite.cmd).finish()
    }

    /// The suite's last measured seconds, if any.
    ///
    /// # Errors
    /// When the entry can't be read.
    pub fn get(&self, suite: &Suite) -> Result<Option<f64>, Error> {
        let bytes = read(&self.cache, &item(suite), &Self::key(suite))?;
        Ok(bytes
            .and_then(|b| String::from_utf8(b).ok())
            .and_then(|t| t.trim().parse().ok()))
    }

    /// Stores the suite's measured seconds.
    ///
    /// # Errors
    /// When the entry can't be written.
    pub fn put(&self, suite: &Suite, seconds: f64) -> Result<(), Error> {
        self.cache
            .put(&item(suite), &Self::key(suite), seconds.to_string().as_bytes())?;
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn records_round_trip() {
        let r = Record {
            outcome: Outcome::Fail,
            sha: None,
            seconds: 1.25,
            lines: vec!["FAIL x (exit 1)".into(), "     a b".into(), String::new()],
        };
        assert_eq!(Record::decode(&r.encode()), Some(r.clone()));
        let with_sha = Record {
            sha: Some("abc".into()),
            ..r
        };
        assert_eq!(Record::decode(&with_sha.encode()), Some(with_sha));
        assert_eq!(Record::decode(b"nope"), None);
    }

    #[test]
    fn results_and_times_round_trip_under_a_root() {
        let dir = std::env::temp_dir().join(format!("suites-record-{}", std::process::id()));
        let suite = Suite {
            name: "a/tests/x.luau".into(),
            cmd: "luau studio/a/tests/x.luau".into(),
        };
        let results = Results::open(&dir).unwrap();
        let key = Fingerprint::of_bytes(b"k");
        assert_eq!(results.get(&suite, &key).unwrap(), None);
        let r = Record {
            outcome: Outcome::Pass,
            sha: Some("s".into()),
            seconds: 0.5,
            lines: vec!["PASS a/tests/x.luau (ok)".into()],
        };
        results.put(&suite, &key, &r).unwrap();
        assert_eq!(results.get(&suite, &key).unwrap(), Some(r));
        assert_eq!(results.get(&suite, &Fingerprint::of_bytes(b"other")).unwrap(), None);
        let times = Times::open(&dir).unwrap();
        times.put(&suite, 0.25).unwrap();
        assert_eq!(times.get(&suite).unwrap(), Some(0.25));
        std::fs::remove_dir_all(&dir).unwrap();
    }
}
