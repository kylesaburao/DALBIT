//! The ground level's checks: [`intrusions`] (no row enters a study solid but the plinth's, which the band replaces, or
//! GUST's junction prism's inside, which the lowering leaves hollow) and [`walk`] (a walk reaches its end over
//! continuous floors, and no edge it can reach drops unguarded); and the predicates that pick those two study prisms
//! ([`is_plinth`], [`is_junction_glow`]), for the lowering to replace them.

mod walk;

pub use walk::{RISER, STEP, WalkResult, walk, walks};

use geom::frame::{Frame, RowAngles};
use geom::solid::ConvexHull;
use geom::{Vec2, Vec3};
use seoul_core::rows::Shape;

use super::StudyChange;
use super::band::PLINTH_TOP;
use crate::game::GameOut;
use crate::lower::limits::{COINCIDENT, PANEL_DEPTH};
use crate::lower::place::Placement;
use crate::lower::row::PartRow;
use crate::names::{Builder, Helper, Mat};
use crate::study::{PieceTag, Prim, Tower};

/// GUST's junction storey's warm prism (html line 609): its foot one stud over block 2 and its head the junction's
/// (`JT`).
const JUNCTION_FOOT: f64 = 2001.0;
const JUNCTION_HEAD: f64 = 2092.0;

/// A unit cube's half side (the study's boxes are unit cubes under their matrix).
const UNIT_HALF: f64 = 0.5;
/// Half: a middle.
const HALF: f64 = 2.0;

/// The plan-space corners of a row (`seoul_core::rows::geometry::corners`): 8 for a box, 6 for a wedge (its right
/// angle on the `-v`, `-w` edge).
pub fn corners(part: &PartRow) -> Vec<Vec3> {
    let [yaw, pitch, roll] = part.angles;
    let f = Frame::from_row(part.centre, RowAngles { yaw, pitch, roll });
    let h = part.size * (1.0 / HALF);
    let mut local = Vec::new();
    for su in [-1.0, 1.0] {
        let wedge = part.shape == Shape::Wedge;
        let corners: &[[f64; 2]] = if wedge {
            &[[-1.0, -1.0], [1.0, -1.0], [-1.0, 1.0]]
        } else {
            &[[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
        };
        for [sv, sw] in corners {
            local.push(Vec3::new(su * h.x, sv * h.y, sw * h.z));
        }
    }
    local.into_iter().map(|p| f.point_to_world(p)).collect()
}

/// Whether a primitive is one of the plinth's prisms (`collar`, html line 455: stone from the street to 12), which the
/// ground level's band replaces: the lowering reports it replaced and lowers no rows for it.
pub fn is_plinth(prim: &Prim) -> bool {
    matches!(prim, Prim::Prism { mat: Mat::Stone, tag, y0, y1, .. }
        if tag.helper == Helper::Collar && *y0 == 0.0 && *y1 == PLINTH_TOP)
}

/// Whether a primitive is GUST's junction storey prism (html line 609: warm, 2,001 to 2,092), which the lowering makes
/// hollow: its side faces, the glow surface, each a panel behind its face, and no solid filling the storey, so the sky
/// stop's lift hall stands inside.
pub fn is_junction_glow(prim: &Prim) -> bool {
    matches!(prim, Prim::Prism { mat: Mat::Warm, tag, y0, y1, .. }
        if tag.builder == Builder::Gust && *y0 == JUNCTION_FOOT && *y1 == JUNCTION_HEAD)
}

/// A planar face's corners and the same thickened [`PANEL_DEPTH`] behind it (its winding's back), as the lowering's
/// panel.
fn panel(q: &[Vec3]) -> Vec<Vec3> {
    let n = (q[1] - q[0]).cross(q[2] - q[0]).normalise().unwrap_or(Vec3::ZERO);
    q.iter()
        .copied()
        .chain(q.iter().map(|c| *c - n * PANEL_DEPTH))
        .collect()
}

/// A study piece's corners in plan space: a box's cube, a prism's outlines at its foot and top, a ring segment's
/// section at its two rows, a quad thickened behind it as the lowering's panel.
fn study_solids(t: &Tower, prims: &[Prim], place: &Placement) -> Vec<(PieceTag, Vec<Vec3>)> {
    let mut out = Vec::new();
    for (_, values) in t.boxes.iter() {
        for b in values {
            let m = b.piece;
            let mut pts = Vec::new();
            for sx in [-UNIT_HALF, UNIT_HALF] {
                for sy in [-UNIT_HALF, UNIT_HALF] {
                    for sz in [-UNIT_HALF, UNIT_HALF] {
                        let p = [
                            m[0] * sx + m[4] * sy + m[8] * sz + m[12],
                            m[1] * sx + m[5] * sy + m[9] * sz + m[13],
                            m[2] * sx + m[6] * sy + m[10] * sz + m[14],
                        ];
                        pts.push(place.point(p));
                    }
                }
            }
            out.push((b.tag, pts));
        }
    }
    for prim in prims.iter().filter(|p| !is_plinth(p)) {
        if let (true, Prim::Prism { pb, pt, y0, y1, .. }) = (is_junction_glow(prim), prim) {
            let n = pb.len();
            for i in 0..n {
                let j = (i + 1) % n;
                let side = [
                    place.point([pb[i][0], *y0, pb[i][1]]),
                    place.point([pb[j][0], *y0, pb[j][1]]),
                    place.point([pt[j][0], *y1, pt[j][1]]),
                    place.point([pt[i][0], *y1, pt[i][1]]),
                ];
                out.push((prim.tag(), panel(&side)));
            }
            continue;
        }
        let pts = match prim {
            Prim::Prism { pb, pt, y0, y1, .. } => pb
                .iter()
                .map(|p| place.point([p[0], *y0, p[1]]))
                .chain(pt.iter().map(|p| place.point([p[0], *y1, p[1]])))
                .collect(),
            Prim::RingSegment { corners, .. } => corners.iter().map(|p| place.point(*p)).collect(),
            Prim::Quad { p, .. } => panel(&p.iter().map(|c| place.point(*c)).collect::<Vec<_>>()),
        };
        out.push((prim.tag(), pts));
    }
    out
}

/// The points' plan and height bounds.
fn bounds(pts: &[Vec3]) -> (Vec3, Vec3) {
    pts.iter().fold(
        (
            Vec3::new(f64::INFINITY, f64::INFINITY, f64::INFINITY),
            Vec3::new(f64::NEG_INFINITY, f64::NEG_INFINITY, f64::NEG_INFINITY),
        ),
        |(lo, hi), p| (lo.min(*p), hi.max(*p)),
    )
}

/// Every row of `out` entering a study solid of `t` (placed by `place`) deeper than [`COINCIDENT`]: the plinth's prisms
/// left out ([`is_plinth`]) and GUST's junction prism taken as its side panels ([`is_junction_glow`]).
pub fn intrusions(out: &GameOut, t: &Tower, place: &Placement) -> Vec<StudyChange> {
    let study: Vec<(PieceTag, (Vec3, Vec3), Vec<Vec3>)> = study_solids(t, &t.prims, place)
        .into_iter()
        .map(|(tag, pts)| (tag, bounds(&pts), pts))
        .collect();
    let mut hits = Vec::new();
    for rows in out.rows.values() {
        for row in rows {
            let pts = corners(&row.part);
            let (lo, hi) = bounds(&pts);
            let Ok(mine) = ConvexHull::from_points(&pts) else {
                continue;
            };
            for (tag, (slo, shi), spts) in &study {
                let apart = (0..3).any(|k| {
                    let (a, b) = (
                        lo.to_array()[k].max(slo.to_array()[k]),
                        hi.to_array()[k].min(shi.to_array()[k]),
                    );
                    b - a <= COINCIDENT
                });
                if apart {
                    continue;
                }
                let Ok(theirs) = ConvexHull::from_points(spts) else {
                    continue;
                };
                if let Ok(Some(o)) = geom::sat::overlap(mine.polyhedron(), theirs.polyhedron(), COINCIDENT) {
                    hits.push(StudyChange::Intrusion {
                        study: *tag,
                        row: row.part.tag,
                        depth: o.depth,
                    });
                }
            }
        }
    }
    hits
}

/// The distance from `p` to the convex plan polygon `poly` (0 inside).
pub fn distance(p: Vec2, poly: &[Vec2]) -> f64 {
    let n = poly.len();
    if n == 0 {
        return f64::INFINITY;
    }
    let mut inside = n >= 3;
    let mut best = f64::INFINITY;
    let sign = super::geo::area_sign(poly);
    for i in 0..n {
        let (a, b) = (poly[i], poly[(i + 1) % n]);
        let ab = b - a;
        if ab.cross(p - a) * sign < 0.0 {
            inside = false;
        }
        let len2 = ab.dot(ab);
        let t = if len2 > 0.0 {
            ((p - a).dot(ab) / len2).clamp(0.0, 1.0)
        } else {
            0.0
        };
        best = best.min((a + ab * t - p).length());
    }
    if inside { 0.0 } else { best }
}
