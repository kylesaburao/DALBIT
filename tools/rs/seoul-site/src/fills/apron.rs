//! `site.apron.<T>` (layer 3, package S7, Site Stage B): the plaza's stone inside a tower's footprint polygon less what
//! stands at grade (its parts: b6's `gradeParts` and the hall). The polygon is the hull the walks and face kerbs
//! follow and the plaza, exits and lawn stop at (`Footprint::hull_parts`), so the apron owns the bands between the
//! hull and the building and every point inside the hull is the tower's or the apron's. It reserves `paved`.
//!
//! - **Pieces.** The polygon (the convex outline it was cut from, less the drum's outer line) less every owner
//!   grown by a joint (mitred), cut exactly in the tower's own axes (the bearing of the longest side of its largest
//!   part, so the cuts against the building run square) by [`sweep`]: rects, and one flat right wedge
//!   ([`Out::wedge`](crate::fills::out::Out::wedge)) under each slanted side. Every point inside the hull is the
//!   tower's or the apron's, with no tolerance and no bisection; pieces under the page's step are dropped.
//! - **Courses.** Stone slabs (`F:P:Stone`, the plaza's `PlazaSlabs` family) laid flush, the plaza's slab depth under
//!   the street's level (no joint opens between them to bed); each rect closes the site from below.
//! - Stage A's footprints have no band (the hull's parts are the parts), so the apron lays nothing and writes no row.

pub mod sweep;

use geom::Vec2;
use geom::lattice::MILLI;
use geom::pymath::degrees;
use graph::{BuildInputs, Node, NodeId, SourceId};
use poly::eps::MITRE_LIMIT;
use poly::offset::offset_convex;
use poly::polygon::{area, ccw};
use poly::{Box2, Rect};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishSet;

use crate::consts::base::D_TILE_T;
use crate::error::SiteError;
use crate::facts::{FillFacts, Footprint, Surface};
use crate::fills::out::{Course, finish_keys};
use crate::fills::plaza::slab::{Slab, lay, start};
use crate::names::ids;
use crate::names::kinds::{APRON, Layer};
use crate::names::rows::finish::{F_SLAB, LOCKED};
use crate::names::rows::{family, role};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::SiteView;
use sweep::Piece;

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

/// `p` turned by `deg` about the origin.
fn turn(p: Vec2, deg: f64) -> Vec2 {
    let (sn, cs) = deg.to_radians().sin_cos();
    Vec2::new(p.x * cs - p.y * sn, p.x * sn + p.y * cs)
}

/// The page's step: a piece narrower than this writes no size.
fn page_step() -> f64 {
    // MILLI is a small power of ten, exact as f64.
    #[allow(clippy::cast_precision_loss)]
    let milli = MILLI as f64;
    1.0 / milli
}

/// What the apron of tower `fi` lays, in plan (module doc): its rects and its wedges' triangles.
pub fn pieces(s: &SiteView, joint: f64, fi: usize) -> Result<(Vec<Rect>, Vec<[Vec2; 3]>), SiteError> {
    let fp = s
        .facts
        .footprints
        .get(fi)
        .ok_or_else(|| SiteError::Name(format!("no footprint {fi}")))?;
    let yaw = bearing(fp);
    let local = |poly: &[Vec2]| -> Vec<Vec2> { poly.iter().map(|&p| turn(p, -yaw)).collect() };
    let bound = ccw(&fp.bound);
    let near = Box2::from_points(&bound);
    let mut holes = vec![local(&ccw(&fp.drum_line))];
    for o in s.owners() {
        let grown = offset_convex(&o.poly, joint, MITRE_LIMIT).map_err(SiteError::Poly)?;
        if near.zip(Box2::from_points(&grown)).is_some_and(|(a, b)| a.meets(&b)) {
            holes.push(local(&grown));
        }
    }
    let step = page_step();
    let (mut rects, mut tris) = (Vec::new(), Vec::new());
    for piece in sweep::pieces(&local(&bound), &holes) {
        match piece {
            Piece::Rect { u0, u1, v0, v1 } if u1 - u0 >= step && v1 - v0 >= step => {
                let centre = turn(Vec2::new((u0 + u1) / 2.0, (v0 + v1) / 2.0), yaw);
                rects.push(Rect::new(centre, (u1 - u0) / 2.0, (v1 - v0) / 2.0, yaw));
            }
            Piece::Tri([c, a, b]) if (a - c).length() >= step && (b - c).length() >= step => {
                tris.push([turn(c, yaw), turn(a, yaw), turn(b, yaw)]);
            }
            _ => {}
        }
    }
    Ok((rects, tris))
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
    let (rects, tris) = pieces(&s, rules.paving.joint, fi)?;
    let slab = |rect| Slab {
        rect,
        z0: -D_TILE_T,
        z1: 0.0,
        finish: F_SLAB,
        family: family::PLAZA_SLABS,
        flags: LOCKED,
        surface: Some(Surface::Pave),
        base: true,
    };
    if !(rects.is_empty() && tris.is_empty()) {
        let placement = format!("{PLACEMENT}_{key}");
        let slabs: Vec<Slab> = rects.into_iter().map(slab).collect();
        lay(&mut out, role::PLAZA_PAVING, &placement, &slabs)?;
        let meta = out.house_meta(role::PLAZA_PAVING, &placement)?;
        let course = Course::new(-D_TILE_T, 0.0, F_SLAB, family::PLAZA_SLABS, meta)
            .flags(LOCKED)
            .surface(Surface::Pave);
        for t in tris {
            out.wedge(t, &course)?;
        }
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

    #[test]
    fn a_turn_and_its_reverse_are_the_identity_and_a_quarter_turn_is_square() {
        let p = Vec2::new(3.0, -2.0);
        let back = turn(turn(p, 29.072), -29.072);
        assert!((back - p).length() < 1e-12);
        assert!((turn(p, 90.0) - Vec2::new(2.0, 3.0)).length() < 1e-12);
        assert!(page_step() > 0.0 && page_step() < 1.0);
    }
}
