//! The crown node (`roof.spine_crown.main`, `_write_hub`): the dark bronze hexagonal hub on the stage's centre (apothem
//! `HUB_R`, three faces square to the spines' bearings, its top on S, its foot `HUB_DROP` under the spines' soffits),
//! the bronze boss, the brass medallion and the `HUB_BOLTS` bolt caps under it, and the one `hub` keep-out (design
//! section 4): a cylinder of radius `HUB_CLEAR` about the root, from the medallion's foot to the hub's top, grown by
//! nothing (it is built at its clearance, as the slot is).
//!
//! The hub's two halves are `seoul_stadium_parts.prism`'s rows: each half a trapezoid in the frame of its parallel
//! sides, written as `seoul_stadium_geom.trapezoid_pieces`' box over the common span and a right wedge each side
//! ([`prism_pieces`]; the oblique branch, which a hexagon's half never takes, is refused).

use std::f64::consts::PI;

use geom::pymath::{degrees, dist, radians};
use geom::solid::Cylinder;
use geom::{Frame, Solid, Vec2, Vec3};
use graph::NodeId;
use keepout::{Clearance, KeepOut};
use seoul_core::consts::roof_dims::RoofDims;
use seoul_core::facts::SpineCurve;
use seoul_core::facts::shell::ShellData;
use seoul_core::rows::Shape;
use serde::{Deserialize, Serialize};

use crate::element::ElementOut;
use crate::names::keepout::{HUB, class, row};
use crate::names::rows::component::{SPINE_HUB, SPINE_HUB_BOLT_CAP, SPINE_HUB_BOSS, SPINE_HUB_MEDALLION};
use crate::names::rows::{model, numbered_id, source};
use crate::spines::consts::{
    END_BAY, HUB_BOLT_R, HUB_BOLTS, HUB_BOSS_D, HUB_BOSS_H, HUB_DROP, HUB_FACES, HUB_MEDALLION_D, HUB_MEDALLION_H,
    HUB_R, SpineRules,
};
use crate::spines::error::{Result, SpineError};
use crate::spines::layout::{layout, unit2};
use crate::spines::pieces::Stuff;
use crate::spines::solids::PartSolid;
use crate::spines::write::{Out, PieceRows};
use seoul_roofshell::ShellEval;

/// `PARALLEL_EPS` (`studio/context/seoul_stadium_parts.py:33`): sides whose unit directions' cross is under this are
/// parallel.
pub const PARALLEL_EPS: f64 = 1e-9;
/// `LENGTH_EPS` (`studio/context/seoul_stadium_geom.py:82`): lengths closer than this are equal.
pub const LENGTH_EPS: f64 = 1e-7;
/// `WEDGE_PITCH_DEG` (`studio/context/seoul_stadium_parts.py:32`): stands a wedge's local +X up.
pub const WEDGE_PITCH_DEG: f64 = 90.0;
/// A quadrilateral's corners.
const QUAD: usize = 4;

/// What the crown exports: the hub's hexagon (CCW), its foot and top, and its rows by piece.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CrownFacts {
    /// The hexagon.
    pub hexagon: Vec<Vec2>,
    /// The hub's foot.
    pub z0: f64,
    /// Its top (S at the root).
    pub z1: f64,
    /// The rows by piece.
    pub pieces: Vec<PieceRows>,
}

/// The hub's hexagon, CCW: its faces square to `bearing + k 60` degrees at `HUB_R` (`hub_corners`).
#[must_use]
pub fn hub_corners(root: Vec2, bearing: f64) -> Vec<Vec2> {
    let faces = HUB_FACES as f64;
    let r = HUB_R / (PI / faces).cos();
    (0..HUB_FACES)
        .map(|k| {
            let a = bearing + PI / faces * (2.0 * k as f64 + 1.0);
            Vec2::new(root.x + r * a.cos(), root.y + r * a.sin())
        })
        .collect()
}

/// A plan piece in a trapezoid's frame: a box `(x0, y0)..(x1, y1)` or a right triangle (corner, then its legs' ends).
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum PlanPiece {
    /// A box.
    Box(Vec2, Vec2),
    /// A right triangle.
    Tri(Vec2, Vec2, Vec2),
}

/// `_side_triangle`: the right triangle between a slanted side and the common span's end `edge_x`.
fn side_triangle(y0: f64, y1: f64, x0: f64, x1: f64, edge_x: f64) -> Option<PlanPiece> {
    if (x1 - x0).abs() < LENGTH_EPS {
        return None;
    }
    if edge_x == x1 {
        return Some(PlanPiece::Tri(Vec2::new(x1, y0), Vec2::new(x0, y0), Vec2::new(x1, y1)));
    }
    Some(PlanPiece::Tri(Vec2::new(x0, y1), Vec2::new(x1, y1), Vec2::new(x0, y0)))
}

/// A convex quad with a parallel pair as its pieces in the frame of its first parallel side: (origin, yaw in degrees,
/// pieces) (`prism`, `_quad_trapezoid`, `trapezoid_pieces`).
pub fn prism_pieces(quad: &[Vec2]) -> Result<(Vec2, f64, Vec<PlanPiece>)> {
    if quad.len() != QUAD {
        return Err(SpineError::Prism("a prism takes 4 points"));
    }
    let area: f64 = (0..QUAD)
        .map(|i| {
            let (p, q) = (quad[i], quad[(i + 1) % QUAD]);
            p.x * q.y - q.x * p.y
        })
        .sum::<f64>()
        / 2.0;
    let q: Vec<Vec2> = if area >= 0.0 {
        quad.to_vec()
    } else {
        quad.iter().rev().copied().collect()
    };
    let parallel = |a: Vec2, b: Vec2, c: Vec2, d: Vec2| {
        let (u, v) = (unit2(b - a), unit2(d - c));
        (u.x * v.y - u.y * v.x).abs() < PARALLEL_EPS
    };
    let start = [0_usize, 1]
        .into_iter()
        .find(|&s| parallel(q[s], q[s + 1], q[if s == 0 { s + 3 } else { 0 }], q[s + 2]))
        .ok_or(SpineError::Prism("the quad has no parallel sides"))?;
    let [p0, p1, p2, p3] = [0, 1, 2, 3].map(|k| q[(start + k) % QUAD]);
    let u = unit2(p1 - p0);
    let yaw = degrees(u.y.atan2(u.x));
    let local = |p: Vec2| {
        let d = p - p0;
        Vec2::new(d.x * u.x + d.y * u.y, -d.x * u.y + d.y * u.x)
    };
    let (l1, l2, l3) = (local(p1), local(p2), local(p3));
    let (y0, y1, xl0, xr0, xl1, xr1) = (0.0, (l2.y + l3.y) / 2.0, 0.0, l1.x, l3.x, l2.x);
    let (a, b) = (f64::max(xl0, xl1), f64::min(xr0, xr1));
    if b < a - LENGTH_EPS {
        return Err(SpineError::Prism("an oblique trapezoid (no common span)"));
    }
    let mut pieces = Vec::new();
    if b - a >= LENGTH_EPS {
        pieces.push(PlanPiece::Box(Vec2::new(a, y0), Vec2::new(b, y1)));
    }
    pieces.extend(side_triangle(y0, y1, xl0, xl1, a));
    pieces.extend(side_triangle(y0, y1, xr0, xr1, b));
    Ok((p0, yaw, pieces))
}

/// `_to_plan`: a point of the frame at `origin`, turned `yaw_deg`, in plan.
fn to_plan(origin: Vec2, yaw_deg: f64, p: Vec2) -> Vec2 {
    let a = radians(yaw_deg);
    let (c, s) = (a.cos(), a.sin());
    Vec2::new(origin.x + p.x * c - p.y * s, origin.y + p.x * s + p.y * c)
}

/// The rows of a prism's pieces, `z0..z1` (`_framed_rows`, `_wedge`).
pub fn prism_solids(origin: Vec2, yaw: f64, pieces: &[PlanPiece], z0: f64, z1: f64) -> Vec<PartSolid> {
    let zc = (z0 + z1) / 2.0;
    pieces
        .iter()
        .map(|piece| match *piece {
            PlanPiece::Box(lo, hi) => {
                let c = to_plan(origin, yaw, Vec2::new((lo.x + hi.x) / 2.0, (lo.y + hi.y) / 2.0));
                PartSolid {
                    shape: Shape::Box,
                    centre: c.at_z(zc),
                    size: Vec3::new(hi.x - lo.x, hi.y - lo.y, z1 - z0),
                    angles: [yaw, 0.0, 0.0],
                }
            }
            PlanPiece::Tri(c, a, b) => {
                let (corner, a_end, b_end) = (
                    to_plan(origin, yaw, c),
                    to_plan(origin, yaw, a),
                    to_plan(origin, yaw, b),
                );
                let (mut u_leg, mut v_leg) = (a_end, b_end);
                let (mut u, mut v) = (unit2(corner - u_leg), unit2(v_leg - corner));
                if u.x * v.y - u.y * v.x < 0.0 {
                    (u_leg, v_leg) = (b_end, a_end);
                    (u, v) = (unit2(corner - u_leg), unit2(v_leg - corner));
                }
                let (sz, sy) = (dist(corner, u_leg), dist(corner, v_leg));
                let cx = corner.x - sz / 2.0 * u.x + sy / 2.0 * v.x;
                let cy = corner.y - sz / 2.0 * u.y + sy / 2.0 * v.y;
                PartSolid {
                    shape: Shape::Wedge,
                    centre: Vec3::new(cx, cy, zc),
                    size: Vec3::new(z1 - z0, sy, sz),
                    angles: [degrees(u.y.atan2(u.x)), WEDGE_PITCH_DEG, 0.0],
                }
            }
        })
        .collect()
}

/// The `hub` keep-out: a plumb cylinder of radius `HUB_CLEAR` about `root` from `z0` to `z1`, grown by nothing.
pub fn hub_keep_out(owner: &NodeId, root: Vec2, z0: f64, z1: f64) -> Result<KeepOut> {
    let (frame, length) = Frame::from_member(root.at_z(z0), root.at_z(z1))?;
    let raw = Solid::Cylinder(Cylinder::new(frame, length, RoofDims::HUB_CLEAR)?);
    let name = row(HUB)
        .ok_or_else(|| crate::error::RoofError::Name(format!("no keep-out class {HUB:?}")))?
        .clearance;
    Ok(KeepOut::inflated(
        owner.clone(),
        class(HUB)?,
        &raw,
        Clearance::new(name, 0.0)?,
    )?)
}

/// The crown over the spines of `curves` (seat order), its element `id`.
pub fn crown(
    id: &NodeId,
    curves: &[SpineCurve],
    shell: &ShellData,
    rules: &SpineRules,
) -> Result<ElementOut<CrownFacts>> {
    let spines = curves
        .iter()
        .map(|c| layout(c, shell.root, RoofDims::SPINE_CLAD, rules))
        .collect::<Result<Vec<_>>>()?;
    let sp0 = spines.first().ok_or(SpineError::NoCurves)?;
    let root = shell.root;
    let bearing = (-sp0.frame.u.y).atan2(-sp0.frame.u.x);
    let z1 = shell.height(root)?;
    let z0 = spines
        .iter()
        .map(|sp| sp.centre(sp.t_end) - sp.section.hh)
        .fold(f64::INFINITY, f64::min)
        - HUB_DROP;
    let mut o = Out::new(id)?;
    let m = o.model(model::CROWN)?;
    let src = numbered_id(source::SPINE_CROWN, source::ONLY);
    let hexagon = hub_corners(root, bearing);
    let half = HUB_FACES / 2;
    let mut second = hexagon[half..].to_vec();
    second.push(hexagon[0]);
    for quad in [&hexagon[..=half], &second[..]] {
        let (origin, yaw, pieces) = prism_pieces(quad)?;
        for sol in prism_solids(origin, yaw, &pieces, z0, z1) {
            o.solid((END_BAY, SPINE_HUB), &src, &sol, Stuff::Steel, &m)?;
        }
    }
    let down = Vec3::new(0.0, 0.0, -1.0);
    o.cap(
        (END_BAY, SPINE_HUB_BOSS),
        &src,
        root.at_z(z0),
        down,
        (HUB_BOSS_D, HUB_BOSS_H),
        Stuff::Steel,
        &m,
    )?;
    let medallion = root.at_z(z0 - HUB_BOSS_H);
    let size = (HUB_MEDALLION_D, HUB_MEDALLION_H);
    o.cap(
        (END_BAY, SPINE_HUB_MEDALLION),
        &src,
        medallion,
        down,
        size,
        Stuff::Brass,
        &m,
    )?;
    for k in 0..HUB_BOLTS {
        let a = bearing + 2.0 * PI * k as f64 / HUB_BOLTS as f64;
        let base = Vec3::new(root.x + HUB_BOLT_R * a.cos(), root.y + HUB_BOLT_R * a.sin(), z0);
        let size = (RoofDims::BOLT_CAP_D, RoofDims::BOLT_CAP_H);
        o.cap((END_BAY, SPINE_HUB_BOLT_CAP), &src, base, down, size, Stuff::Brass, &m)?;
    }
    let (rows, pieces) = o.finish();
    let keep_outs = vec![hub_keep_out(id, root, z0 - HUB_BOSS_H - HUB_MEDALLION_H, z1)?];
    Ok(ElementOut {
        rows,
        keep_outs,
        facts: CrownFacts {
            hexagon,
            z0,
            z1,
            pieces,
        },
        layout: (),
    })
}
