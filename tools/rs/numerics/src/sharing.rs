//! Offline sharing of identical scene records (sharing.py `ShowSharing.intern`, for the one kind the numerics package
//! shares, a track's `FamilyScene` scene): a record of at least [`MIN_SHARED_BYTES`] canonical bytes that two or more
//! scenes hold becomes a module of its own, named by its content, and each holder requires it; a smaller record, or one
//! only one scene holds, stays inline.
//!
//! The canonical text is `json.dumps(value, sort_keys=True, separators=(",", ":"))` ([`crate::pyjson::dumps_sorted`]);
//! its sha256 names the module `Shared<kind><first 16 hex digits>` and identifies the content.

use std::collections::BTreeMap;

use serde_json::Value;

use crate::deps::sha256_hex;
use crate::pyjson::dumps_sorted;

/// A record shorter than this many canonical bytes is never shared.
pub const MIN_SHARED_BYTES: usize = 1024;
/// The kind of the one record that is shared, in its module's name.
pub const KIND: &str = "FamilyScene";
/// The hex digits of the content digest in a module's name.
const NAME_DIGITS: usize = 16;
/// A module's name prefix.
const NAME_PREFIX: &str = "Shared";

/// A scene as a module holds it.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Held<'a> {
    /// The record itself, written inline.
    Inline(&'a Value),
    /// The shared record with this digest.
    Shared(String),
}

/// One shared record: its value and how many scenes hold it.
#[derive(Debug)]
pub struct Entry<'a> {
    pub name: String,
    pub value: &'a Value,
    pub uses: usize,
}

impl Entry<'_> {
    /// Whether it is a module of its own: two or more scenes hold it.
    #[must_use]
    pub fn emitted(&self) -> bool {
        self.uses > 1
    }
}

/// The interner: the shared records by digest.
#[derive(Debug, Default)]
pub struct ShowSharing<'a> {
    entries: BTreeMap<String, Entry<'a>>,
}

impl<'a> ShowSharing<'a> {
    /// A scene's holder: inline when small, else the record's digest (counted as one more use).
    pub fn intern(&mut self, value: &'a Value) -> Held<'a> {
        let encoded = dumps_sorted(value);
        if encoded.len() < MIN_SHARED_BYTES {
            return Held::Inline(value);
        }
        let digest = sha256_hex(encoded.as_bytes());
        let name = format!("{NAME_PREFIX}{KIND}{}", &digest[..NAME_DIGITS]);
        self.entries
            .entry(digest.clone())
            .and_modify(|entry| entry.uses += 1)
            .or_insert(Entry { name, value, uses: 1 });
        Held::Shared(digest)
    }

    /// The emitted entries, by name.
    #[must_use]
    pub fn shared_entries(&self) -> Vec<&Entry<'a>> {
        let mut emitted: Vec<&Entry<'a>> = self.entries.values().filter(|entry| entry.emitted()).collect();
        emitted.sort_by(|a, b| a.name.cmp(&b.name));
        emitted
    }

    /// The entry for a digest.
    #[must_use]
    pub fn entry(&self, digest: &str) -> Option<&Entry<'a>> {
        self.entries.get(digest)
    }
}
