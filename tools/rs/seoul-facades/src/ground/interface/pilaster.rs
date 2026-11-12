//! The housed rig columns' pilasters and their caps (GUST's for columns 005 and 006, SKY GATE's for 004;
//! `seoul_towerkit_fin.pilaster`, `seoul_towerkit_cap.cap`), from the stone spec: each proud solid of kind `Fin` with a
//! fixed law is one pilaster (`seoul_core::facts::stone`: NEEDLE's fins are its only varying law), its outline read
//! through the stone evaluator (`seoul_towerkit::law::outlines`), its heights the spec's (the collar's top to the cap's
//! top), so its height follows the rig's columns as the spec does.
//!
//! The spec holds the pilaster's plan as the face query reads it: `pilaster_plan`'s outline (its two front corners,
//! then its two back corners on the face's line). GUST's spec pushes the back corners `SET` into block 1
//! (`seoul_tower_gust.pilaster_proud`, `:680`; `seoul-towers`' `gust::pilasters`), so the stone overlaps the shaft;
//! SKY GATE's keeps the plan as it is (`seoul_tower_skygate.pilaster_proud`, `:487`). The Python's box and cap stand
//! on the plan: for a pushed spec ([`Push::Pushed`]) [`pilaster_of`] moves the back corners `SET` out again along the
//! pilaster's sides.
//! The box runs from the spec's foot to `CAP_T` under its top; the cap (`cap(outline, None, z1)`: a rectangle is one
//! box) from there to the top.

use geom::Vec2;
use geom::pymath::{degrees, dist};
use seoul_core::facts::stone::{ProudKind, ProudLaw, TowerStoneSpec};
use seoul_towerkit::law::outlines;
use seoul_towers::spec::face::PilasterKit;

use super::error::{InterfaceError, Result};
use super::plumb::PlumbBox;

/// A pilaster's outline: its two front corners, then its two back corners (`seoul_towerkit_fin.PilasterOut.outline`).
const CORNERS: usize = 4;
/// Halves a sum of two points.
const HALF: f64 = 2.0;

/// Whether a tower's spec holds its pilasters' back corners pushed into the face (module doc).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Push {
    /// Pushed `SET` in (GUST).
    Pushed,
    /// As `pilaster_plan` gives them (SKY GATE).
    Plan,
}

/// One pilaster: its box and its cap.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pilaster {
    /// The stone box from the collar's top to the cap.
    pub body: PlumbBox,
    /// The cap on it.
    pub cap: PlumbBox,
}

/// Every pilaster of `spec`, in the spec's order; `kit` is the tower's pilaster values and how its spec holds them
/// (`None` for a tower without pilasters, an error if its spec has one).
pub fn pilasters(spec: &TowerStoneSpec, kit: Option<(&PilasterKit, Push)>) -> Result<Vec<Pilaster>> {
    let tower = spec.key.key();
    let mut out = Vec::new();
    for proud in &spec.proud {
        if proud.kind != ProudKind::Fin || !matches!(proud.law, ProudLaw::Fixed(_)) {
            continue;
        }
        let (kit, push) =
            kit.ok_or_else(|| InterfaceError::input(tower, "pilaster values", "the spec has a pilaster"))?;
        for outline in outlines(proud, proud.z0)? {
            out.push(pilaster_of(tower, &outline, proud.z0, proud.z1, kit, push)?);
        }
    }
    Ok(out)
}

/// The pilaster on the spec's `outline` from `z0` to its cap's top `top` (module doc).
pub fn pilaster_of(
    tower: &'static str,
    outline: &[Vec2],
    z0: f64,
    top: f64,
    kit: &PilasterKit,
    push: Push,
) -> Result<Pilaster> {
    let [front_l, front_r, spec_r, spec_l] = <[Vec2; CORNERS]>::try_from(outline)
        .map_err(|_| InterfaceError::input(tower, "a pilaster's outline", format!("{} corners", outline.len())))?;
    let unpush = |front: Vec2, back: Vec2| -> Result<Vec2> {
        match push {
            Push::Pushed => Ok(back + (front - back).normalise()? * kit.set),
            Push::Plan => Ok(back),
        }
    };
    let (back_r, back_l) = (unpush(front_r, spec_r)?, unpush(front_l, spec_l)?);
    let z1 = top - kit.cap_t;
    if z1 <= z0 {
        return Err(InterfaceError::input(
            tower,
            "a pilaster's heights",
            format!("its cap's foot {z1} is not above its foot {z0}"),
        ));
    }
    let body = PlumbBox {
        centre: (front_l + back_r) * (1.0 / HALF),
        along: dist(back_l, back_r),
        across: dist(back_r, front_r),
        z0,
        z1,
        yaw: degrees((back_r.y - back_l.y).atan2(back_r.x - back_l.x)),
    };
    Ok(Pilaster {
        body,
        cap: PlumbBox {
            z0: z1,
            z1: top,
            ..body
        },
    })
}
