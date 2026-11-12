//! Declared contacts (`docs/ops/rules.md` "Construction architecture" point 3): a builder records each intended joint
//! as it places it (this shoe seats on that bearer), and a check reports only the touching or overlapping pairs no one
//! declared.
//!
//! [`Contacts`] holds declarations between two parts ([`Contacts::declare_parts`]) or two whole elements
//! ([`Contacts::declare_elements`]: every part pair between them; an element with itself covers its own parts), each
//! with a [`ContactKind`]. A part pair matches its part declaration first, else its elements'. Pairs are kept in key
//! order (the lesser first), so a declaration matches in either order, and declaring a pair again replaces its kind.
//!
//! The `checks` tier table's `except <check> <a> <b>` pairs come in through [`Contacts::add_exceptions`] as element
//! declarations of kind [`ContactKind::Exception`], so a finding they excuse reaches the caller as excepted (its
//! `EXCEPTED` line) rather than vanishing.

use std::collections::BTreeMap;
use std::fmt;

use checks::{CheckId, ElementId, TierTable};

use crate::error::{ClashError, Result};
use crate::model::PartRef;

/// What a declared contact is.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum ContactKind {
    /// Two pieces joined at an intended joint (a member into a node, a mitred end).
    Joint,
    /// One piece seated in or on another (a shoe on its bearer, a panel in its frame).
    Seat,
    /// One piece bearing on another (a beam resting on a column, a deck on its joists).
    Bearing,
    /// An exception from the tier table (`except <check> <a> <b>`), reported as excepted.
    Exception,
}

/// One declaration's pair, the lesser first.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Declaration<K> {
    /// Two parts.
    Parts(PartRef<K>, PartRef<K>),
    /// Two elements (or one element with itself): every part pair between them.
    Elements(K, K),
}

impl<K: fmt::Display> fmt::Display for Declaration<K> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Parts(a, b) => write!(f, "{a} {b}"),
            Self::Elements(a, b) => write!(f, "{a} {b}"),
        }
    }
}

/// The declared contacts of a run (module doc).
#[derive(Clone, Debug)]
pub struct Contacts<K> {
    parts: BTreeMap<(PartRef<K>, PartRef<K>), ContactKind>,
    elements: BTreeMap<(K, K), ContactKind>,
}

impl<K> Default for Contacts<K> {
    fn default() -> Self {
        Self {
            parts: BTreeMap::new(),
            elements: BTreeMap::new(),
        }
    }
}

/// The two in key order.
fn ordered<T: Ord>(a: T, b: T) -> (T, T) {
    if a <= b { (a, b) } else { (b, a) }
}

impl<K: Ord + Clone + fmt::Display> Contacts<K> {
    /// No declarations.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// Declares that parts `a` and `b` meet; an error when they are one part.
    pub fn declare_parts(&mut self, a: PartRef<K>, b: PartRef<K>, kind: ContactKind) -> Result<()> {
        if a == b {
            return Err(ClashError::SelfContact(a.element.to_string(), a.part));
        }
        self.parts.insert(ordered(a, b), kind);
        Ok(())
    }

    /// Declares that elements `a` and `b` meet: every part pair between them (with `a == b`, between its own parts).
    pub fn declare_elements(&mut self, a: K, b: K, kind: ContactKind) {
        self.elements.insert(ordered(a, b), kind);
    }

    /// Declares the tier table's exceptions of `check` as element declarations of kind [`ContactKind::Exception`],
    /// each element id mapped to the caller's key by `key` (an id it maps to `None` isn't in this run and is skipped).
    /// Returns how many were declared.
    pub fn add_exceptions(
        &mut self,
        table: &TierTable,
        check: &CheckId,
        mut key: impl FnMut(&ElementId) -> Option<K>,
    ) -> usize {
        let mut added = 0;
        for (id, a, b) in table.exceptions() {
            if id != check {
                continue;
            }
            if let (Some(a), Some(b)) = (key(a), key(b)) {
                self.declare_elements(a, b, ContactKind::Exception);
                added += 1;
            }
        }
        added
    }

    /// The declaration covering parts `a` and `b`, in either order, and its kind: the part declaration first, else
    /// the elements'.
    #[must_use]
    pub fn find(&self, a: &PartRef<K>, b: &PartRef<K>) -> Option<(Declaration<K>, ContactKind)> {
        let (lo, hi) = ordered(a, b);
        if let Some(kind) = self.parts.get(&(lo.clone(), hi.clone())) {
            return Some((Declaration::Parts(lo.clone(), hi.clone()), *kind));
        }
        let (ea, eb) = ordered(&lo.element, &hi.element);
        self.elements
            .get(&(ea.clone(), eb.clone()))
            .map(|kind| (Declaration::Elements(ea.clone(), eb.clone()), *kind))
    }

    /// Every declaration and its kind: part declarations first, then element ones, each in key order.
    pub fn declarations(&self) -> impl Iterator<Item = (Declaration<K>, ContactKind)> + '_ {
        let parts = self
            .parts
            .iter()
            .map(|((a, b), k)| (Declaration::Parts(a.clone(), b.clone()), *k));
        let elements = self
            .elements
            .iter()
            .map(|((a, b), k)| (Declaration::Elements(a.clone(), b.clone()), *k));
        parts.chain(elements)
    }

    /// Whether nothing is declared.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.parts.is_empty() && self.elements.is_empty()
    }
}
