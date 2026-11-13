//! The ground level's checks: [`intrusions`] (no row enters a study solid but the plinth's, which the band replaces, or
//! GUST's junction prism's inside, which the lowering leaves hollow, or with the move's junction on replaces by its
//! glazing) and [`walk`] (a walk reaches its end over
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
use crate::Result;
use crate::game::GameOut;
use crate::game::junction::{GLAZING, Switch};
use crate::lower::limits::{COINCIDENT, PANEL_DEPTH};
use crate::lower::opening::{self, Door, Opening, glass_side};
use crate::lower::place::Placement;
use crate::lower::row::PartRow;
use crate::names::{Builder, ElementId, Helper, Mat};
use crate::study::{PieceTag, Prim, Tower};

/// GUST's junction storey's warm prism (html line 836): its foot one stud over block 2 and its head the junction's
/// (`JT`).
const JUNCTION_FOOT: f64 = 2001.0;
const JUNCTION_HEAD: f64 = 2092.0;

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

/// Whether a primitive is one of the plinth's prisms (`collar`, html line 483: stone from the street to 12), which the
/// ground level's band replaces: the lowering reports it replaced and lowers no rows for it.
pub fn is_plinth(prim: &Prim) -> bool {
    matches!(prim, Prim::Prism { mat: Mat::Stone, tag, y0, y1, .. }
        if tag.helper == Helper::Collar && *y0 == 0.0 && *y1 == PLINTH_TOP)
}

/// Whether a primitive is GUST's junction storey prism (html line 836: warm, 2,001 to 2,092), which the lowering makes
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

/// A study piece as the lowering makes it, for the ground level to keep clear of: its tag, corners in plan space and
/// their bounds.
pub(crate) struct StudySolid {
    /// The piece.
    pub tag: PieceTag,
    /// Its corners.
    pub pts: Vec<Vec3>,
    /// Their low bound.
    pub lo: Vec3,
    /// Their high bound.
    pub hi: Vec3,
}

impl StudySolid {
    /// The piece with corners `pts`.
    fn new(tag: PieceTag, pts: Vec<Vec3>) -> Self {
        let (lo, hi) = bounds(&pts);
        Self { tag, pts, lo, hi }
    }
}

/// A prism's side faces, each as the lowering's panels behind it: a face a doorway crosses the panels round the
/// doorway ([`opening::cut`]).
fn sides(
    pb: &[[f64; 2]],
    pt: &[[f64; 2]],
    y: [f64; 2],
    place: &Placement,
    openings: &[Opening],
    tag: PieceTag,
) -> Result<Vec<Vec<Vec3>>> {
    let mut out = Vec::new();
    for i in 0..pb.len() {
        for piece in opening::cut(glass_side(pb, pt, y, i, place), openings, tag)? {
            out.push(panel(&piece));
        }
    }
    Ok(out)
}

/// Every study piece of `t` placed by `place`, as the lowering makes it: a box's cube; a glass prism (its faces are
/// panels round the doorways cut through them, the lift-stop portals' and `doors`, the lit rooms the game's) and GUST's
/// junction prism ([`is_junction_glow`]) as their side panels; another prism as its outlines at its foot and top; a ring segment's section at its two rows; a quad thickened behind it as
/// a panel, a glass quad as the panels round the doorways cut through it. The plinth's prisms are left out ([`is_plinth`]): the band replaces them.
/// With the move's junction on (`glazing`), GUST's junction prism is left out too: the junction's glazing replaces it
/// (`game::junction`), whose rows are game rows, not study solids.
pub(crate) fn study_solids(
    t: &Tower,
    place: &Placement,
    doors: &[Door],
    set: f64,
    glazing: Switch,
) -> Result<Vec<StudySolid>> {
    let openings = opening::openings(t, place, doors, set)?;
    let mut out = Vec::new();
    for (_, values) in t.boxes.iter() {
        for b in values {
            let pts = crate::lower::boxes::corners(&b.piece)
                .iter()
                .map(|p| place.point(*p))
                .collect();
            out.push(StudySolid::new(b.tag, pts));
        }
    }
    let replaced = |p: &Prim| is_plinth(p) || (glazing.is_on() && is_junction_glow(p));
    for prim in t.prims.iter().filter(|p| !replaced(p)) {
        let tag = prim.tag();
        match prim {
            Prim::Prism {
                pb, pt, y0, y1, glass, ..
            } if glass.is_some() || is_junction_glow(prim) => {
                let cut: &[Opening] = if glass.is_some() { &openings } else { &[] };
                out.extend(
                    sides(pb, pt, [*y0, *y1], place, cut, tag)?
                        .into_iter()
                        .map(|q| StudySolid::new(tag, q)),
                );
            }
            Prim::Prism { pb, pt, y0, y1, .. } => {
                let pts = pb
                    .iter()
                    .map(|p| place.point([p[0], *y0, p[1]]))
                    .chain(pt.iter().map(|p| place.point([p[0], *y1, p[1]])))
                    .collect();
                out.push(StudySolid::new(tag, pts));
            }
            Prim::RingSegment { corners, .. } => {
                out.push(StudySolid::new(tag, corners.iter().map(|p| place.point(*p)).collect()));
            }
            Prim::Quad { mat, p, .. } => match opening::glass_quad(*mat, p, place) {
                Some(q) => {
                    for piece in opening::cut(q, &openings, tag)? {
                        out.push(StudySolid::new(tag, panel(&piece)));
                    }
                }
                None => out.push(StudySolid::new(
                    tag,
                    panel(&p.iter().map(|c| place.point(*c)).collect::<Vec<_>>()),
                )),
            },
        }
    }
    Ok(out)
}

/// Every row of `out` entering a study solid of `t` (placed by `place`, [`study_solids`]) deeper than [`COINCIDENT`],
/// but the rows of the `skip` elements (the plinth's band, which is the study's plinth outside the glass, so it meets
/// what the plinth the study draws meets); the glass cut at `doors` too, standing `set` (`Kit.Detail.COPLANAR_SET`)
/// back from each cut. The move's junction is the run's (`game::junction::GLAZING`).
pub fn intrusions(
    out: &GameOut,
    t: &Tower,
    place: &Placement,
    skip: &[ElementId],
    doors: &[Door],
    set: f64,
) -> Result<Vec<StudyChange>> {
    intrusions_switched(out, t, place, skip, doors, set, GLAZING)
}

/// [`intrusions`] with the move's junction `glazing` given ([`study_solids`]).
pub fn intrusions_switched(
    out: &GameOut,
    t: &Tower,
    place: &Placement,
    skip: &[ElementId],
    doors: &[Door],
    set: f64,
    glazing: Switch,
) -> Result<Vec<StudyChange>> {
    let study = study_solids(t, place, doors, set, glazing)?;
    let mut hits = Vec::new();
    for (id, rows) in &out.rows {
        if skip.contains(id) {
            continue;
        }
        for row in rows {
            let pts = corners(&row.part);
            let (lo, hi) = bounds(&pts);
            let Ok(mine) = ConvexHull::from_points(&pts) else {
                continue;
            };
            for s in &study {
                let apart = (0..3).any(|k| {
                    let (a, b) = (
                        lo.to_array()[k].max(s.lo.to_array()[k]),
                        hi.to_array()[k].min(s.hi.to_array()[k]),
                    );
                    b - a <= COINCIDENT
                });
                if apart {
                    continue;
                }
                let Ok(theirs) = ConvexHull::from_points(&s.pts) else {
                    continue;
                };
                if let Ok(Some(o)) = geom::sat::overlap(mine.polyhedron(), theirs.polyhedron(), COINCIDENT) {
                    hits.push(StudyChange::Intrusion {
                        study: s.tag,
                        row: row.part.tag,
                        depth: o.depth,
                    });
                }
            }
        }
    }
    Ok(hits)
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
