//! A kit tower's foundation raft as the Stage A footprint reads it (`seoul_towers_loft.kit_foundation_box`,
//! `seoul_towers_loft.py:661`, and `seoul_towers.raft_corners`, `seoul_towers.py:280`): on axes from the grade
//! outline's vertex mean toward the root, the grade outline's extent plus the tower's own archive raft's margin on the
//! three outer sides, and on the drum side the collar's line or `SET` short of the drum's outer line, whichever is
//! nearer. Each step keeps the Python's operation order. Plan studs; angles plan degrees.

use geom::Vec2;
use geom::pymath::{degrees, radians};
use seoul_core::archive::{Geometry, Object};
use seoul_core::consts::drum::{outer_line, py_max, py_min};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::frames::Frames;
use seoul_core::{Archive, pyround};
use seoul_towers::drum_line::wrap;
use seoul_towers::place::{FACADE_DIGITS, archive_centre};
use seoul_towers::towers::row;

use crate::error::SiteError;
use crate::primaries::footprint::outline_error;

/// `TOWERS`' column 5, each tower's own archive foundation raft, in `TOWERS`' order (A, B, C).
/// Python: `seoul_towers_values.py:70`.
pub const FOUNDATIONS: [&str; 3] = [
    "skyscrapers.tower_foundation.001",
    "skyscrapers.tower_foundation.002",
    "skyscrapers.tower_foundation.003",
];

/// Halves a size and a span.
const HALF: f64 = 2.0;
/// The raft's corners as half-size signs, in `raft_corners`' and `_raft_margins`' order.
const CORNER_SIGNS: [(f64, f64); 4] = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)];

/// A raft in plan: its centre, its plan size `(sx, sy)` along its own axes and its yaw (the depth isn't read).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Raft {
    /// The centre.
    pub centre: Vec2,
    /// The size along its own x and y.
    pub size: Vec2,
    /// The plan yaw, degrees.
    pub yaw: f64,
}

/// The archive objects a tower's raft reads: its own loft (`TOWERS`' column 4) and its own raft (column 5).
#[derive(Clone, Debug, PartialEq)]
pub struct RaftSources {
    /// The tower's own archive loft (`seoul_towers::towers::row(t).mass`).
    pub mass: Object,
    /// The tower's own archive raft ([`foundation_id`]).
    pub raft: Object,
}

impl RaftSources {
    /// The tower's two objects from the archive.
    pub fn from_archive(archive: &Archive, t: TowerKey) -> Result<Self, SiteError> {
        Ok(Self {
            mass: archive.object(row(t).mass)?.clone(),
            raft: archive.object(foundation_id(t))?.clone(),
        })
    }
}

/// The extent `(u0, u1, v0, v1)` of a polygon in a frame (`_extent`).
#[derive(Clone, Copy, Debug, PartialEq)]
struct Extent {
    u0: f64,
    u1: f64,
    v0: f64,
    v1: f64,
}

/// The archive raft id of `t` (`_row(key)[5]`).
#[must_use]
pub fn foundation_id(t: TowerKey) -> &'static str {
    match t {
        TowerKey::Needle => FOUNDATIONS[0],
        TowerKey::Gust => FOUNDATIONS[1],
        TowerKey::SkyGate => FOUNDATIONS[2],
    }
}

/// `_frame(yaw)`: the unit along `yaw` and its left normal.
fn frame(yaw: f64) -> (Vec2, Vec2) {
    let r = radians(yaw);
    (Vec2::new(r.cos(), r.sin()), Vec2::new(-r.sin(), r.cos()))
}

/// `_extent(poly, yaw, centre)`.
fn extent(poly: &[Vec2], yaw: f64, centre: Vec2) -> Result<Extent, SiteError> {
    let (d, n) = frame(yaw);
    let (mut u0, mut u1, mut v0, mut v1) = (f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY);
    for p in poly {
        let u = (p.x - centre.x) * d.x + (p.y - centre.y) * d.y;
        let v = (p.x - centre.x) * n.x + (p.y - centre.y) * n.y;
        (u0, u1, v0, v1) = (py_min(u0, u), py_max(u1, u), py_min(v0, v), py_max(v1, v));
    }
    if poly.is_empty() {
        return Err(outline_error("seoul_towers_loft._extent: an empty polygon"));
    }
    Ok(Extent { u0, u1, v0, v1 })
}

/// `_to_root(ctx, centre)`: the plan yaw from `centre` toward the root, in (-180, 180].
fn to_root(ctx: &Frames, centre: Vec2) -> f64 {
    wrap(degrees((ctx.root.y - centre.y).atan2(ctx.root.x - centre.x)))
}

/// The tower's own archive base (`record_base(ctx, key)`): its first ring's points rounded to `FACADE_DIGITS`
/// (`archive_rings`' `rings[0][1]`) and its centre (`archive_centre`).
fn own_base(ctx: &Frames, mass: &Object) -> Result<(Vec<Vec2>, Vec2), SiteError> {
    let Geometry::Loft { rings_m } = &mass.geometry else {
        return Err(outline_error(format!("seoul_towers_loft: {} isn't a loft", mass.id)));
    };
    let base_m = rings_m
        .first()
        .ok_or_else(|| outline_error(format!("seoul_towers_loft: {} has no rings", mass.id)))?;
    let ring = base_m
        .iter()
        .map(|p| {
            let q = ctx.xy(p[0], p[1]);
            Vec2::new(pyround(q.x, FACADE_DIGITS), pyround(q.y, FACADE_DIGITS))
        })
        .collect();
    let centre = archive_centre(ctx, base_m).map_err(outline_error)?;
    Ok((ring, centre))
}

/// The four corners of a box at `centre`, `size` along the frame `(d, n)`, in `_raft_margins`' order.
fn box_corners(centre: Vec2, size: Vec2, d: Vec2, n: Vec2) -> Vec<Vec2> {
    CORNER_SIGNS
        .iter()
        .map(|&(a, b)| {
            Vec2::new(
                centre.x + a * size.x / HALF * d.x + b * size.y / HALF * n.x,
                centre.y + a * size.x / HALF * d.y + b * size.y / HALF * n.y,
            )
        })
        .collect()
}

/// `_raft_margins(ctx, key, yaw)`: the own archive raft's margin past the own archive base on each side in the frame
/// at `yaw`, as `(+u, -u, +v, -v)`; `base` the own archive base's rounded ring.
fn raft_margins(ctx: &Frames, raft: &Object, base: &[Vec2], yaw: f64) -> Result<[f64; 4], SiteError> {
    let raft = ctx.plan_box(raft)?;
    let at = raft.centre.plan();
    let (d, n) = frame(raft.yaw);
    let corners = box_corners(at, Vec2::new(raft.size.x, raft.size.y), d, n);
    let r = extent(&corners, yaw, at)?;
    let a = extent(base, yaw, at)?;
    Ok([r.u1 - a.u1, a.u0 - r.u0, r.v1 - a.v1, a.v0 - r.v0])
}

/// `kit_foundation_box(ctx, key, base, collar)` (module doc): `base` the grade outline, `collar` the collar's, `set`
/// `seoul_towers_values.SET`.
pub fn kit_raft(
    ctx: &Frames,
    sources: &RaftSources,
    outlines: (&[Vec2], &[Vec2]),
    set: f64,
) -> Result<Raft, SiteError> {
    let (base, collar) = outlines;
    let origin = poly::polygon::vertex_mean(base).map_err(outline_error)?;
    let yaw = to_root(ctx, origin);
    let (own_ring, own_centre) = own_base(ctx, &sources.mass)?;
    let [_, mu_margin, pv_margin, mv_margin] = raft_margins(ctx, &sources.raft, &own_ring, to_root(ctx, own_centre))?;
    let e = extent(base, yaw, origin)?;
    let u1 = py_min(
        extent(collar, yaw, origin)?.u1,
        extent(&outer_line(ctx), yaw, origin)?.u0 - set,
    );
    let (u0, v0, v1) = (e.u0 - mu_margin, e.v0 - mv_margin, e.v1 + pv_margin);
    let (d, n) = frame(yaw);
    let (mu, mv) = ((u0 + u1) / HALF, (v0 + v1) / HALF);
    Ok(Raft {
        centre: Vec2::new(origin.x + mu * d.x + mv * n.x, origin.y + mu * d.y + mv * n.y),
        size: Vec2::new(u1 - u0, v1 - v0),
        yaw,
    })
}

/// `raft_corners(ctx, record)`: the raft's four plan corners.
#[must_use]
pub fn corners(raft: &Raft) -> Vec<Vec2> {
    let r = radians(raft.yaw);
    let (c, s) = (r.cos(), r.sin());
    let (x, y) = (raft.centre.x, raft.centre.y);
    CORNER_SIGNS
        .iter()
        .map(|&(a, b)| {
            let (u, v) = (a * raft.size.x / HALF, b * raft.size.y / HALF);
            Vec2::new(x + c * u - s * v, y + s * u + c * v)
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn corners_run_ccw_from_the_minus_minus_corner() {
        let raft = Raft {
            centre: Vec2::new(10.0, 20.0),
            size: Vec2::new(4.0, 2.0),
            yaw: 0.0,
        };
        assert_eq!(
            corners(&raft),
            vec![
                Vec2::new(8.0, 19.0),
                Vec2::new(12.0, 19.0),
                Vec2::new(12.0, 21.0),
                Vec2::new(8.0, 21.0)
            ]
        );
    }

    #[test]
    fn every_tower_has_its_raft() {
        assert_eq!(foundation_id(TowerKey::Gust), "skyscrapers.tower_foundation.002");
        assert_eq!(foundation_id(TowerKey::SkyGate), "skyscrapers.tower_foundation.003");
    }
}
