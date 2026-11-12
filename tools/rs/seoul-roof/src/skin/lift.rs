//! How far a skin plate lifts (design decision 5 and row S5): the most any keep-out it would meet stands over its
//! underside inside its footprint (`crate::rise`), each keep-out class with its floor: `structure` tops at contact
//! (the tower edges and beams at SKY GATE's step), `lattice` under the deck's thinnest board and COPLANAR_SET more
//! (`LIFT_THIN_MIN` of `DECK_T`: the pads a board lifts over), and for a high course the low courses' `skin-inner`
//! keep-outs (already grown by COPLANAR_SET). A chain lifts once: each plate's need on its first lay, each joint the
//! larger of its two plates', one re-lay (`chain`).

use geom::solid::Block;
use geom::{Frame, Prepared, Solid, Vec3};
use keepout::{KeepOutClass, KeepOutSource, clash_prepared};
use seoul_core::consts::RoofDims;

use crate::error::RoofError;
use crate::rise::{LIFT_THIN_MIN, rise};
use crate::skin::plate::Plate;

/// A keep-out class a plate lifts over and how far its underside must stand over the class's top.
#[derive(Clone, Debug, PartialEq)]
pub struct LiftRule {
    /// The class.
    pub class: KeepOutClass,
    /// The floor over its top.
    pub floor: f64,
}

/// The lattice's floor (row S5): the deck's thinnest board (`LIFT_THIN_MIN` of `DECK_T`) and COPLANAR_SET.
#[must_use]
pub fn lattice_floor(coplanar_set: f64) -> f64 {
    LIFT_THIN_MIN * RoofDims::DECK_T + coplanar_set
}

/// The keep-outs a strip's plates lift over: a source, the rules and the overlap tolerance (`COPLANAR_TOL`).
#[derive(Clone, Copy)]
pub struct Lifter<'a> {
    /// The keep-outs.
    pub source: &'a dyn KeepOutSource,
    /// The classes and their floors.
    pub rules: &'a [LiftRule],
    /// A keep-out met no deeper than this is not lifted over.
    pub pen_tol: f64,
}

impl std::fmt::Debug for Lifter<'_> {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.debug_struct("Lifter")
            .field("rules", &self.rules)
            .field("pen_tol", &self.pen_tol)
            .finish_non_exhaustive()
    }
}

/// A plate's box: its mid-plane frame, half length, `hz` across, SHINGLE_T thick, moved `down` along its normal.
fn plate_solid(pl: &Plate, hz: f64, down: f64) -> Result<Solid, RoofError> {
    let frame = Frame::from_axes(pl.o - pl.y * down, pl.x, pl.y)?;
    let size = Vec3::new(2.0 * pl.half, 2.0 * hz, RoofDims::SHINGLE_T);
    Ok(Solid::Block(Block::new(frame, size)?))
}

impl Lifter<'_> {
    /// How far the plate (its box `hz` across) must lift: the most, over the rules, that a keep-out its box lowered by
    /// the rule's floor meets stands over that box's underside along the plate's normal; 0 when it meets none.
    pub fn need(&self, pl: &Plate, hz: f64) -> Result<f64, RoofError> {
        let mut most: f64 = 0.0;
        for rule in self.rules {
            let low = plate_solid(pl, hz, rule.floor)?;
            let hits = self.source.near(&low.aabb()?, std::slice::from_ref(&rule.class))?;
            if hits.is_empty() {
                continue;
            }
            let mine = Prepared::new(&low)?;
            for h in &hits {
                if clash_prepared(&mine, &*h.prepare()?, self.pen_tol)? {
                    most = most.max(rise(&low, pl.y, h.keep_out.solid())?);
                }
            }
        }
        Ok(most)
    }
}
