//! A proud solid's outlines at a height (`seoul_towerkit_spec.Proud.outlines(z)`), from its closed law.

use geom::Vec2;
use seoul_core::facts::stone::{Proud, ProudKind, ProudLaw};

use crate::error::Result;
use crate::needle::fin_outline;
use crate::union::EdgeKind;

/// The solid's plan outlines at `z` (counter-clockwise). Valid at any z; the face query asks only where it holds, and
/// a collar's eave asks at `max(z0, z1 - BAND_H)`.
pub fn outlines(proud: &Proud, z: f64) -> Result<Vec<Vec<Vec2>>> {
    match &proud.law {
        ProudLaw::Fixed(outlines) => Ok(outlines.clone()),
        ProudLaw::NeedleFin { centre, bearing, k } => Ok(vec![fin_outline(*centre, *bearing, *k, z)?]),
    }
}

/// How many outlines the law gives (`len(p.outlines(z))`, the same at every z).
#[must_use]
pub fn outline_count(proud: &Proud) -> usize {
    match &proud.law {
        ProudLaw::Fixed(outlines) => outlines.len(),
        ProudLaw::NeedleFin { .. } => 1,
    }
}

/// The face query's edge kind for a proud solid's kind.
#[must_use]
pub fn edge_kind(kind: ProudKind) -> EdgeKind {
    match kind {
        ProudKind::Band => EdgeKind::Band,
        ProudKind::Fin => EdgeKind::Fin,
        ProudKind::Collar => EdgeKind::Collar,
    }
}
