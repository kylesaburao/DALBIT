//! The eave law (`seoul_towerkit_eave.py`: `eave_ring`, `eave_ease` and their helpers; `split` is in
//! [`eave_split`](crate::eave_split)), the one curve every
//! band and collar eave follows round an outline. The parts writer (`stone`) isn't here: the face query reads the
//! segments only.
//!
//! The law, in short (the Python module's docstring has it whole): a corner is a chamfer face where a Shape has one,
//! else a convex vertex between two main faces; a reflex vertex stands level, `proj` out on its plain mitre. Within
//! `run` of a corner the slab lifts by `lift * e(d)` and stands `proj + tip * e(d)` out, with the quarter-sine ease
//! `e(d) = 1 - cos(pi / 2 * (1 - d / run))`; each corner's curve is `segs` straight segments.

use std::f64::consts::FRAC_PI_2;

use geom::pymath::dist;
use geom::{Vec2, Vec3};
use seoul_core::facts::form::{FaceKind, Shape};

use crate::error::{Result, TowerKitError};
use crate::plan::{HALVES, before, edge_normal, signed_area};

/// `seoul_towerkit_form.py:99` `MIN_POINTS`.
pub const MIN_POINTS: usize = 3;
/// `seoul_towerkit_eave.py:149` `STRAIGHT_TOL` (`seoul_towers_rows.py:41` `RIGHT_TOL`): a vertex whose unit turn is at most this is
/// straight.
pub const STRAIGHT_TOL: f64 = 1e-6;
/// `seoul_towerkit_eave.py:144` `QUARTER_TURN`: the ease's quarter sine.
const QUARTER_TURN: f64 = FRAC_PI_2;
/// A side with two corners eases over a run from each: it is long when it is longer than this many runs.
const RUNS_PER_SIDE: f64 = 2.0;

/// An eave preset: `eave_ring`'s sizes after the outline and z.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct EaveLaw {
    /// The outer face's height.
    pub h: f64,
    /// The projection on a level run.
    pub proj: f64,
    /// The lift at a corner.
    pub lift: f64,
    /// The run the lift eases over.
    pub run: f64,
    /// The extra projection at a corner.
    pub tip: f64,
    /// Straight segments per side of a corner.
    pub segs: u32,
}

/// What an eave rings: a Shape (its chamfer faces are corners; a short main face clamps its runs) or a plain outline
/// (every edge a main face; a short side truncates the law).
#[derive(Clone, Copy, Debug)]
pub enum EaveOutline<'a> {
    /// A form's Shape.
    Shape(&'a Shape),
    /// A plain outline.
    Plain(&'a [Vec2]),
}

/// One straight segment of an eave ring (`seoul_towerkit_eave.EaveSegment`).
#[derive(Clone, Debug, PartialEq)]
pub struct EaveSegment {
    /// The outline edge it lies along.
    pub side: usize,
    /// Its two ends on the outline.
    pub inner: [Vec2; 2],
    /// Its outer face's bottom at its two ends.
    pub bottom: [Vec3; 2],
    /// Its outer face's top at its two ends.
    pub top: [Vec3; 2],
    /// The projection at its two ends.
    pub proj: [f64; 2],
    /// The lift at its two ends.
    pub lift: [f64; 2],
    /// The inner edge's top at its two ends.
    pub top_inner: [Vec3; 2],
    /// The inner edge's bottom at its two ends (the soffit's inner edge, at z).
    pub bottom_inner: [Vec3; 2],
    /// Its outer face's outward plan normal.
    pub normal: Vec2,
    /// Each end's joint mitre `(n_a + n_b) / (1 + n_a . n_b)`.
    pub mitre: [Vec2; 2],
    /// A level run: no lift, projection `proj` at both ends.
    pub level: bool,
}

#[derive(Clone, Copy, Debug)]
struct Station {
    inner: Vec2,
    outer: Vec2,
    proj: f64,
    lift: f64,
}

/// `_mitre(na, nb)`: the joint's mitre vector `(n_a + n_b) / (1 + n_a . n_b)`.
pub(crate) fn mitre(na: Vec2, nb: Vec2) -> Vec2 {
    let k = 1.0 / (1.0 + na.dot(nb));
    Vec2::new((na.x + nb.x) * k, (na.y + nb.y) * k)
}

fn eave_error(reason: String) -> TowerKitError {
    TowerKitError::Eave { reason }
}

/// `eave_ease(d, run)`: the lift's share at distance `d` from the vertex.
#[must_use]
pub fn eave_ease(d: f64, run: f64) -> f64 {
    if d >= run {
        return 0.0;
    }
    if d <= 0.0 {
        return 1.0;
    }
    1.0 - (QUARTER_TURN * (1.0 - d / run)).cos()
}

/// `_check`: refuses sizes out of range, a clockwise outline or a straight or too-sharp vertex; which vertices are
/// convex.
fn check(outline: &[Vec2], law: &EaveLaw) -> Result<Vec<bool>> {
    if law.h <= 0.0 || law.proj <= 0.0 || law.run <= 0.0 || law.lift < 0.0 || law.tip < 0.0 || law.segs < 1 {
        return Err(eave_error(format!("sizes out of range ({law:?})")));
    }
    let n = outline.len();
    if n < MIN_POINTS || signed_area(outline) <= 0.0 {
        return Err(eave_error(format!(
            "the outline must be counter-clockwise with at least {MIN_POINTS} points"
        )));
    }
    let mut convex = Vec::with_capacity(n);
    for i in 0..n {
        let (a, b, c) = (before(outline, i), outline[i], outline[(i + 1) % n]);
        let (ab, bc) = (dist(a, b), dist(b, c));
        let turn = (b - a).cross(c - b) / (ab * bc);
        if turn.abs() <= STRAIGHT_TOL {
            return Err(eave_error(format!("the outline doesn't turn at vertex {i}")));
        }
        if turn > 0.0 && (b - a).dot(c - b) < -STRAIGHT_TOL * ab * bc {
            return Err(eave_error(format!(
                "the outline's corner at vertex {i} is sharper than square"
            )));
        }
        convex.push(turn > 0.0);
    }
    Ok(convex)
}

/// One side's inputs to [`side_stations`].
struct Side {
    p: Vec2,
    q: Vec2,
    n: Vec2,
    clamp: bool,
    ends: (bool, bool),
}

/// `_side_stations`: the stations strictly inside side `p -> q`, in order.
fn side_stations(side: &Side, law: &EaveLaw) -> Vec<Station> {
    let Side { p, q, n, clamp, ends } = *side;
    let length = dist(p, q);
    let t = Vec2::new((q.x - p.x) / length, (q.y - p.y) / length);
    let segs = law.segs;
    let station = |s: f64, d: f64, ease_run: f64| {
        let e = eave_ease(d, ease_run);
        let inner = p + t * s;
        Station {
            inner,
            outer: inner + n * (law.proj + law.tip * e),
            proj: law.proj + law.tip * e,
            lift: law.lift * e,
        }
    };
    if ends.0 != ends.1 {
        let reach = if length < law.run { length } else { law.run };
        let last = if law.run < length { segs + 1 } else { segs };
        let out: Vec<Station> = (1..last)
            .map(|j| {
                let d = reach * f64::from(j) / f64::from(segs);
                station(if ends.0 { d } else { length - d }, d, reach)
            })
            .collect();
        return if ends.0 { out } else { out.into_iter().rev().collect() };
    }
    if !ends.0 {
        return Vec::new();
    }
    let long_side = RUNS_PER_SIDE * law.run < length;
    let reach = if long_side { law.run } else { length / HALVES };
    let ease_run = if clamp { reach } else { law.run };
    let mut out: Vec<Station> = (1..=segs)
        .map(|j| {
            let d = reach * f64::from(j) / f64::from(segs);
            station(d, d, ease_run)
        })
        .collect();
    for j in (if long_side { 0 } else { 1 })..segs {
        let d = reach * f64::from(segs - j) / f64::from(segs);
        out.push(station(length - d, d, ease_run));
    }
    out
}

/// `_corners`: each vertex's station, a convex one lifted and `proj + tip` out on the mitre, a reflex one level and
/// `proj` out.
fn corner_stations(outline: &[Vec2], normals: &[Vec2], convex: &[bool], law: &EaveLaw) -> Vec<Station> {
    outline
        .iter()
        .enumerate()
        .map(|(i, &p)| {
            let m = mitre(before(normals, i), normals[i]);
            if convex[i] {
                Station {
                    inner: p,
                    outer: p + m * (law.proj + law.tip),
                    proj: law.proj + law.tip,
                    lift: law.lift,
                }
            } else {
                Station {
                    inner: p,
                    outer: p + m * law.proj,
                    proj: law.proj,
                    lift: 0.0,
                }
            }
        })
        .collect()
}

/// A station's section `(bottom-inner, bottom-outer, top-outer, top-inner)` on an eave from `z`, `h` tall.
fn quad(s: &Station, z: f64, h: f64) -> [Vec3; 4] {
    let top = z + h + s.lift;
    [
        s.inner.at_z(z),
        s.outer.at_z(z + s.lift),
        s.outer.at_z(top),
        s.inner.at_z(top),
    ]
}

/// `eave_ring(shape, z, h, proj, lift, run, tip, segs)`: the eave's segments round `outline`, counter-clockwise from
/// vertex 0.
pub fn eave_ring(outline: EaveOutline<'_>, z: f64, law: &EaveLaw) -> Result<Vec<EaveSegment>> {
    let (points, chamfers, clamp): (&[Vec2], Vec<bool>, bool) = match outline {
        EaveOutline::Shape(s) => (
            &s.points,
            s.kinds.iter().map(|k| *k == FaceKind::Chamfer).collect(),
            true,
        ),
        EaveOutline::Plain(p) => (p, vec![false; p.len()], false),
    };
    let convex = check(points, law)?;
    let n = points.len();
    if chamfers.len() != n {
        return Err(eave_error(format!("{n} points but {} kinds", chamfers.len())));
    }
    for i in 0..n {
        if chamfers[i] && !(convex[i] && convex[(i + 1) % n]) {
            return Err(eave_error(format!("chamfer face {i} has a reflex end")));
        }
    }
    let normals = (0..n)
        .map(|i| edge_normal(points[i], points[(i + 1) % n]))
        .collect::<Result<Vec<_>>>()?;
    let corners = corner_stations(points, &normals, &convex, law);
    let mut spans: Vec<(usize, Station, Station)> = Vec::new();
    for i in 0..n {
        let side = Side {
            p: points[i],
            q: points[(i + 1) % n],
            n: normals[i],
            clamp,
            ends: (convex[i], convex[(i + 1) % n]),
        };
        let inside = if chamfers[i] {
            Vec::new()
        } else {
            side_stations(&side, law)
        };
        let mut line = vec![corners[i]];
        line.extend(inside);
        line.push(corners[(i + 1) % n]);
        spans.extend(line.windows(2).map(|w| (i, w[0], w[1])));
    }
    let faces = spans
        .iter()
        .map(|(_, a, b)| edge_normal(a.outer, b.outer))
        .collect::<Result<Vec<_>>>()?;
    let joints: Vec<Vec2> = (0..spans.len()).map(|k| mitre(before(&faces, k), faces[k])).collect();
    Ok(spans
        .iter()
        .enumerate()
        .map(|(k, (side, a, b))| {
            let (pa, pb) = (quad(a, z, law.h), quad(b, z, law.h));
            EaveSegment {
                side: *side,
                inner: [a.inner, b.inner],
                bottom: [pa[1], pb[1]],
                top: [pa[2], pb[2]],
                proj: [a.proj, b.proj],
                lift: [a.lift, b.lift],
                top_inner: [pa[3], pb[3]],
                bottom_inner: [pa[0], pb[0]],
                normal: faces[k],
                mitre: [joints[k], joints[(k + 1) % spans.len()]],
                level: a.lift == 0.0 && b.lift == 0.0 && a.proj == law.proj && b.proj == law.proj,
            }
        })
        .collect())
}
