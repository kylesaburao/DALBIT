//! The FAIL store ([`Fails`], `cache/run_suites_fails/`): every FAIL run_suites stores with a commit is also kept here,
//! one item per suite and key (the suite's item, [`ITEM_JOIN`], the key's short hex) at the key's full fingerprint, so a
//! run of the suite at another key (a branch's) never evicts it, as it evicts the suite's one result. `--known-red`
//! reads the exact key here ([`crate::hooks`]); the dashboard reads each suite's newest FAIL at a commit on main
//! (tools/dash/knownred.py). The payload is a [`Record`].
//!
//! - A FAIL with no commit (its key files not as a commit has them) can never be a known red, so it isn't stored here;
//!   a PASS is never stored here.
//! - A FAIL at a commit on main is never replaced by one at a commit off main at the same key: the key's inputs are the
//!   same, and only main's commit makes it a known red.
//! - **The bound**, applied to the suite's entries on each write ([`Fails::prune`]): FAILs at a commit off main older
//!   than [`OFF_MAIN_MAX_AGE`] are deleted, and of the FAILs at a commit on main only the newest [`ON_MAIN_KEEP`] stay,
//!   so off-main FAILs never push a main FAIL out. An entry that isn't a FAIL record is deleted. An entry is aged by its
//!   file's write time; one whose time can't be read is kept by the age and counted last by the newest.
//!
//! Deleting the folder costs only the known reds it held, which the next main run stores again.

use std::cmp::Reverse;
use std::path::Path;
use std::time::{Duration, SystemTime};

use cache::{Cache, Fingerprint, Listed};

use super::{ITEM_JOIN, Record, item, read};
use crate::error::Error;
use crate::outcome::Outcome;
use crate::select::Suite;

/// The FAIL store's tool folder under `cache/`.
pub const FAILS_TOOL: &str = "run_suites_fails";
/// FAILs at a commit on main kept per suite, newest first.
pub const ON_MAIN_KEEP: usize = 8;
/// Days a FAIL at a commit off main is kept (its branch may still land and put its commit on main).
const OFF_MAIN_MAX_DAYS: u64 = 14;
/// Seconds in a day.
const DAY_SECONDS: u64 = 24 * 60 * 60;
/// How long a FAIL at a commit off main is kept.
pub const OFF_MAIN_MAX_AGE: Duration = Duration::from_secs(OFF_MAIN_MAX_DAYS * DAY_SECONDS);

/// What [`Fails::put`] did.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Put {
    /// The FAIL was written and the suite's entries bounded.
    Stored,
    /// Not a FAIL: nothing written.
    NotAFail,
    /// A FAIL with no commit: nothing written.
    NoSha,
    /// The key holds a FAIL at a commit on main and this one's commit is off main: the main one stays.
    MainKept,
}

/// Whether `record` is a FAIL at a commit `on_main` accepts.
pub fn is_main_fail(record: &Record, on_main: &dyn Fn(&str) -> bool) -> bool {
    record.outcome == Outcome::Fail && record.sha.as_deref().is_some_and(on_main)
}

/// The stored FAILs.
#[derive(Debug)]
pub struct Fails {
    cache: Cache,
}

impl Fails {
    /// The FAILs under the shared root `root`.
    ///
    /// # Errors
    /// Never for this tool name.
    pub fn open(root: &Path) -> Result<Self, Error> {
        Ok(Self {
            cache: Cache::open(root, FAILS_TOOL)?,
        })
    }

    /// The prefix every item of `suite` starts with.
    fn prefix(suite: &Suite) -> String {
        format!("{}{ITEM_JOIN}", item(suite))
    }

    /// The item of `suite` at `key`.
    pub fn item(suite: &Suite, key: &Fingerprint) -> String {
        format!("{}{}", Self::prefix(suite), key.short())
    }

    fn read(&self, item: &str, key: &Fingerprint) -> Result<Option<Record>, Error> {
        Ok(read(&self.cache, item, key)?.and_then(|bytes| Record::decode(&bytes)))
    }

    /// The FAIL stored for the suite at exactly `key`.
    ///
    /// # Errors
    /// When the entry can't be read.
    pub fn get(&self, suite: &Suite, key: &Fingerprint) -> Result<Option<Record>, Error> {
        self.read(&Self::item(suite, key), key)
    }

    /// Stores `record` for the suite at `key` when it is a FAIL with a commit, unless the key holds a FAIL at a commit
    /// on main and this one's isn't; then bounds the suite's entries at `now`.
    ///
    /// # Errors
    /// When an entry can't be read, written or deleted.
    pub fn put(
        &self,
        suite: &Suite,
        key: &Fingerprint,
        record: &Record,
        on_main: &dyn Fn(&str) -> bool,
        now: SystemTime,
    ) -> Result<Put, Error> {
        if record.outcome != Outcome::Fail {
            return Ok(Put::NotAFail);
        }
        let Some(sha) = record.sha.as_deref() else {
            return Ok(Put::NoSha);
        };
        if !on_main(sha) && self.get(suite, key)?.is_some_and(|held| is_main_fail(&held, on_main)) {
            return Ok(Put::MainKept);
        }
        self.cache.put(&Self::item(suite, key), key, &record.encode())?;
        self.prune(suite, on_main, now)?;
        Ok(Put::Stored)
    }

    /// Applies the bound to the suite's entries at `now`: off-main FAILs older than [`OFF_MAIN_MAX_AGE`] and entries
    /// that aren't FAILs go, and on-main FAILs past the newest [`ON_MAIN_KEEP`].
    ///
    /// # Errors
    /// When an entry can't be listed, read or deleted.
    pub fn prune(&self, suite: &Suite, on_main: &dyn Fn(&str) -> bool, now: SystemTime) -> Result<(), Error> {
        let prefix = Self::prefix(suite);
        let mut main = Vec::new();
        for listed in self.cache.list(&prefix)? {
            // Another suite's item can extend this one's prefix only past another ITEM_JOIN.
            if listed
                .item
                .strip_prefix(&prefix)
                .is_none_or(|rest| rest.contains(ITEM_JOIN))
            {
                continue;
            }
            match self.read(&listed.item, &listed.fingerprint)? {
                Some(record) if is_main_fail(&record, on_main) => main.push(listed),
                Some(record) if record.outcome == Outcome::Fail && !older(&listed, now) => {}
                _ => self.cache.remove(&listed.item, &listed.fingerprint)?,
            }
        }
        main.sort_by_key(|listed| Reverse(listed.modified));
        for listed in main.iter().skip(ON_MAIN_KEEP) {
            self.cache.remove(&listed.item, &listed.fingerprint)?;
        }
        Ok(())
    }
}

/// Whether the entry was written more than [`OFF_MAIN_MAX_AGE`] before `now` (unknown times are not).
fn older(listed: &Listed, now: SystemTime) -> bool {
    listed
        .modified
        .and_then(|written| now.duration_since(written).ok())
        .is_some_and(|age| age > OFF_MAIN_MAX_AGE)
}

#[cfg(test)]
mod tests {
    //! Each test names the failure it catches.
    #![allow(clippy::unwrap_used)]

    use std::fs::File;

    use super::*;

    const MAIN: &str = "m";
    const BRANCH: &str = "b";

    fn on_main(sha: &str) -> bool {
        sha.starts_with(MAIN)
    }

    fn root(name: &str) -> std::path::PathBuf {
        let dir = std::env::temp_dir().join(format!("suites-fails-{name}-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&dir);
        dir
    }

    fn suite(name: &str) -> Suite {
        Suite {
            name: name.into(),
            cmd: format!("luau studio/{name}"),
        }
    }

    fn record(outcome: Outcome, sha: Option<&str>) -> Record {
        Record {
            outcome,
            sha: sha.map(str::to_owned),
            seconds: 0.5,
            lines: vec!["FAIL x (exit 1)".into()],
        }
    }

    fn key(n: usize) -> Fingerprint {
        Fingerprint::of_bytes(n.to_string().as_bytes())
    }

    /// Sets the entry's write time to `age` before `now`.
    fn age(fails: &Fails, suite: &Suite, key: &Fingerprint, now: SystemTime, age: Duration) {
        let path = fails.cache.entry_path(&Fails::item(suite, key), key).unwrap();
        File::options()
            .write(true)
            .open(path)
            .unwrap()
            .set_modified(now - age)
            .unwrap();
    }

    /// Catches: a PASS or a commitless FAIL written to the FAIL store (a PASS at main's key making an entry).
    #[test]
    fn only_fails_with_a_commit_are_stored() {
        let dir = root("only");
        let fails = Fails::open(&dir).unwrap();
        let s = suite("x/tests/a.luau");
        let now = SystemTime::now();
        assert_eq!(
            fails
                .put(&s, &key(1), &record(Outcome::Pass, Some(MAIN)), &on_main, now)
                .unwrap(),
            Put::NotAFail
        );
        assert_eq!(
            fails
                .put(&s, &key(1), &record(Outcome::Fail, None), &on_main, now)
                .unwrap(),
            Put::NoSha
        );
        assert!(!fails.cache.dir().exists());
        let _ = std::fs::remove_dir_all(&dir);
    }

    /// Catches: a FAIL at another key evicting main's (one entry per suite), and a branch FAIL at main's key replacing
    /// main's commit, so the known red is lost.
    #[test]
    fn main_fails_survive_other_keys_and_branch_fails() {
        let dir = root("survive");
        let fails = Fails::open(&dir).unwrap();
        let s = suite("x/tests/a.luau");
        let now = SystemTime::now();
        let main = record(Outcome::Fail, Some(MAIN));
        assert_eq!(fails.put(&s, &key(1), &main, &on_main, now).unwrap(), Put::Stored);
        let branch = record(Outcome::Fail, Some(BRANCH));
        assert_eq!(fails.put(&s, &key(2), &branch, &on_main, now).unwrap(), Put::Stored);
        assert_eq!(fails.put(&s, &key(1), &branch, &on_main, now).unwrap(), Put::MainKept);
        assert_eq!(fails.get(&s, &key(1)).unwrap(), Some(main));
        assert_eq!(fails.get(&s, &key(2)).unwrap(), Some(branch));
        let _ = std::fs::remove_dir_all(&dir);
    }

    /// Catches: unbounded growth, an off-main FAIL kept past its age or dropped inside it, an on-main FAIL past the
    /// newest ON_MAIN_KEEP kept, many off-main FAILs pushing main's newest out, and a bound that reaches another
    /// suite's entries (one whose item extends this suite's prefix included).
    #[test]
    fn the_bound() {
        let dir = root("bound");
        let fails = Fails::open(&dir).unwrap();
        let s = suite("x/tests/a.luau");
        let other = suite(&format!("{}{ITEM_JOIN}x", item(&s)));
        let now = SystemTime::now();
        let hour = Duration::from_secs(DAY_SECONDS / 24);
        let main_keys = ON_MAIN_KEEP + 3;
        // Oldest first, so each put's own bound drops the oldest, as the last one does.
        for n in (0..main_keys).rev() {
            fails
                .put(&s, &key(n), &record(Outcome::Fail, Some(MAIN)), &on_main, now)
                .unwrap();
            age(&fails, &s, &key(n), now, hour * u32::try_from(n + 1).unwrap());
        }
        let off = 100;
        for n in off..off + 2 * ON_MAIN_KEEP {
            fails
                .put(&s, &key(n), &record(Outcome::Fail, Some(BRANCH)), &on_main, now)
                .unwrap();
        }
        let stale = off + 2 * ON_MAIN_KEEP;
        fails
            .put(&s, &key(stale), &record(Outcome::Fail, Some(BRANCH)), &on_main, now)
            .unwrap();
        age(&fails, &s, &key(stale), now, OFF_MAIN_MAX_AGE + hour);
        let edge = stale + 1;
        fails
            .put(&s, &key(edge), &record(Outcome::Fail, Some(BRANCH)), &on_main, now)
            .unwrap();
        age(&fails, &s, &key(edge), now, OFF_MAIN_MAX_AGE - hour);
        fails
            .put(&other, &key(0), &record(Outcome::Fail, Some(BRANCH)), &on_main, now)
            .unwrap();
        age(&fails, &other, &key(0), now, OFF_MAIN_MAX_AGE + hour);
        fails.prune(&s, &on_main, now).unwrap();
        let held = |n: usize| fails.get(&s, &key(n)).unwrap().is_some();
        assert!((0..ON_MAIN_KEEP).all(held), "the newest on-main FAILs stay");
        assert!(!(ON_MAIN_KEEP..main_keys).any(held), "older on-main FAILs go");
        assert!(
            (off..stale).all(held) && held(edge),
            "off-main FAILs inside the age stay"
        );
        assert!(!held(stale), "an off-main FAIL past the age goes");
        assert!(
            fails.get(&other, &key(0)).unwrap().is_some(),
            "another suite's entries are untouched"
        );
        let _ = std::fs::remove_dir_all(&dir);
    }
}
