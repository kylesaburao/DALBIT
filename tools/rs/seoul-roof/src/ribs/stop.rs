//! Where a piece end stops at a face (`seoul_roof_ribs_layout.py`'s `_hit`, `_enter`, `Stop`, `_stop`, `_stop_at`
//! and `_stop_planes`): each of the end's four corner lines run on to what it meets first, the lagging edge picking
//! the fill that closes the gap behind the end's last corners.

use geom::Vec3;
use serde::{Deserialize, Serialize};

use crate::joint::wedge::{FillStop, RunFrame};
use crate::ribs::face::{Face, Plane, PlaneSolid};
use crate::ribs::rib::{PARALLEL, RibRules, offsets};

/// Where the corner line `o + off + s t` meets the plane (`_hit`); `None` when parallel.
#[must_use]
pub fn hit(f: &RunFrame, off: Vec3, plane: &Plane) -> Option<f64> {
    let den = f.t.dot(plane.m);
    if den.abs() < PARALLEL {
        return None;
    }
    Some((plane.q - f.o - off).dot(plane.m) / den)
}

/// Where the corner line `o + off + s t`, run toward `sign`, enters and leaves a convex solid (in `sign s`) and the
/// plane it enters by (`_enter`); `None` when it passes by.
#[must_use]
pub fn enter(f: &RunFrame, off: Vec3, solid: &PlaneSolid, sign: f64, joint_tol: f64) -> Option<(f64, f64, Plane)> {
    let p0 = f.o + off;
    let (mut u_in, mut u_out, mut met) = (f64::NEG_INFINITY, f64::INFINITY, None);
    for pl in solid {
        let (g, den) = ((p0 - pl.q).dot(pl.m), sign * f.t.dot(pl.m));
        if den.abs() < PARALLEL {
            if g > joint_tol {
                return None;
            }
            continue;
        }
        let u = -g / den;
        if den < 0.0 && u > u_in {
            (u_in, met) = (u, Some(*pl));
        } else if den > 0.0 {
            u_out = if u < u_out { u } else { u_out };
        }
    }
    let met = met?;
    if u_in > u_out + joint_tol {
        return None;
    }
    Some((u_in, u_out, met))
}

/// Where a piece end stops at a face and the fill closing the gap behind its last corners (`Stop`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Stop {
    /// The stop along the piece's run.
    pub s: f64,
    /// The fill's leg runs across the rib (its sides lag), else up its depth.
    pub across: bool,
    /// The lagging edge: a side's offset along `b`, or a depth under the top.
    pub far: f64,
    /// The fill's leg along the rib.
    pub fill: f64,
    /// The plane the first corner met.
    pub met: Plane,
}

impl Stop {
    /// The stop's geometry as the fill wedge reads it.
    #[must_use]
    pub fn fill_stop(&self) -> FillStop {
        FillStop {
            s: self.s,
            across: self.across,
            far: self.far,
            fill: self.fill,
        }
    }
}

/// The corner order of [`offsets`]: (side index, depth index).
const CORNERS: [(usize, usize); 4] = [(0, 0), (0, 1), (1, 0), (1, 1)];

/// The Stop where a piece end's first corner meets what `meets(off)` gives for each corner line (`_stop_at`); `None`
/// when no corner meets anything.
fn stop_at(f: &RunFrame, rules: &RibRules, high: bool, meets: impl Fn(Vec3) -> Vec<(f64, Plane)>) -> Option<Stop> {
    let sign = if high { 1.0 } else { -1.0 };
    let (w, h) = (rules.sec.w, rules.sec.h);
    let mut hits = [[f64::INFINITY; 2]; 2];
    let (mut first, mut met) = (f64::INFINITY, None);
    for ((_, _, off), (vi, yi)) in offsets(f, w / 2.0, 0.0, h).into_iter().zip(CORNERS) {
        for (s, pl) in meets(off) {
            if s < hits[vi][yi] {
                hits[vi][yi] = s;
                if s < first {
                    (first, met) = (s, Some(pl));
                }
            }
        }
    }
    let met = met?;
    let mut best = Stop {
        s: sign * first,
        across: true,
        far: 0.0,
        fill: 0.0,
        met,
    };
    let sides = [-w / 2.0, w / 2.0];
    let depths = [0.0, h];
    let lag = |a: f64, b: f64| (if b < a { b } else { a }) - first;
    for vi in 0..2 {
        let l = lag(hits[vi][0], hits[vi][1]);
        if l < f64::INFINITY && l > best.fill {
            (best.across, best.far, best.fill) = (true, sides[vi], l);
        }
    }
    for yi in 0..2 {
        let l = lag(hits[0][yi], hits[1][yi]);
        if l < f64::INFINITY && l > best.fill {
            (best.across, best.far, best.fill) = (false, depths[yi], l);
        }
    }
    Some(best)
}

/// The planes of `planes` a piece end running toward `high` faces.
fn toward(f: &RunFrame, planes: &[Plane], high: bool) -> Vec<Plane> {
    let sign = if high { 1.0 } else { -1.0 };
    planes
        .iter()
        .copied()
        .filter(|pl| sign * f.t.dot(pl.m) < -PARALLEL)
        .collect()
}

/// A piece end at a face's planes (`_stop_planes`): `None` when it runs toward none of them.
#[must_use]
pub fn stop_planes(f: &RunFrame, rules: &RibRules, planes: &[Plane], high: bool) -> Option<Stop> {
    let sign = if high { 1.0 } else { -1.0 };
    let toward = toward(f, planes, high);
    stop_at(f, rules, high, |off| {
        toward
            .iter()
            .filter_map(|pl| hit(f, off, pl).map(|s| (sign * s, *pl)))
            .collect()
    })
}

/// A piece end at a face (`_stop`) and whether it landed on a solid: on the face's solids where its corners meet one,
/// or on any solid in `near` it meets first; a face with no solids (a hub's, a first family rib's side) stops it at
/// its planes or a nearer solid, and a first family rib's side planes stop it whatever else the face holds (they
/// stand in for that rib's built solids, design rule B6). A solid the corner line leaves behind `reference` (the piece's other end) is passed.
/// Failing all, the face's planes.
#[must_use]
pub fn stop(
    f: &RunFrame,
    rules: &RibRules,
    face: &Face,
    near: &[&PlaneSolid],
    high: bool,
    reference: f64,
) -> (Option<Stop>, bool) {
    let sign = if high { 1.0 } else { -1.0 };
    let solids: Vec<&PlaneSolid> = face.solids.iter().chain(near.iter().copied()).collect();
    let planes = if face.solids.is_empty() {
        toward(f, &face.planes(), high)
    } else {
        toward(f, &face.sides, high)
    };
    let got = stop_at(f, rules, high, |off| {
        let mut out: Vec<(f64, Plane)> = planes
            .iter()
            .filter_map(|pl| hit(f, off, pl).map(|s| (sign * s, *pl)))
            .collect();
        for x in &solids {
            if let Some((u_in, u_out, met)) = enter(f, off, x, sign, rules.joint_tol)
                && u_out > sign * reference + rules.coplanar_set
            {
                out.push((u_in, met));
            }
        }
        out
    });
    if got.is_some() || face.solids.is_empty() {
        let landed = got.is_some() && !face.solids.is_empty();
        return (got, landed);
    }
    (stop_planes(f, rules, &face.planes(), high), false)
}
