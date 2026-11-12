//! `site.apron.<T>` (layer 3, package S7, Site Stage B): the plaza's stone inside a tower's footprint polygon less what
//! stands at grade (its parts: b6's `gradeParts` and the hall). The polygon is the hull the walks and face kerbs
//! follow and the plaza, exits and lawn stop at (`Footprint::hull_parts`), so the apron owns the bands between the
//! hull and the building and every point inside the hull is the tower's or the apron's. It reserves `paved`.
//!
//! - **Tiles.** One seed rect round the polygon in the tower's own axes (the bearing of the longest side of its
//!   largest part, so the cuts against the building run square), fitted by `poly::fit::clip_fit`'s deterministic
//!   bisection (ruling R1): first within the polygon (the outer half-plane of each side of the convex outline it was
//!   cut from, and the drum's outer line, each met flush), then clear of every owner by a joint. Each cut end lies
//!   within `D["hole_tol"]` ([`D_HOLE_TOL`]) of what it was cut against, and the bisection goes down to pieces that
//!   tolerance wide (so a staircase along a slanted side leaves no step deeper than it): the tolerance `site.no_holes`
//!   samples by, so the apron leaves no hole by construction.
//! - **Courses.** Stone slabs (`F:P:Stone`, the plaza's `PlazaSlabs` family) laid flush, the plaza's slab depth under
//!   the street's level, each closing the site from below (no joint opens between them to bed).
//! - Stage A's footprints have no band (the hull's parts are the parts), so the apron lays nothing and writes no row.

use geom::Vec2;
use geom::pymath::degrees;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::Rect;
use poly::fit::{clip_fit, fit_all};
use poly::polygon::{area, ccw};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;

use crate::consts::base::{D_HOLE_TOL, D_TILE_T};
use crate::error::SiteError;
use crate::facts::{FillFacts, Footprint, Surface};
use crate::fills::out::finish_keys;
use crate::fills::plaza::slab::{Rules, Slab, lay, polys, start};
use crate::names::ids;
use crate::names::kinds::{APRON, Layer};
use crate::names::rows::finish::{F_SLAB, LOCKED};
use crate::names::rows::{family, role};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::SiteView;

/// The finish the apron lays.
pub const FINISHES: [&str; 1] = [F_SLAB];
/// The apron's Meta placement: this, `_`, the tower's key.
pub const PLACEMENT: &str = "apron";

/// `seoul.site.apron.<key>` (`key` `names::ids::tower_key`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(APRON, key)
}

/// The tower's axes: the bearing, degrees, of the longest side of its largest part (0 when it has none).
fn bearing(fp: &Footprint) -> f64 {
    let Some(part) = fp.parts.iter().max_by(|a, b| area(a).total_cmp(&area(b))) else {
        return 0.0;
    };
    let n = part.len();
    (0..n)
        .map(|k| part[(k + 1) % n] - part[k])
        .max_by(|a, b| a.length().total_cmp(&b.length()))
        .map_or(0.0, |d| degrees(d.y.atan2(d.x)))
}

/// The rect in axes `yaw` (degrees) round the convex polygon `poly`.
fn seed(poly: &[Vec2], yaw: f64) -> Option<Rect> {
    let probe = Rect::new(Vec2::ZERO, 1.0, 1.0, yaw);
    let (u, v) = probe.axes();
    let span = |axis: Vec2| {
        poly.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), p| {
            let d = p.dot(axis);
            (lo.min(d), hi.max(d))
        })
    };
    let ((u0, u1), (v0, v1)) = (span(u), span(v));
    (u1 > u0 && v1 > v0).then(|| {
        Rect::new(
            u * ((u0 + u1) / 2.0) + v * ((v0 + v1) / 2.0),
            (u1 - u0) / 2.0,
            (v1 - v0) / 2.0,
            yaw,
        )
    })
}

/// The outer half-plane of each side of the convex CCW polygon `poly`, as a rect `reach` deep and long past the side's
/// ends, so together they cover everything within `reach` outside it.
fn outside(poly: &[Vec2], reach: f64) -> Vec<Vec<Vec2>> {
    let n = poly.len();
    (0..n)
        .filter_map(|k| {
            let (a, b) = (poly[k], poly[(k + 1) % n]);
            let len = (b - a).length();
            (len > 0.0).then(|| {
                let d = (b - a) * (1.0 / len);
                let out = Vec2::new(d.y, -d.x);
                let (a, b) = (a - d * reach, b + d * reach);
                ccw(&[a, b, b + out * reach, a + out * reach])
            })
        })
        .collect()
}

/// The apron of tower `fi` in the view (module doc).
pub fn tiles(s: &SiteView, rules: &Rules, fi: usize) -> Result<Vec<Slab>, SiteError> {
    let fp = s
        .facts
        .footprints
        .get(fi)
        .ok_or_else(|| SiteError::Name(format!("no footprint {fi}")))?;
    let yaw = bearing(fp);
    let owners: Vec<Vec<Vec2>> = s.owners().into_iter().map(|o| o.poly).collect();
    let owners = polys(&owners);
    // The least piece is the hole tolerance (module doc), not the paving's `min_piece`.
    let min_piece = D_HOLE_TOL;
    let Some(r) = seed(&fp.points, yaw) else {
        return Ok(Vec::new());
    };
    let mut walls = outside(&ccw(&fp.bound), 2.0 * (r.hu + r.hv));
    walls.push(ccw(&fp.drum_line));
    let inside = clip_fit(&r, &polys(&walls), 0.0, D_HOLE_TOL, min_piece);
    let out = fit_all(&inside, &owners, rules.paving.joint, D_HOLE_TOL, min_piece)
        .into_iter()
        .map(|rect| Slab {
            rect,
            z0: -D_TILE_T,
            z1: 0.0,
            finish: F_SLAB,
            family: family::PLAZA_SLABS,
            flags: LOCKED,
            surface: Some(Surface::Pave),
            base: true,
        })
        .collect();
    Ok(out)
}

/// The build of tower `t`, reading `reads` (`fills::primaries`).
pub fn build(t: TowerKey, reads: &[NodeId], inputs: &BuildInputs) -> BuildResult<FillFacts> {
    let key = ids::tower_key(t);
    let (s, rules, mut out) = start(APRON, key, reads, inputs)?;
    let fi = s
        .towers
        .iter()
        .position(|&x| x == t)
        .ok_or_else(|| SiteError::Name(format!("no footprint of {key}")))?;
    let slabs = tiles(&s, &rules, fi)?;
    if !slabs.is_empty() {
        lay(&mut out, role::PLAZA_PAVING, &format!("{PLACEMENT}_{key}"), &slabs)?;
    }
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(out.finish(FillFacts::default(), &swatches, &s.facts.district)?)
}

/// `seoul.site.apron.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let t = TowerKey::from_key(key).ok_or_else(|| SiteError::Name(format!("no tower keyed {key}")))?;
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    let r = reads.to_vec();
    element_node(ctx, APRON, key, inputs, move |i: &BuildInputs| build(t, &r, i))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn square(c: Vec2, h: f64) -> Vec<Vec2> {
        vec![
            Vec2::new(c.x - h, c.y - h),
            Vec2::new(c.x + h, c.y - h),
            Vec2::new(c.x + h, c.y + h),
            Vec2::new(c.x - h, c.y + h),
        ]
    }

    #[test]
    fn a_square_less_a_corner_square_tiles_flush_to_the_tolerance() {
        let hull = square(Vec2::ZERO, 10.0);
        let r = seed(&hull, 0.0).unwrap();
        assert_eq!((r.centre, r.hu, r.hv), (Vec2::ZERO, 10.0, 10.0));
        let walls = outside(&hull, 40.0);
        let inside = clip_fit(&r, &polys(&walls), 0.0, D_HOLE_TOL, 1.0);
        assert_eq!(inside, vec![r]);
        let corner = square(Vec2::new(5.0, 5.0), 5.0);
        let left = fit_all(&inside, &[corner.as_slice()], 0.0, D_HOLE_TOL, 1.0);
        let laid: f64 = left.iter().map(|q| 4.0 * q.hu * q.hv).sum();
        assert!((laid - 300.0).abs() < 1e-9, "{left:?}");
    }
}
