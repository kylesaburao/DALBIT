//! A seat's tower edge chain (design decision 2, replacing `seoul_roof_slot.slot_edge`'s sampled rays): the side
//! facing the stage, between the face's end rays, of the seat lines offset by SLOT_W and the members' keep-offs offset
//! by BEAM_GAP ([`super::offset`]: arcs as circumscribed chords, so no chord comes nearer than the gap), found exactly
//! ([`super::envelope`]); each vertex tagged with what made it; then `unfolded` for the TOWER_EDGE_W members along
//! it (`seoul_roof.py:499`, kept as the Python's rule). [`clear`] holds decision 2's guarantee: every chord stands at
//! least the gap less the lattice step off what it keeps out of.

use geom::Vec2;
use geom::lattice::MILLI;
use geom::pymath::dist;
use poly::locate::{point_in_polygon, point_segment_distance, segments_meet};
use seoul_core::consts::RoofDims;
use seoul_core::consts::seat::SLOT_W;
use seoul_core::facts::shell::{ChainSource, ChainVertex};
use seoul_roofshell::consts::EPS;
use seoul_roofshell::plane::unit2;
use seoul_roofshell::turn::ccw_from;

use crate::primaries::envelope::{ChainPoint, Tagged, chain, near_side};
use crate::primaries::error::{PrimaryError, Result};
use crate::primaries::keepoff::KeepOffs;
use crate::primaries::offset::{Follows, Offset};
use crate::primaries::plan::convex_ccw;
use crate::primaries::slot::SlotLines;

/// The rows' lattice step (`geom::lattice`, a thousandth): the most a written point moves.
// MILLI is a small power of ten, exact as f64.
#[allow(clippy::cast_precision_loss)]
pub const LATTICE_STEP: f64 = 1.0 / MILLI as f64;

/// What a boundary segment belongs to: band outline `l` or band member `m`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Shape {
    Outline(usize),
    Member(usize),
}

/// The side or corner index a segment follows.
fn index(f: Follows) -> usize {
    match f {
        Follows::Side(k) | Follows::Corner(k) => k,
    }
}

/// A chain point's source: its shape's when the stretches either side are that shape's, else a bridge.
fn source(c: &ChainPoint<(Shape, Follows)>) -> ChainSource {
    let tags: Vec<(Shape, Follows)> = [c.after, c.before].into_iter().flatten().collect();
    let Some(&(shape, follows)) = tags.first() else {
        return ChainSource::Bridge;
    };
    if tags.iter().any(|(s, _)| *s != shape) {
        return ChainSource::Bridge;
    }
    match shape {
        Shape::Outline(l) => ChainSource::Outline {
            r#loop: l,
            edge: index(follows),
        },
        Shape::Member(m) => ChainSource::MemberArc { member: m },
    }
}

/// `_band_fold(chain, w)`: the first chord whose mitred quad `w` in from the chain (the stage on its left) isn't
/// convex.
fn band_fold(chain: &[Vec2], w: f64) -> Result<Option<usize>> {
    let n = chain.len() - 1;
    let mut normals = Vec::with_capacity(n);
    for j in 0..n {
        let d = unit2(chain[j + 1] - chain[j], "_band_fold")?;
        normals.push(Vec2::new(-d.y, d.x));
    }
    let mut inner = Vec::with_capacity(n + 1);
    for j in 0..=n {
        let m = if j == 0 || j == n {
            normals[if j == 0 { 0 } else { n - 1 }]
        } else {
            let (a, b) = (normals[j - 1], normals[j]);
            let k = 1.0 + a.x * b.x + a.y * b.y;
            Vec2::new((a.x + b.x) / k, (a.y + b.y) / k)
        };
        inner.push(Vec2::new(chain[j].x + m.x * w, chain[j].y + m.y * w));
    }
    Ok((0..n).find(|&j| !convex_ccw(&[chain[j], chain[j + 1], inner[j + 1], inner[j]])))
}

/// `_turn_and_bulge(chain, j)`: interior vertex j's turn (positive toward the stage) and how far it stands off the
/// chord between its neighbours.
fn turn_and_bulge(chain: &[Vec2], j: usize) -> (f64, f64) {
    let (a, v, b) = (chain[j - 1], chain[j], chain[j + 1]);
    let turn = (v.x - a.x) * (b.y - v.y) - (v.y - a.y) * (b.x - v.x);
    let span = dist(a, b);
    let bulge = if span > EPS {
        ((b.x - a.x) * (v.y - a.y) - (b.y - a.y) * (v.x - a.x)).abs() / span
    } else {
        0.0
    };
    (turn, bulge)
}

/// `unfolded(chain, w)`: interior vertices left out until every member band `w` in from the chain is convex chord by
/// chord (a vertex within `RoofDims::FIT_TOL` of its predecessor first, then at a folding chord its end vertex turning toward the
/// stage that stands least off its neighbours' chord); the ends stay.
pub fn unfolded(chain: &[ChainVertex], w: f64) -> Result<Vec<ChainVertex>> {
    let (Some(first), Some(last)) = (chain.first(), chain.last()) else {
        return Ok(Vec::new());
    };
    let mut pts = vec![first.clone()];
    for v in &chain[1..chain.len() - 1] {
        if pts.last().is_some_and(|p| dist(p.p, v.p) > RoofDims::FIT_TOL) {
            pts.push(v.clone());
        }
    }
    if pts.len() > 1 && pts.last().is_some_and(|p| dist(p.p, last.p) <= RoofDims::FIT_TOL) {
        pts.pop();
    }
    pts.push(last.clone());
    while pts.len() > 2 {
        let plan: Vec<Vec2> = pts.iter().map(|v| v.p).collect();
        let Some(j) = band_fold(&plan, w)? else {
            break;
        };
        let mut best: Option<(f64, usize)> = None;
        for k in [j, j + 1] {
            if k == 0 || k >= plan.len() - 1 {
                continue;
            }
            let (turn, bulge) = turn_and_bulge(&plan, k);
            if turn > 0.0 && best.is_none_or(|(b, _)| bulge < b) {
                best = Some((bulge, k));
            }
        }
        let (_, k) = best.ok_or(PrimaryError::Fold(plan[j]))?;
        pts.remove(k);
    }
    Ok(pts)
}

/// The least distance from segment `a`-`b` to the polygon: 0 when it meets or enters it.
fn chord_off(a: Vec2, b: Vec2, poly: &[Vec2]) -> f64 {
    if point_in_polygon(poly, a) || point_in_polygon(poly, b) {
        return 0.0;
    }
    let mut best = f64::INFINITY;
    for (c, d) in poly::polygon::sides(poly) {
        if segments_meet(a, b, c, d) {
            return 0.0;
        }
        best = best
            .min(point_segment_distance(a, c, d))
            .min(point_segment_distance(b, c, d))
            .min(point_segment_distance(c, a, b))
            .min(point_segment_distance(d, a, b));
    }
    best
}

/// Decision 2's guarantee: every chord stands at least SLOT_W less [`LATTICE_STEP`] off each seat line and BEAM_GAP
/// less it off each member's keep-off.
pub fn clear(chain: &[ChainVertex], lines: &SlotLines, offs: &KeepOffs) -> Result<()> {
    let keeps = lines
        .outlines
        .iter()
        .map(|p| (p, SLOT_W))
        .chain(offs.polygons.iter().map(|p| (p, RoofDims::BEAM_GAP)));
    for (poly, gap) in keeps {
        let least = gap - LATTICE_STEP;
        for (chord, w) in chain.windows(2).enumerate() {
            let distance = chord_off(w[0].p, w[1].p, poly);
            if distance < least {
                return Err(PrimaryError::ChainClear { chord, distance, least });
            }
        }
    }
    Ok(())
}

/// The tower edge chain between the rays at `a_right` and `a_left`, from the right ray's end.
pub fn tower_edge(
    root: Vec2,
    a_right: f64,
    a_left: f64,
    lines: &SlotLines,
    offs: &KeepOffs,
) -> Result<Vec<ChainVertex>> {
    let mut segs = Vec::new();
    let shapes = lines
        .outlines
        .iter()
        .enumerate()
        .map(|(l, p)| (Shape::Outline(l), p, SLOT_W))
        .chain(
            offs.polygons
                .iter()
                .enumerate()
                .map(|(m, p)| (Shape::Member(m), p, RoofDims::BEAM_GAP)),
        );
    for (shape, poly, gap) in shapes {
        for s in Offset::new(poly, gap)?.boundary()? {
            segs.push(Tagged {
                a: s.a,
                b: s.b,
                tag: (shape, s.follows),
            });
        }
    }
    let near = near_side(root, &segs, a_right, ccw_from(a_right, a_left))?;
    let raw: Vec<ChainVertex> = chain(&near)
        .iter()
        .map(|c| ChainVertex {
            p: c.p,
            source: source(c),
        })
        .collect();
    let edge = unfolded(&raw, RoofDims::TOWER_EDGE_W)?;
    clear(&edge, lines, offs)?;
    Ok(edge)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn v(x: f64, y: f64) -> ChainVertex {
        ChainVertex {
            p: Vec2::new(x, y),
            source: ChainSource::Bridge,
        }
    }

    #[test]
    fn unfolded_drops_a_vertex_bulging_toward_the_tower() {
        // The stage lies on the chain's left (+y). A sharp notch toward the tower at x = 5 folds the band 3 deep, so
        // its bottom (turning toward the stage) goes; a near-duplicate point goes first.
        let chain = [
            v(0.0, 0.0),
            v(4.0, 0.0),
            v(5.0, -2.0),
            v(6.0, 0.0),
            v(6.0005, 0.0),
            v(10.0, 0.0),
        ];
        let got: Vec<Vec2> = unfolded(&chain, 3.0).unwrap().iter().map(|x| x.p).collect();
        assert!(got.iter().all(|p| p.y == 0.0), "{got:?}");
        assert_eq!(got.first(), Some(&Vec2::new(0.0, 0.0)));
        assert_eq!(got.last(), Some(&Vec2::new(10.0, 0.0)));
    }
}
