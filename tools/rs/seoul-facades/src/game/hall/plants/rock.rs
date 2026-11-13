//! A rock fitted to its bed: the two parts of a rock that stand on the ground, `planting`'s base and `rock_extras`'
//! skirt, kept off the edge stones of the bed or lawn whose top holds the rock's foot ([`super::moss::bed`]), which a
//! rock standing near its bed's edge would otherwise cross. The cap and the crest stand over the stones and keep their
//! places, and so does a rock clear of its stones.
//!
//! - **The base**, a block square to the study's axes on a bed square to them, is cut back to the stones' inner faces
//!   and the bed's sides, which it meets butted; it keeps its foot.
//! - **The skirt**, a square turned an eighth of a turn, can't be cut square: it is moved the least way along the bed's
//!   axes that takes it off the stones, its faces the coplanar set off any face at a stone (the moss pad's, fitted to
//!   the same stones, `super::moss`), and, where that would take a corner farther from the foot than the base's
//!   corners reach (the rock's margin, `planting::shapes::margin`), it is made smaller until it fits within that reach.
//!   Where no size fits, the fit fails ([`OFF_BED`]).

use geom::Vec3;

use super::moss::{Ground, bed, bounds, edge_stones};
use crate::game::hall::table::{HallTable, Piece, Plant};
use crate::game::park::solids::Local;
use crate::lower::Coplanar;
use crate::{FacadeError, Result};

/// Why [`fit`] fails: the skirt fits off the stones only past the base's reach, or the base's sides lie square to no
/// axis of the bed.
pub const OFF_BED: &str = "a rock's base or skirt can't be fitted off its bed's edge stones within the rock's margin";

/// A part's reach across the ground in a bed's frame: its low and high corner (along, across), and its bottom and top.
struct Footprint {
    ground: [[f64; 2]; 2],
    y: [f64; 2],
}

/// The corners of the box `l`.
fn corners(l: &Local) -> Vec<Vec3> {
    let half = l.size.map(|s| s / 2.0);
    let mut out = Vec::with_capacity(8);
    for a in [-1.0, 1.0] {
        for b in [-1.0, 1.0] {
            for c in [-1.0, 1.0] {
                out.push(l.centre + l.axes[0] * (a * half[0]) + l.axes[1] * (b * half[1]) + l.axes[2] * (c * half[2]));
            }
        }
    }
    out
}

fn footprint(l: &Local, frame: &Ground) -> Footprint {
    let mut ground = [[f64::INFINITY; 2], [f64::NEG_INFINITY; 2]];
    let mut y = [f64::INFINITY, f64::NEG_INFINITY];
    for p in corners(l) {
        for (k, v) in frame.local(p.x, p.z).into_iter().enumerate() {
            ground[0][k] = ground[0][k].min(v);
            ground[1][k] = ground[1][k].max(v);
        }
        y = [y[0].min(p.y), y[1].max(p.y)];
    }
    Footprint { ground, y }
}

/// The farthest a corner of `l` lies from `at` across the ground.
fn reach(l: &Local, at: Vec3) -> f64 {
    corners(l)
        .iter()
        .map(|p| (p.x - at.x).hypot(p.z - at.z))
        .fold(0.0, f64::max)
}

/// The room on the bed for the part `part`, in the bed's frame: the bed's footprint narrowed, along each axis, by every
/// stone beside the part that way (one that stands as high as the part's foot and spans the part's reach across).
fn room(bed: &Piece, stones: &[&Piece], frame: &Ground, part: &Footprint, tol: f64) -> [[f64; 2]; 2] {
    let [mut lo, mut hi] = bounds(bed, frame);
    let [plo, phi] = part.ground;
    for stone in stones {
        let (bottom, top) = (
            stone.centre[1] - stone.size[1] / 2.0,
            stone.centre[1] + stone.size[1] / 2.0,
        );
        if top.min(part.y[1]) - bottom.max(part.y[0]) <= tol {
            continue;
        }
        let [elo, ehi] = bounds(stone, frame);
        for k in 0..2 {
            let other = 1 - k;
            if ehi[other].min(phi[other]) - elo[other].max(plo[other]) <= tol {
                continue;
            }
            let mid = (plo[k] + phi[k]) / 2.0;
            if ehi[k] <= mid {
                lo[k] = lo[k].max(ehi[k]);
            } else if elo[k] >= mid {
                hi[k] = hi[k].min(elo[k]);
            }
        }
    }
    [lo, hi]
}

/// The base `base` cut back to its room (module doc).
fn cut(base: &Local, bed: &Piece, stones: &[&Piece], frame: &Ground, tol: f64) -> Result<Local> {
    let part = footprint(base, frame);
    let [lo, hi] = room(bed, stones, frame, &part, tol);
    let [plo, phi] = part.ground;
    let directions = frame.axes();
    let (mut centre, mut size) = (base.centre, base.size);
    for (i, axis) in base.axes.iter().enumerate() {
        if axis.y.abs() > tol {
            continue;
        }
        let k = (0..2)
            .find(|k| axis.dot(directions[*k]).abs() >= 1.0 - tol)
            .ok_or(FacadeError::Junction(OFF_BED))?;
        if plo[k] >= lo[k] && phi[k] <= hi[k] {
            continue;
        }
        let (from, to) = (plo[k].max(lo[k]), phi[k].min(hi[k]));
        if to - from <= tol {
            return Err(FacadeError::Junction(OFF_BED));
        }
        size[i] = to - from;
        centre += directions[k] * ((from + to - plo[k] - phi[k]) / 2.0);
    }
    Ok(Local { centre, size, ..*base })
}

/// The skirt `skirt` moved off the stones and, where it must be, made smaller within `most` of `foot` (module doc).
fn settle(
    skirt: &Local,
    bed: &Piece,
    stones: &[&Piece],
    frame: &Ground,
    (foot, most): (Vec3, f64),
    coplanar: Coplanar,
) -> Result<Local> {
    let tol = coplanar.tol;
    let part = footprint(skirt, frame);
    let [lo, hi] = room(bed, stones, frame, &part, tol);
    // How far a corner stops short of the room's side that way so the faces meeting at it stand the set off the side's
    // corner faces: the set over the steepest of the skirt's faces across that way.
    let directions = frame.axes();
    let short = [0, 1].map(|k| {
        let steepest = skirt
            .axes
            .iter()
            .filter(|a| a.y.abs() <= tol)
            .map(|a| a.dot(directions[k]).abs())
            .fold(0.0, f64::max);
        coplanar.set / steepest
    });
    let lo = [0, 1].map(|k| lo[k] + short[k]);
    let hi = [0, 1].map(|k| hi[k] - short[k]);
    let [plo, phi] = part.ground;
    let centre = [0, 1].map(|k| (plo[k] + phi[k]) / 2.0);
    let half = [0, 1].map(|k| (phi[k] - plo[k]) / 2.0);
    let corner = reach(skirt, skirt.centre);
    // The room either side of the centre, and the largest share of its size the skirt keeps: its room's width, and
    // the reach left once it moves off the nearer stone.
    let below = [0, 1].map(|k| centre[k] - lo[k]);
    let above = [0, 1].map(|k| hi[k] - centre[k]);
    let share = (0..2)
        .flat_map(|k| {
            [
                (below[k] + above[k]) / (2.0 * half[k]),
                (most + below[k]) / (half[k] + corner),
                (most + above[k]) / (half[k] + corner),
            ]
        })
        .fold(1.0, f64::min);
    if share <= 0.0 {
        return Err(FacadeError::Junction(OFF_BED));
    }
    let shift = [0, 1].map(|k| 0.0_f64.max(share * half[k] - below[k]).min(above[k] - share * half[k]));
    let [u, w] = frame.axes();
    let centre = skirt.centre + u * shift[0] + w * shift[1];
    let out = Local {
        centre,
        size: [0, 1, 2].map(|i| {
            if skirt.axes[i].y.abs() > tol {
                skirt.size[i]
            } else {
                skirt.size[i] * share
            }
        }),
        ..*skirt
    };
    if reach(&out, foot) > most + tol {
        return Err(FacadeError::Junction(OFF_BED));
    }
    Ok(out)
}

/// The rock `plant`'s base and skirt fitted to its bed (module doc) by the coplanar values `coplanar`; as they are where
/// no bed's top holds its foot within `coplanar.tol`.
pub fn fit(t: &HallTable, plant: &Plant, base: &Local, skirt: &Local, coplanar: Coplanar) -> Result<(Local, Local)> {
    let tol = coplanar.tol;
    let Some(bed) = bed(t, plant, tol) else {
        return Ok((*base, *skirt));
    };
    let frame = Ground::of(bed);
    let stones = edge_stones(t, plant);
    let [x, y, z] = plant.at;
    let foot = Vec3::new(x, y, z);
    let most = reach(base, foot);
    Ok((
        cut(base, bed, &stones, &frame, tol)?,
        settle(skirt, bed, &stones, &frame, (foot, most), coplanar)?,
    ))
}
