//! The doorways the lowering cuts through the study's glass (brief 64 item 6(a), the director's ruling): a SKY GATE sky
//! terrace's lift stop draws its portal (html line 1076, [`LIFT_STOP_PORTAL`]) on its leg's inner face in front of the
//! face's glass, and the game's stop stands behind that glass (`game::ground::legs`), so the walk from the terrace to
//! the lift passes through the glass where the portal stands. The other doorways have no portal: their doors come from
//! the ground level ([`Door`]: SKY GATE's two park stops', their lift lobbies' mouths, and each tower's street entrance
//! through its hall's glass). The glass is a glass prism's side faces and the loose glass quads (the hall's glass,
//! `collarGlass`, [`GLASS_KEYS`]). Each portal or door is an [`Opening`]: its
//! rectangle on the plane of the glass face nearest behind it ([`openings`]); every glass face on that plane loses the
//! rectangle and keeps the rest of itself as up to four panels round it ([`cut`]), each standing a set
//! (`Kit.Detail.COPLANAR_SET`) back from the rectangle's edge, so the glass yields at the cut to the floor, soffit or
//! frame the doorway's edge lies in ("No z-fighting"), as the lowering's set-back has glass yield (`lower::set_back`).
//! The lowering cuts the glass panels and the ground level's study solids the same way, so the check sees the glass the
//! player meets.

use geom::Vec3;

use crate::lower::boxes::{solid, study_boxes};
use crate::lower::error::{LowerError, Result};
use crate::lower::limits::{COINCIDENT, EPS};
use crate::lower::place::Placement;
use crate::names::Builder;
use crate::study::gate::LIFT_STOP_PORTAL;
use crate::study::prism::GLASS_KEYS;
use crate::study::{PieceTag, Prim, Tower};

/// A half.
const HALF: f64 = 0.5;
/// A rectangle's corners in a quad's order: the start's foot, the end's foot, the end's head, the start's head.
const QUAD_CORNERS: usize = 4;
/// Why a glass face a doorway crosses can't be cut.
const NOT_UPRIGHT: &str = "a glass face a doorway crosses isn't a rectangle along the doorway's axes";

/// One doorway: the rectangle a portal covers on the plane of the glass behind it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Opening {
    /// The portal it is, or none for a stop's door.
    pub source: Option<PieceTag>,
    /// The rectangle's centre, on the glass's plane.
    pub centre: Vec3,
    /// Its two axes on the plane, the portal's other than its thinnest (unit).
    pub axes: [Vec3; 2],
    /// Its half sizes along them.
    pub half: [f64; 2],
    /// The plane's normal (unit).
    pub normal: Vec3,
    /// How far the glass round it stands back from its edges (`Kit.Detail.COPLANAR_SET`).
    pub set: f64,
}

/// A glass prism's side face `i` placed by `place`, as a quad (the start's foot, the end's foot, the end's head, the
/// start's head), the lowering's order.
pub fn glass_side(pb: &[[f64; 2]], pt: &[[f64; 2]], y: [f64; 2], i: usize, place: &Placement) -> [Vec3; QUAD_CORNERS] {
    let j = (i + 1) % pb.len();
    [
        place.point([pb[i][0], y[0], pb[i][1]]),
        place.point([pb[j][0], y[0], pb[j][1]]),
        place.point([pt[j][0], y[1], pt[j][1]]),
        place.point([pt[i][0], y[1], pt[i][1]]),
    ]
}

/// A quad's unit normal (its winding's front), or `None` for a quad with no area.
fn normal(q: &[Vec3; QUAD_CORNERS]) -> Option<Vec3> {
    (q[1] - q[0]).cross(q[3] - q[0]).normalise().ok()
}

/// Whether `p`, on the quad's plane, lies within the quad's parallelogram from its start's foot.
fn within(q: &[Vec3; QUAD_CORNERS], p: Vec3) -> bool {
    let (e1, e2) = (q[1] - q[0], q[3] - q[0]);
    let (s, t) = ((p - q[0]).dot(e1) / e1.dot(e1), (p - q[0]).dot(e2) / e2.dot(e2));
    (0.0..=1.0).contains(&s) && (0.0..=1.0).contains(&t)
}

/// Every glass side face of the tower's prisms and every loose glass quad ([`glass_quad`]), placed.
fn glass_faces(t: &Tower, place: &Placement) -> Vec<[Vec3; QUAD_CORNERS]> {
    let mut out = Vec::new();
    for prim in &t.prims {
        match prim {
            Prim::Prism {
                pb,
                pt,
                y0,
                y1,
                glass: Some(_),
                ..
            } => out.extend((0..pb.len()).map(|i| glass_side(pb, pt, [*y0, *y1], i, place))),
            Prim::Quad { mat, p, .. } => out.extend(glass_quad(*mat, p, place)),
            _ => {}
        }
    }
    out
}

/// A loose quad of glass ([`GLASS_KEYS`], the hall's glass) placed, its corners in its draw's order (the start's foot,
/// the end's foot, the end's head, the start's head, as `collarGlass` draws it); `None` for any other quad.
pub fn glass_quad(
    mat: crate::names::Mat,
    p: &[[f64; 3]; QUAD_CORNERS],
    place: &Placement,
) -> Option<[Vec3; QUAD_CORNERS]> {
    GLASS_KEYS.contains(&mat).then(|| p.map(|c| place.point(c)))
}

/// A doorway before it is put on the glass: a rectangle (its centre, its two axes and half sizes along them) and the
/// direction it faces out of.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Door {
    /// Its centre.
    pub centre: Vec3,
    /// Its two axes (unit).
    pub axes: [Vec3; 2],
    /// Its half sizes along them.
    pub half: [f64; 2],
    /// The direction it faces out of (unit), square to its axes.
    pub out: Vec3,
}

/// A lift-stop portal's door: its rectangle across its thinnest axis.
fn portal_door(s: &crate::lower::solid::Solid) -> Door {
    let thin = (0..s.size.len())
        .min_by(|&a, &c| s.size[a].total_cmp(&s.size[c]))
        .unwrap_or(0);
    let [a0, a1] = [(thin + 1) % s.size.len(), (thin + 2) % s.size.len()];
    Door {
        centre: s.centre,
        axes: [s.axes[a0], s.axes[a1]],
        half: [s.size[a0] * HALF, s.size[a1] * HALF],
        out: s.axes[thin],
    }
}

/// `door` moved onto the plane of the glass face nearest behind it (parallel to it, the door on its front, the door's
/// centre over it), the glass round it standing `set` back, or `None` with no glass behind it.
fn on_glass(faces: &[[Vec3; QUAD_CORNERS]], door: &Door, source: Option<PieceTag>, set: f64) -> Option<Opening> {
    faces
        .iter()
        .filter_map(|q| {
            let n = normal(q)?;
            let front = (door.centre - q[0]).dot(n);
            let on = door.centre - n * front;
            (n.dot(door.out).abs() >= 1.0 - EPS && front > 0.0 && within(q, on)).then_some((front, n, on))
        })
        .min_by(|x, y| x.0.total_cmp(&y.0))
        .map(|(_, n, on)| Opening {
            source,
            centre: on,
            axes: door.axes,
            half: door.half,
            normal: n,
            set,
        })
}

/// The tower's doorways through its glass (the module doc): each lift-stop portal's ([`portal_door`]) and each of
/// `doors` (the doors the ground level gives: `game::ground::legs`'s park stops', `game::ground::band`'s street
/// entrance), each on the glass face nearest
/// behind it ([`on_glass`]), the glass round each standing `set` (`Kit.Detail.COPLANAR_SET`) back from it. A door with
/// no glass behind it opens nothing.
pub fn openings(t: &Tower, place: &Placement, doors: &[Door], set: f64) -> Result<Vec<Opening>> {
    let faces = glass_faces(t, place);
    let mut out = Vec::new();
    for b in study_boxes(t)
        .into_iter()
        .filter(|b| b.tag.builder == Builder::Gate && b.tag.site == LIFT_STOP_PORTAL)
    {
        out.extend(on_glass(&faces, &portal_door(&solid(&b, place)?), Some(b.tag), set));
    }
    out.extend(doors.iter().filter_map(|d| on_glass(&faces, d, None, set)));
    Ok(out)
}

/// The quad `q` (a glass face, in the lowering's order) less every opening on its plane, as the quads left round each
/// (below, above, and either side of it), each in `q`'s winding and each its opening's `set` back from the opening's
/// edge (the sides reaching as far below and above it as the pieces under and over it start); `q` itself when no
/// opening on its plane overlaps it.
/// A quad an opening overlaps must be a rectangle along the opening's axes; `tag` names it in that error.
pub fn cut(q: [Vec3; QUAD_CORNERS], openings: &[Opening], tag: PieceTag) -> Result<Vec<[Vec3; QUAD_CORNERS]>> {
    let mut pieces = vec![q];
    for o in openings {
        let mut next = Vec::new();
        for p in pieces {
            next.extend(cut_one(p, o, tag)?);
        }
        pieces = next;
    }
    Ok(pieces)
}

/// `q` less one opening (`cut`).
fn cut_one(q: [Vec3; QUAD_CORNERS], o: &Opening, tag: PieceTag) -> Result<Vec<[Vec3; QUAD_CORNERS]>> {
    let Some(n) = normal(&q) else {
        return Ok(vec![q]);
    };
    if n.dot(o.normal).abs() < 1.0 - EPS || (q[0] - o.centre).dot(o.normal).abs() > COINCIDENT {
        return Ok(vec![q]);
    }
    // The opening's axes in the quad's order: the first along its foot (start to end), the second up its side.
    let foot = q[1] - q[0];
    let (axes, half) = if foot.dot(o.axes[0]).abs() >= foot.dot(o.axes[1]).abs() {
        (o.axes, o.half)
    } else {
        ([o.axes[1], o.axes[0]], [o.half[1], o.half[0]])
    };
    let local = |p: Vec3| [(p - o.centre).dot(axes[0]), (p - o.centre).dot(axes[1])];
    let c = q.map(local);
    // The quad as a rectangle along the axes: its start and end along the first, its foot and head along the second.
    let (ua, ub, va, vb) = (c[0][0], c[1][0], c[0][1], c[3][1]);
    let upright = (c[3][0] - ua).abs() <= COINCIDENT
        && (c[2][0] - ub).abs() <= COINCIDENT
        && (c[1][1] - va).abs() <= COINCIDENT
        && (c[2][1] - vb).abs() <= COINCIDENT;
    let (u, v) = ([ua.min(ub), ua.max(ub)], [va.min(vb), va.max(vb)]);
    let hole = [
        [(-half[0]).max(u[0]), half[0].min(u[1])],
        [(-half[1]).max(v[0]), half[1].min(v[1])],
    ];
    if hole[0][1] - hole[0][0] <= COINCIDENT || hole[1][1] - hole[1][0] <= COINCIDENT {
        return Ok(vec![q]);
    }
    if !upright {
        return Err(LowerError::Unmapped { tag, why: NOT_UPRIGHT });
    }
    let depth = (q[0] - o.centre).dot(o.normal);
    let at = |x: f64, y: f64| o.centre + axes[0] * x + axes[1] * y + o.normal * depth;
    // Each piece keeps the quad's order: its corner 0 on the quad's start side and foot side.
    let rect = |pu: [f64; 2], pv: [f64; 2]| {
        let (s0, s1) = if ua <= ub { (pu[0], pu[1]) } else { (pu[1], pu[0]) };
        let (f0, f1) = if va <= vb { (pv[0], pv[1]) } else { (pv[1], pv[0]) };
        [at(s0, f0), at(s1, f0), at(s1, f1), at(s0, f1)]
    };
    // The glass stands its set back from the hole's edges, within the quad.
    let back = [
        [(hole[0][0] - o.set).max(u[0]), (hole[0][1] + o.set).min(u[1])],
        [(hole[1][0] - o.set).max(v[0]), (hole[1][1] + o.set).min(v[1])],
    ];
    let parts = [
        (u, [v[0], back[1][0]]),
        (u, [back[1][1], v[1]]),
        ([u[0], back[0][0]], back[1]),
        ([back[0][1], u[1]], back[1]),
    ];
    Ok(parts
        .into_iter()
        .filter(|(pu, pv)| pu[1] - pu[0] > COINCIDENT && pv[1] - pv[0] > COINCIDENT)
        .map(|(pu, pv)| rect(pu, pv))
        .collect())
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::names::Helper;

    fn tag() -> PieceTag {
        PieceTag {
            builder: Builder::Gate,
            helper: Helper::GlassSlices,
            site: 0,
            call: 0,
        }
    }

    /// A 10 by 10 upright quad in the plane y = 0, along x from 0 and up z from 0.
    fn quad() -> [Vec3; QUAD_CORNERS] {
        [
            Vec3::new(0.0, 0.0, 0.0),
            Vec3::new(10.0, 0.0, 0.0),
            Vec3::new(10.0, 0.0, 10.0),
            Vec3::new(0.0, 0.0, 10.0),
        ]
    }

    fn area(q: &[Vec3; QUAD_CORNERS]) -> f64 {
        (q[1] - q[0]).cross(q[3] - q[0]).length()
    }

    fn opening(centre: Vec3, axes: [Vec3; 2], half: [f64; 2]) -> Opening {
        Opening {
            source: None,
            centre,
            axes,
            half,
            normal: Vec3::new(0.0, 1.0, 0.0),
            set: 0.0,
        }
    }

    #[test]
    fn a_doorway_leaves_the_quad_round_it_in_its_order() {
        // The opening's axes given up first: the cut turns them to the quad's order.
        let up = Vec3::new(0.0, 0.0, 1.0);
        let along = Vec3::new(1.0, 0.0, 0.0);
        let o = opening(Vec3::new(5.0, 0.0, 3.0), [up, along], [3.0, 2.0]);
        let pieces = cut(quad(), &[o], tag()).unwrap();
        assert_eq!(
            pieces.len(),
            3,
            "above and either side: the opening stands on the quad's foot"
        );
        let total: f64 = pieces.iter().map(area).sum();
        assert!((total - (100.0 - 4.0 * 6.0)).abs() < 1e-9, "{total}");
        for p in &pieces {
            assert!((p[1] - p[0]).dot(along) > 0.0 && (p[3] - p[0]).dot(up) > 0.0, "{p:?}");
        }
    }

    /// The glass round a doorway stands its set back from each edge: the piece under it ends a set below its foot, the
    /// piece over it starts a set above its head, and the sides stand a set out from its jambs, reaching from the
    /// lower piece's top to the upper's foot. Catches glass that ends in the plane of the floor or frame the doorway's
    /// edge lies in.
    #[test]
    fn the_glass_stands_a_set_back_from_the_doorway() {
        let (along, up) = (Vec3::new(1.0, 0.0, 0.0), Vec3::new(0.0, 0.0, 1.0));
        let set = 0.25;
        let o = Opening {
            set,
            ..opening(Vec3::new(5.0, 0.0, 5.0), [along, up], [2.0, 2.0])
        };
        let pieces = cut(quad(), &[o], tag()).unwrap();
        assert_eq!(pieces.len(), 4);
        let span = |p: &[Vec3; QUAD_CORNERS], axis: Vec3| {
            let s = p.iter().map(|c| c.dot(axis));
            [
                s.clone().fold(f64::INFINITY, f64::min),
                s.fold(f64::NEG_INFINITY, f64::max),
            ]
        };
        let near = |a: f64, b: f64| (a - b).abs() < 1e-9;
        let under = pieces.iter().find(|p| near(span(p, up)[0], 0.0)).unwrap();
        let over = pieces.iter().find(|p| near(span(p, up)[1], 10.0)).unwrap();
        assert!(near(span(under, up)[1], 3.0 - set), "{under:?}");
        assert!(near(span(over, up)[0], 7.0 + set), "{over:?}");
        for side in pieces
            .iter()
            .filter(|p| !near(span(p, along)[1] - span(p, along)[0], 10.0))
        {
            let [lo, hi] = span(side, along);
            assert!(near(hi, 3.0 - set) || near(lo, 7.0 + set), "{side:?}");
            assert_eq!(span(side, up), [3.0 - set, 7.0 + set]);
        }
    }

    #[test]
    fn a_doorway_off_the_plane_or_the_quad_cuts_nothing() {
        let axes = [Vec3::new(1.0, 0.0, 0.0), Vec3::new(0.0, 0.0, 1.0)];
        let off_plane = opening(Vec3::new(5.0, 1.0, 5.0), axes, [1.0, 1.0]);
        let off_quad = opening(Vec3::new(50.0, 0.0, 5.0), axes, [1.0, 1.0]);
        assert_eq!(cut(quad(), &[off_plane, off_quad], tag()).unwrap(), vec![quad()]);
    }
}
