//! A node's declared finishes: the source ids it declares ([`finish_inputs`]), their swatches read back in its build
//! ([`FinishSet`]), and the compaction's opaque predicate for its rows ([`Opaque`]).

use std::collections::btree_map::Entry;
use std::collections::{BTreeMap, BTreeSet};

use graph::{BuildError, BuildInputs, SourceId};

use crate::element::ElementRows;
use crate::error::Result;
use crate::finishes::error::FinishError;
use crate::finishes::key::FinishKey;
use crate::finishes::resolve::Swatches;
use crate::finishes::swatch::Swatch;
use crate::rows::Finish;

/// The source ids of `keys`' swatches, each once (tones removed), in key order: what a node using them declares
/// (`node::Inputs::finishes` adds them).
pub fn finish_inputs<'a>(keys: impl IntoIterator<Item = &'a FinishKey>) -> Result<Vec<SourceId>> {
    let bases: BTreeSet<FinishKey> = keys.into_iter().map(FinishKey::base).collect();
    bases.iter().map(FinishKey::source_id).collect()
}

/// The swatches of a node's declared finish keys (tones removed): only these may be written by its writer.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct FinishSet {
    swatches: BTreeMap<FinishKey, Swatch>,
}

impl FinishSet {
    /// The swatches of `keys`, read from `swatches`.
    pub fn resolve<'a>(
        swatches: &impl Swatches,
        keys: impl IntoIterator<Item = &'a FinishKey>,
    ) -> std::result::Result<Self, FinishError> {
        let mut out = BTreeMap::new();
        for key in keys {
            if let Entry::Vacant(slot) = out.entry(key.base()) {
                let swatch = swatches.swatch_of(slot.key())?;
                slot.insert(swatch);
            }
        }
        Ok(Self { swatches: out })
    }

    /// The swatches of `keys` from a build's inputs, where the node declared them ([`finish_inputs`]).
    pub fn from_inputs<'a>(
        inputs: &BuildInputs,
        keys: impl IntoIterator<Item = &'a FinishKey>,
    ) -> std::result::Result<Self, BuildError> {
        let mut out = BTreeMap::new();
        for key in keys {
            if let Entry::Vacant(slot) = out.entry(key.base()) {
                let id = slot.key().source_id().map_err(|e| BuildError::failed(e.to_string()))?;
                let swatch: Swatch = inputs.source(&id)?;
                slot.insert(swatch);
            }
        }
        Ok(Self { swatches: out })
    }

    /// The key of a row's finish when the set holds it, else [`FinishError::Undeclared`] (or
    /// [`FinishError::NotAKey`]).
    pub fn check(&self, finish: &Finish) -> std::result::Result<FinishKey, FinishError> {
        let key = FinishKey::of(finish)?;
        if self.swatches.contains_key(&key.base()) {
            Ok(key)
        } else {
            Err(FinishError::Undeclared {
                key: finish.as_str().to_owned(),
            })
        }
    }

    /// The keys held, tones removed, in order.
    pub fn keys(&self) -> impl Iterator<Item = &FinishKey> {
        self.swatches.keys()
    }
}

impl Swatches for FinishSet {
    fn swatch_of(&self, key: &FinishKey) -> std::result::Result<Swatch, FinishError> {
        self.swatches
            .get(&key.base())
            .cloned()
            .ok_or_else(|| FinishError::Undeclared { key: key.to_string() })
    }
}

/// Whether each finish of an element's parts can hide another row: the compaction's `Spec.opaque`
/// (`spec.opaque = &|f| opaque.is_opaque(f)`).
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Opaque {
    by_finish: BTreeMap<Finish, bool>,
}

impl Opaque {
    /// Resolves the finish of every part of `rows`; a key that doesn't resolve is the error.
    pub fn for_rows(swatches: &impl Swatches, rows: &ElementRows) -> std::result::Result<Self, FinishError> {
        let mut by_finish = BTreeMap::new();
        for part in &rows.parts {
            if let Entry::Vacant(slot) = by_finish.entry(part.finish.clone()) {
                let opaque = swatches.swatch_of(&FinishKey::of(slot.key())?)?.opaque();
                slot.insert(opaque);
            }
        }
        Ok(Self { by_finish })
    }

    /// Whether a part of `finish` hides what lies inside it. Every part finish of the rows it was made for is
    /// resolved; any other finish is not opaque, so it never removes a row.
    #[must_use]
    pub fn is_opaque(&self, finish: &Finish) -> bool {
        self.by_finish.get(finish).copied().unwrap_or(false)
    }
}
