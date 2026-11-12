//! The per-pair result cache (`docs/ops/rules.md` "Computed-result cache"): a candidate element pair's findings
//! ([`crate::PairFinding`]s, the narrow phase's raw answers) are kept under one item per pair, keyed by both
//! elements' fingerprints, the check and its tolerances, and [`CODE_HASH`]; a run re-tests only the pairs whose key
//! changed. A pair with no findings is cached too, so a clean pair isn't re-tested.
//!
//! Only the raw findings are cached. Contacts and the visibility classifier are applied after every read, on every
//! run: declarations, the finish predicates, the textured switch and a third element's covering part change the
//! verdict without changing a pair's two fingerprints.
//!
//! [`PairStore`] is where entries live: the `cache` crate's [`Cache`] (one entry per item, a write replacing the old
//! one atomically, a missing or corrupt entry a miss, deleting `cache/` always safe), or [`MemoryStore`] for a run
//! that keeps nothing. The caller opens the cache (`Cache::open_shared(<repo folder>, <tool>)`); this crate never
//! does. Not graph nodes: a pair exists only once the broad phase has found it, after the elements are built, while a
//! graph's nodes are declared before it runs, and its executor takes a slot on the machine pool that a check inside a
//! generator's own run (the facades run off the graph) doesn't need. A generator on the graph can still wrap
//! [`crate::pair_findings`] in a node of its own.

use std::cell::RefCell;
use std::collections::BTreeMap;

use cache::{Cache, Fingerprint, FingerprintBuilder, Lookup};

use crate::broad::PairFinding;
use crate::check::Check;
use crate::error::{ClashError, Result};

/// The hash of this crate's sources and its dependencies' (`build.rs`), in every pair's key.
pub const CODE_HASH: &str = env!("CODE_HASH");
/// The domain of a pair's key.
pub const KEY_DOMAIN: &str = "clash.pair-key";
/// The domain of the hash naming a pair's item.
pub const ITEM_DOMAIN: &str = "clash.pair-item";
/// Separates an item's check name from its pair hash.
const ITEM_SEPARATOR: char = '.';
/// A key's tag for an element paired with itself, and for two elements.
const WITHIN_TAG: u64 = 1;
const BETWEEN_TAG: u64 = 0;

/// [`CODE_HASH`] as a fingerprint.
pub fn code_hash() -> Result<Fingerprint> {
    Ok(Fingerprint::from_hex(CODE_HASH)?)
}

/// Where pair results are kept between runs (module doc).
pub trait PairStore {
    /// The payload of `item` at exactly `key`, or `None` (a miss: no entry, another key, or a corrupt entry).
    fn load(&self, item: &str, key: &Fingerprint) -> Result<Option<Vec<u8>>>;
    /// Keeps `bytes` as `item`'s one entry at `key`, replacing any other.
    fn save(&self, item: &str, key: &Fingerprint, bytes: &[u8]) -> Result<()>;
}

impl PairStore for Cache {
    fn load(&self, item: &str, key: &Fingerprint) -> Result<Option<Vec<u8>>> {
        Ok(match self.get(item, key)? {
            Lookup::Hit { bytes, .. } => Some(bytes),
            Lookup::Miss | Lookup::Corrupt(_) => None,
        })
    }

    fn save(&self, item: &str, key: &Fingerprint, bytes: &[u8]) -> Result<()> {
        self.put(item, key, bytes)?;
        Ok(())
    }
}

/// Entries in memory, one per item, a save replacing the item's entry: for runs and tests that keep nothing on disk.
#[derive(Debug, Default)]
pub struct MemoryStore {
    entries: RefCell<BTreeMap<String, (Fingerprint, Vec<u8>)>>,
}

impl MemoryStore {
    /// No entries.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// How many items have an entry.
    #[must_use]
    pub fn len(&self) -> usize {
        self.entries.borrow().len()
    }

    /// Whether no item has an entry.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.entries.borrow().is_empty()
    }
}

impl PairStore for MemoryStore {
    fn load(&self, item: &str, key: &Fingerprint) -> Result<Option<Vec<u8>>> {
        Ok(self
            .entries
            .borrow()
            .get(item)
            .filter(|(k, _)| k == key)
            .map(|(_, bytes)| bytes.clone()))
    }

    fn save(&self, item: &str, key: &Fingerprint, bytes: &[u8]) -> Result<()> {
        self.entries
            .borrow_mut()
            .insert(item.to_owned(), (*key, bytes.to_vec()));
        Ok(())
    }
}

/// A pair's item: `<check name>.<hash of the two element ids>`, the same for the pair whatever its fingerprints, so
/// a new result replaces the old one.
#[must_use]
pub fn item_name(check: &Check, first: &str, second: &str) -> String {
    let pair = FingerprintBuilder::new(ITEM_DOMAIN).str(first).str(second).finish();
    format!("{}{ITEM_SEPARATOR}{}", check.name(), pair.to_hex())
}

/// A pair's key: the code hash, the check and its tolerances, and the two fingerprints (one, for an element paired
/// with itself).
#[must_use]
pub fn pair_key(code: &Fingerprint, check: &Check, first: &Fingerprint, second: Option<&Fingerprint>) -> Fingerprint {
    let key = check.add_to(FingerprintBuilder::new(KEY_DOMAIN).fingerprint(code));
    match second {
        Some(second) => key.u64(BETWEEN_TAG).fingerprint(first).fingerprint(second),
        None => key.u64(WITHIN_TAG).fingerprint(first),
    }
    .finish()
}

/// A pair's findings as an entry's payload.
pub fn encode(findings: &[PairFinding]) -> Result<Vec<u8>> {
    postcard::to_allocvec(findings).map_err(|e| ClashError::Encode(e.to_string()))
}

/// An entry's findings, or `None` when the payload doesn't decode (a miss, re-tested).
#[must_use]
pub fn decode(bytes: &[u8]) -> Option<Vec<PairFinding>> {
    postcard::from_bytes(bytes).ok()
}
