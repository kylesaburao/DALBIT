//! A lobe's cover outline (`seoul_roof_deck_cover.py`): its faces in order round the lobe ([`faces`]): the chords round
//! the crown hub (circumscribing the `hub` keep-out's circle in chords of at most [`HUB_STEP_DEG`]), then each boundary
//! chord's plumb face on the chord itself (the spines' lines and the mouth's: every member's top is on S, so the boards
//! run over it) or, at a tower edge, `TOWER_DEPTH` inside it; a step between two near-parallel faces at different
//! depths, one face for two on one line. The outline is where consecutive faces meet, a face whose edge would run
//! backward left out ([`outline`], design row C1: one pass over the faces, each face kept or left out once).

use geom::Vec2;
use seoul_roofshell::consts::EPS;
use seoul_roofshell::plane::unit2;
use seoul_roofshell::turn::ccw_from;
use serde::{Deserialize, Serialize};

use crate::deck::consts::{DeckRules, HUB_STEP_DEG, MEMBER_DEPTH, MITER_MIN_DEG};
use crate::error::RoofError;
use crate::lattice::lines::{Bound, BoundKind};

/// The fewest faces an outline closes with.
const OUTLINE_MIN: usize = 3;

/// A plumb half-plane in plan: `m . (p - q) >= 0` inside, `m` unit (`Face2`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Face2 {
    /// The inward unit normal.
    pub m: Vec2,
    /// A point on its line.
    pub q: Vec2,
}

impl Face2 {
    /// How far `p` lies inside.
    #[must_use]
    pub fn depth(&self, p: Vec2) -> f64 {
        self.m.dot(p - self.q)
    }

    /// The point of its line nearest `v` (`_foot`).
    #[must_use]
    pub fn foot(&self, v: Vec2) -> Vec2 {
        v + self.m * self.m.dot(self.q - v)
    }
}

/// A cover polygon's corner and the face its edge to the next corner lies on, `None` for a clip (`Poly`'s items).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct CoverPoint {
    /// The corner.
    pub p: Vec2,
    /// The face of its edge to the next corner.
    pub face: Option<Face2>,
}

/// The hub's plan circle (the `hub` keep-out's cylinder): its centre and radius.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Hub {
    /// The centre (the root).
    pub c: Vec2,
    /// The radius (`HUB_CLEAR`).
    pub r: f64,
}

/// The inner face `depth` inside the edge `a -> b` of a counter-clockwise outline (`_face_on`).
fn face_on(a: Vec2, b: Vec2, depth: f64) -> Result<Face2, RoofError> {
    let m = unit2(b - a, "deck cover face")?.perp();
    Ok(Face2 { m, q: a + m * depth })
}

/// The face along the chord `p -> q`, inside on its left (`_chord_face`).
fn chord_face(p: Vec2, q: Vec2) -> Result<Face2, RoofError> {
    Ok(Face2 {
        m: unit2(q - p, "deck cover chord")?.perp(),
        q: p,
    })
}

/// Where two faces' lines meet; `None` when they are closer to parallel than [`MITER_MIN_DEG`] (`_meet`).
#[must_use]
pub fn meet(f: &Face2, g: &Face2) -> Option<Vec2> {
    let den = f.m.cross(g.m);
    if den.abs() < MITER_MIN_DEG.to_radians().sin() {
        return None;
    }
    let (cf, cg) = (f.m.dot(f.q), g.m.dot(g.q));
    Some(Vec2::new(
        (cf * g.m.y - cg * f.m.y) / den,
        (f.m.x * cg - g.m.x * cf) / den,
    ))
}

/// The line of face `f` (direction `d`) meets the circle `(c, r)`: its two points in `d`'s order (`_circle_hits`).
fn circle_hits(f: &Face2, d: Vec2, c: Vec2, r: f64) -> Option<(Vec2, Vec2)> {
    let rel = f.q - c;
    let b = rel.dot(d);
    let disc = b * b - (rel.dot(rel) - r * r);
    if disc <= 0.0 {
        return None;
    }
    let k = disc.sqrt();
    Some((f.q + d * (-b - k), f.q + d * (-b + k)))
}

/// The faces round the hub from the incoming spine face (`last`) round to the outgoing one (`first`): chords
/// circumscribing its circle, clockwise about its centre; none when a face misses the circle (`_hub`).
fn hub_faces(hub: Hub, last: (&Face2, Vec2), first: (&Face2, Vec2)) -> Result<Vec<Face2>, RoofError> {
    let step = HUB_STEP_DEG.to_radians();
    let rc = hub.r / (step / 2.0).cos();
    let (Some(a), Some(b)) = (
        circle_hits(last.0, last.1, hub.c, rc),
        circle_hits(first.0, first.1, hub.c, rc),
    ) else {
        return Ok(Vec::new());
    };
    let (pa, pb) = (a.0, b.1);
    let angle = |p: Vec2| (p.y - hub.c.y).atan2(p.x - hub.c.x);
    let ta = angle(pa);
    let span = ccw_from(angle(pb), ta);
    let chords = (span / step).ceil().max(1.0);
    let mut pts = vec![pa];
    let mut i = 1.0;
    while i < chords {
        let t = ta - span * i / chords;
        pts.push(hub.c + Vec2::new(t.cos(), t.sin()) * rc);
        i += 1.0;
    }
    pts.push(pb);
    pts.windows(2).map(|w| chord_face(w[0], w[1])).collect()
}

/// Lobe `bounds`' inner faces in order round it (module doc; `_faces`).
pub fn faces(bounds: &[Bound], hub: Hub, rules: &DeckRules) -> Result<Vec<Face2>, RoofError> {
    let mut fs = Vec::with_capacity(bounds.len());
    let mut dirs = Vec::with_capacity(bounds.len());
    for b in bounds {
        let depth = if b.of.kind == BoundKind::Tower {
            rules.tower_depth()
        } else {
            MEMBER_DEPTH
        };
        fs.push(face_on(b.a, b.b, depth)?);
        dirs.push(unit2(b.b - b.a, "deck cover bound")?);
    }
    let (Some(fl), Some(dl), Some(f0), Some(d0)) = (fs.last(), dirs.last(), fs.first(), dirs.first()) else {
        return Err(RoofError::Fact("deck cover: a lobe with no boundary"));
    };
    let mut out = hub_faces(hub, (fl, *dl), (f0, *d0))?;
    for (f, b) in fs.iter().zip(bounds) {
        if let Some(prev) = out.last().copied()
            && meet(&prev, f).is_none()
            && prev.m.dot(f.m) > 0.0
        {
            let (a, c) = (prev.foot(b.a), f.foot(b.a));
            if (a - c).length() <= rules.joint_tol {
                continue;
            }
            out.push(chord_face(a, c)?);
        }
        out.push(*f);
    }
    Ok(out)
}

/// Where face `f` begins after `prev`: where their lines meet, or `prev`'s point dropped onto `f` (`_corners`).
fn corner(prev: &Face2, f: &Face2) -> Vec2 {
    meet(prev, f).unwrap_or_else(|| f.foot(prev.q))
}

/// Whether face `f`'s edge, from its corner with `prev` to its corner with `next`, runs backward.
fn backward(prev: &Face2, f: &Face2, next: &Face2) -> bool {
    (corner(f, next) - corner(prev, f)).dot(Vec2::new(f.m.y, -f.m.x)) < -EPS
}

/// The outline the faces bound in order (module doc; design row C1): each corner where consecutive faces meet, a face
/// whose edge would run backward left out. One pass keeps a stack of the faces so far and leaves out its top while the
/// top's edge, between the face under it and the new face, runs backward; the seam closes the same way. Each face is
/// pushed once and left out at most once.
pub fn outline(fs: &[Face2]) -> Result<Vec<CoverPoint>, RoofError> {
    let mut st: Vec<Face2> = Vec::with_capacity(fs.len());
    for f in fs {
        while let [.., a, top] = st.as_slice() {
            if !backward(a, top, f) {
                break;
            }
            st.pop();
        }
        st.push(*f);
    }
    while st.len() > OUTLINE_MIN {
        let n = st.len();
        if backward(&st[n - 2], &st[n - 1], &st[0]) {
            st.pop();
        } else if backward(&st[n - 1], &st[0], &st[1]) {
            st.remove(0);
        } else {
            break;
        }
    }
    let n = st.len();
    if n < OUTLINE_MIN {
        return Err(RoofError::Fact("deck cover: a lobe's outline left under three faces"));
    }
    Ok((0..n)
        .map(|i| CoverPoint {
            p: corner(&st[(i + n - 1) % n], &st[i]),
            face: Some(st[i]),
        })
        .collect())
}

/// The polygon cut to `f`'s inside (Sutherland-Hodgman); the new edges along `f`'s line carry `label` (`clip`).
#[must_use]
pub fn clip(poly: &[CoverPoint], f: &Face2, label: Option<Face2>) -> Vec<CoverPoint> {
    let n = poly.len();
    let mut out = Vec::with_capacity(n + 1);
    for (i, &CoverPoint { p, face }) in poly.iter().enumerate() {
        let q = poly[(i + 1) % n].p;
        let (fp, fq) = (f.depth(p), f.depth(q));
        if fp >= 0.0 {
            out.push(CoverPoint { p, face });
        }
        if (fp >= 0.0) != (fq >= 0.0) {
            let k = fp / (fp - fq);
            out.push(CoverPoint {
                p: Vec2::new(p.x + (q.x - p.x) * k, p.y + (q.y - p.y) * k),
                face: if fp >= 0.0 { label } else { face },
            });
        }
    }
    out
}
