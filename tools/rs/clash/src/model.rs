//! The caller's input as plain structs: an [`Element`] (an id, its fingerprint, its parts) and a [`Part`] (a prepared
//! solid and its finish), and [`PartRef`], a part named by its element and its index there.
//!
//! The element id `K` is the caller's own key (seoul-core's element id, a string): ordered, so pairs and findings come
//! out in key order whatever order the elements were given in, and displayed, to name a pair's cache entry. The finish
//! `F` is the caller's finish key (seoul-core's `FinishKey`): compared for the visibility classifier and passed to its
//! predicates.

use std::fmt;

use cache::Fingerprint;
use geom::{Aabb3, Prepared, Solid};

use crate::error::Result;

/// One part: its solid, prepared once for every narrow test, and its finish.
#[derive(Clone, Debug)]
pub struct Part<F> {
    solid: Prepared,
    finish: F,
}

impl<F> Part<F> {
    /// The part of `solid` in `finish`; an error when the solid's bounds or polyhedron can't be built.
    pub fn new(solid: &Solid, finish: F) -> Result<Self> {
        Ok(Self {
            solid: Prepared::new(solid)?,
            finish,
        })
    }

    /// The part of a solid already prepared.
    pub fn from_prepared(solid: Prepared, finish: F) -> Self {
        Self { solid, finish }
    }

    /// The prepared solid.
    #[must_use]
    pub fn solid(&self) -> &Prepared {
        &self.solid
    }

    /// The finish.
    #[must_use]
    pub fn finish(&self) -> &F {
        &self.finish
    }

    /// The solid's bounding box.
    #[must_use]
    pub fn aabb(&self) -> &Aabb3 {
        self.solid.aabb()
    }
}

/// One element: its id, its fingerprint and its parts in a fixed order.
///
/// The fingerprint is the caller's (the element node's output hash, or its rows' fingerprint) and must change whenever
/// a part's solid, finish or index changes: a cached pair's part indices and findings are read back on its match.
#[derive(Clone, Debug)]
pub struct Element<K, F> {
    /// The id.
    pub id: K,
    /// The fingerprint of everything the parts are built from.
    pub fingerprint: Fingerprint,
    /// The parts.
    pub parts: Vec<Part<F>>,
}

impl<K, F> Element<K, F> {
    /// The union of the parts' boxes; `None` for an element with no parts.
    #[must_use]
    pub fn bounds(&self) -> Option<Aabb3> {
        let mut parts = self.parts.iter().map(Part::aabb);
        let first = *parts.next()?;
        Some(parts.fold(first, |acc, b| acc.union(b)))
    }
}

/// A part named by its element's id and its index among that element's parts.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct PartRef<K> {
    /// The element's id.
    pub element: K,
    /// The part's index in the element.
    pub part: usize,
}

impl<K> PartRef<K> {
    /// Part `part` of `element`.
    pub fn new(element: K, part: usize) -> Self {
        Self { element, part }
    }
}

impl<K: fmt::Display> fmt::Display for PartRef<K> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{}#{}", self.element, self.part)
    }
}
