//! A lobe's outline with its tower edges set back (`seoul_roof_deck_cover.py`'s `_face_on`, `_faces`, `_corners`; the
//! skin's decision 3 and the deck's row C1): each boundary chord's plumb face on the chord itself, or at a tower edge
//! the given set-back inside it ([`faces_after`]); a step between two near-parallel faces at different depths, one face
//! for two on one line. The outline is where consecutive faces meet, a face whose edge would run backward left out
//! ([`outline`]: one pass over the faces, each face kept or left out once). The skin sets the tower edges back by its
//! `tower_set`, the deck by its `TOWER_DEPTH`.

use geom::Vec2;
use seoul_roofshell::consts::EPS;
use seoul_roofshell::plane::unit2;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::lattice::lines::{Bound, BoundKind};

/// `MITER_MIN_DEG` (`seoul_roof_deck_base.py:53`): faces closer to parallel than this join by a step, not a mitre.
pub const MITER_MIN_DEG: f64 = 1.0;
/// The fewest faces an outline closes with.
pub const OUTLINE_MIN: usize = 3;
/// A face's depth inside its lobe boundary at a member (`MEMBER_DEPTH`, `seoul_roof_deck_base.py:81`).
pub const MEMBER_DEPTH: f64 = 0.0;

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

/// An outline's corner and the face its edge to the next corner lies on, `None` for a clip (`Poly`'s items).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct CoverPoint {
    /// The corner.
    pub p: Vec2,
    /// The face of its edge to the next corner.
    pub face: Option<Face2>,
}

/// The inner face `depth` inside the edge `a -> b` of a counter-clockwise outline (`_face_on`).
pub fn face_on(a: Vec2, b: Vec2, depth: f64) -> Result<Face2, RoofError> {
    let m = unit2(b - a, "outline face")?.perp();
    Ok(Face2 { m, q: a + m * depth })
}

/// The face along the chord `p -> q`, inside on its left (`_chord_face`).
pub fn chord_face(p: Vec2, q: Vec2) -> Result<Face2, RoofError> {
    Ok(Face2 {
        m: unit2(q - p, "outline chord")?.perp(),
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

/// Bound `b`'s inner face: a tower edge's `tower_depth` inside its chord, any other [`MEMBER_DEPTH`].
pub fn bound_face(b: &Bound, tower_depth: f64) -> Result<Face2, RoofError> {
    let depth = if b.of.kind == BoundKind::Tower {
        tower_depth
    } else {
        MEMBER_DEPTH
    };
    face_on(b.a, b.b, depth)
}

/// `prefix` (faces already round the lobe, the deck's hub chords) followed by lobe `bounds`' inner faces
/// ([`bound_face`]) in order round it; between two near-parallel faces at different depths a step face square to them,
/// left out when the step is no deeper than `joint_tol` (`_faces`).
pub fn faces_after(
    prefix: Vec<Face2>,
    bounds: &[Bound],
    tower_depth: f64,
    joint_tol: f64,
) -> Result<Vec<Face2>, RoofError> {
    let mut out = prefix;
    out.reserve(bounds.len());
    for b in bounds {
        let f = bound_face(b, tower_depth)?;
        if let Some(prev) = out.last().copied()
            && meet(&prev, &f).is_none()
            && prev.m.dot(f.m) > 0.0
        {
            let (a, c) = (prev.foot(b.a), f.foot(b.a));
            if (a - c).length() <= joint_tol {
                continue;
            }
            out.push(chord_face(a, c)?);
        }
        out.push(f);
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

/// The outline the faces bound in order (module doc): each corner where consecutive faces meet, a face whose edge
/// would run backward left out. One pass keeps a stack of the faces so far and leaves out its top while the top's
/// edge, between the face under it and the new face, runs backward; the seam closes the same way. Each face is pushed
/// once and left out at most once.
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
        return Err(RoofError::Fact("an outline left under three faces"));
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
