//! The run's entries in the computed-result cache (`docs/ops/rules.md` "Computed-result cache"), under [`TOOL`]:
//!
//! - **one per element**, item its element id, its payload the element's written rows ([`CachedElement`], encoded as
//!   the graph encodes a node's output). Its fingerprint ([`element_fingerprint`]) is its tower's and its id and the
//!   Kit values its hooks write;
//! - **one per tower**, its index ([`TowerIndex`]): the tower's elements (each id with its hooks' kinds, which its key
//!   reads) and its show runs. Its fingerprint ([`tower_fingerprint`]) covers the crate's code hash (every crate it
//!   builds on, the data files cut from the study and `Cargo.lock`), the tower's placed form, its start seed and the
//!   Kit values that move pieces between elements (the show switches).
//!
//! A run reads a tower's index, then each element's entry; with every one there, the tower's stage 2 doesn't run. Any
//! miss runs it once for the whole tower ([`super::tower`]) and writes the index and every element again. A cold and a
//! warm run take one path from the encoded entries to the pages ([`super::run`] decodes what it encodes), so they
//! give the same bytes.

use crate::run::lifts::LiftFact;
use crate::run::openings::{DoorFact, HallFact, LobbyOpeningFact};
use cache::{Cache, Fingerprint, FingerprintBuilder, Lookup};
use seoul_core::ElementRows;
use serde::{Deserialize, Serialize};

use crate::names::ElementId;
use crate::page::hooks::HookKind;
use crate::run::error::Result;

/// The cache's tool folder, `cache/towers/`.
pub const TOOL: &str = "towers";
/// A tower index's item: its container's element id with this suffix.
pub const INDEX_SUFFIX: &str = ".index";
/// The fingerprint domain of a tower's entries.
const TOWER_DOMAIN: &str = "seoul-facades.run.tower";
/// The fingerprint domain of an element's entry.
const ELEMENT_DOMAIN: &str = "seoul-facades.run.element";

/// What a tower's fingerprint covers (module doc).
#[derive(Clone, Copy, Debug)]
pub struct TowerKeyParts<'a> {
    /// The crate's code hash.
    pub code: &'a str,
    /// The placed form's fingerprint.
    pub form: &'a Fingerprint,
    /// The tower's start seed.
    pub seed: u32,
    /// The Kit values that move pieces between elements.
    pub kit: &'a Fingerprint,
    /// What the finish map is: its name, while it isn't the crate's own code.
    pub finish: &'a str,
}

/// A tower's fingerprint.
pub fn tower_fingerprint(tower: &ElementId, parts: &TowerKeyParts<'_>) -> Fingerprint {
    FingerprintBuilder::new(TOWER_DOMAIN)
        .str(&tower.to_string())
        .str(parts.code)
        .fingerprint(parts.form)
        .u64(u64::from(parts.seed))
        .fingerprint(parts.kit)
        .str(parts.finish)
        .finish()
}

/// An element's fingerprint: its tower's, its id and its hooks' Kit values.
pub fn element_fingerprint(tower: &Fingerprint, id: &ElementId, hooks: &Fingerprint) -> Fingerprint {
    FingerprintBuilder::new(ELEMENT_DOMAIN)
        .fingerprint(tower)
        .str(&id.to_string())
        .fingerprint(hooks)
        .finish()
}

/// One element in a tower's index.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct IndexEntry {
    /// The element.
    pub id: ElementId,
    /// Its hooks' kinds.
    pub hooks: Vec<HookKind>,
}

/// One show run, as the pages' Show table and the facts' ArchDomains read it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RunFact {
    /// The run id (`house.<Tower>.<role>.NNN`).
    pub id: String,
    /// The run's element, whose Model the Show table names.
    pub element: ElementId,
    /// The tower's key (the ArchDomain's group).
    pub group: String,
    /// The topology's name.
    pub topology: String,
    /// The run's samples.
    pub sample_count: u32,
    /// The domain's origin.
    pub origin: u32,
    /// The domain's direction.
    pub direction: u32,
    /// The domain's radius.
    pub radius: f64,
}

/// A tower's index entry (module doc).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct TowerIndex {
    /// Its elements, in id order.
    pub elements: Vec<IndexEntry>,
    /// Its show runs, in run order.
    pub runs: Vec<RunFact>,
    /// Its lift stops' `Lifts` rows, lowest first.
    pub lifts: Vec<LiftFact>,
    /// Its lobby's `LobbyOpenings` rows.
    pub openings: Vec<LobbyOpeningFact>,
    /// Its doorways into the hall (the facts' `doors`).
    pub doors: Vec<DoorFact>,
    /// Its hall and junction seat (the facts' `hall`, `core`, `columns` and `jambs`).
    pub hall: HallFact,
}

/// An element's entry: its written rows.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CachedElement {
    /// The rows.
    pub rows: ElementRows,
}

/// The index item of `tower` (its container's id).
pub fn index_item(tower: &ElementId) -> String {
    format!("{tower}{INDEX_SUFFIX}")
}

/// A value read from `cache` at `item` and `fingerprint`, or `None` on a miss (a corrupt entry is a miss, with its
/// warning on stderr).
pub fn read<T: for<'de> Deserialize<'de>>(cache: &Cache, item: &str, fingerprint: &Fingerprint) -> Result<Option<T>> {
    match cache.get(item, fingerprint)? {
        Lookup::Hit { bytes, .. } => Ok(Some(graph::decode(&bytes)?)),
        Lookup::Miss => Ok(None),
        Lookup::Corrupt(warning) => {
            eprintln!("NOTE cache {warning}");
            Ok(None)
        }
    }
}

/// `value` encoded, written to `cache` at `item` and `fingerprint`; returns the bytes written.
pub fn write<T: Serialize>(cache: &Cache, item: &str, fingerprint: &Fingerprint, value: &T) -> Result<Vec<u8>> {
    let bytes = graph::encode(value)?.as_bytes().to_vec();
    cache.put(item, fingerprint, &bytes)?;
    Ok(bytes)
}
