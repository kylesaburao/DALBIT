//! [`KeepOut`], a reserved volume, and [`Entry`], a keep-out with its key: its owner and its index among that owner's
//! keep-outs in the producer's list. The key names a keep-out across tiles and registries, so a fill that reads
//! several tiles can drop repeats, and it orders every answer (owner id, then index), never hash order.

use std::collections::BTreeMap;

use geom::{Aabb3, Solid};
use graph::NodeId;
use serde::{Deserialize, Serialize};

use crate::error::{KeepOutError, Result};
use crate::name::{Clearance, KeepOutClass};

/// A volume that must stay clear: the element that owns it, the class it protects, its solid already grown by its
/// clearance, and that clearance with its constant's name.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(try_from = "RawKeepOut", into = "RawKeepOut")]
pub struct KeepOut {
    owner: NodeId,
    class: KeepOutClass,
    solid: Solid,
    clearance: Clearance,
}

/// [`KeepOut`]'s encoded form: the owner as its id's text, checked by `NodeId::new` on decode.
#[derive(Serialize, Deserialize)]
struct RawKeepOut {
    owner: String,
    class: KeepOutClass,
    solid: Solid,
    clearance: Clearance,
}

impl KeepOut {
    /// The keep-out of `raw` grown by `clearance` (`Solid::inflate`: exact for a ball or capsule, a superset for the
    /// other kinds). An error when the solid can't be grown.
    pub fn inflated(owner: NodeId, class: KeepOutClass, raw: &Solid, clearance: Clearance) -> Result<Self> {
        let solid = raw.inflate(clearance.value())?;
        Ok(Self {
            owner,
            class,
            solid,
            clearance,
        })
    }

    /// The element that owns it.
    #[must_use]
    pub fn owner(&self) -> &NodeId {
        &self.owner
    }

    /// The class it protects.
    #[must_use]
    pub fn class(&self) -> &KeepOutClass {
        &self.class
    }

    /// The solid, clearance included.
    #[must_use]
    pub fn solid(&self) -> &Solid {
        &self.solid
    }

    /// The clearance it was grown by.
    #[must_use]
    pub fn clearance(&self) -> &Clearance {
        &self.clearance
    }

    /// Its bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        Ok(self.solid.aabb()?)
    }
}

impl TryFrom<RawKeepOut> for KeepOut {
    type Error = KeepOutError;

    fn try_from(raw: RawKeepOut) -> Result<Self> {
        Ok(Self {
            owner: NodeId::new(raw.owner)?,
            class: raw.class,
            solid: raw.solid,
            clearance: raw.clearance,
        })
    }
}

impl From<KeepOut> for RawKeepOut {
    fn from(k: KeepOut) -> Self {
        Self {
            owner: k.owner.as_str().to_owned(),
            class: k.class,
            solid: k.solid,
            clearance: k.clearance,
        }
    }
}

/// A keep-out with its index among its owner's keep-outs in the producer's list.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
pub struct Entry {
    /// The index among the owner's keep-outs, in the producer's order.
    pub index: usize,
    /// The keep-out.
    pub keep_out: KeepOut,
}

impl Entry {
    /// The key: the owner, then the index.
    #[must_use]
    pub fn key(&self) -> (&NodeId, usize) {
        (&self.keep_out.owner, self.index)
    }
}

/// Every keep-out of the producers' lists as entries, sorted by key. Each keep-out's index counts its owner's
/// keep-outs before it in its own list, so the result doesn't depend on the lists' order. An error when two lists hold
/// keep-outs of one owner (their keys would repeat).
pub fn number<L: AsRef<[KeepOut]>>(lists: &[L]) -> Result<Vec<Entry>> {
    let mut entries = Vec::new();
    for list in lists {
        let mut counts: BTreeMap<&NodeId, usize> = BTreeMap::new();
        for keep_out in list.as_ref() {
            let count = counts.entry(&keep_out.owner).or_insert(0);
            entries.push(Entry {
                index: *count,
                keep_out: keep_out.clone(),
            });
            *count += 1;
        }
    }
    sort_unique(entries)
}

/// The entries sorted by key; an error when a key repeats.
pub(crate) fn sort_unique(mut entries: Vec<Entry>) -> Result<Vec<Entry>> {
    entries.sort_by(|a, b| a.key().cmp(&b.key()));
    if let Some(pair) = entries.windows(2).find(|w| w[0].key() == w[1].key()) {
        let (owner, index) = pair[0].key();
        return Err(KeepOutError::DuplicateKey {
            owner: owner.as_str().to_owned(),
            index,
        });
    }
    Ok(entries)
}

/// The least box holding every keep-out (a producer's bounds for its tiles), `None` for an empty list.
pub fn bounds_of(keep_outs: &[KeepOut]) -> Result<Option<Aabb3>> {
    let mut out: Option<Aabb3> = None;
    for k in keep_outs {
        let b = k.aabb()?;
        out = Some(out.map_or(b, |o| o.union(&b)));
    }
    Ok(out)
}
