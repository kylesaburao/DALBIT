//! The members' lines on the Shell: mouths, spines, springs, the outline and the return (`Shell.mouth`,
//! `mouth_crown`, `spine_foot`, `spine`, `lift`, `outline`, `mouth_springs`, `spring_distance`, `spring_points`,
//! `mouth_dir`, `return_edge`, `return_face`, `return_cut`, `inside`).

use geom::pymath::dist;
use geom::{Vec2, Vec3};
use seoul_core::facts::shell::{ArrivalFace, ShellData};

use crate::consts::{EPS, NEAR_TOL, TANGENT_STEP};
use crate::error::{Result, ShellError};
use crate::outline::{bearing, chain_radius, edge, edge_height, edge_radius, find_return, mouth_range, next};
use crate::plane::{stage_side, unit2, unit3};
use crate::surface::point;
use crate::turn::wrap;

/// A tower edge's side, seen from the root.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Side {
    /// The clockwise end.
    Right,
    /// The counter-clockwise end.
    Left,
}

/// Tower i's three springs on its face (`spring_points`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SpringPoints {
    /// The spine's, on its bearing.
    pub spine: Vec2,
    /// The face's clockwise end.
    pub right: Vec2,
    /// The face's counter-clockwise end.
    pub left: Vec2,
}

/// The point R out on bearing a.
fn on_ray(s: &ShellData, a: f64, r: f64) -> Vec2 {
    Vec2::new(s.root.x + r * a.cos(), s.root.y + r * a.sin())
}

/// `mouth(k, n)`: n + 1 points of mouth k on its edge, (x, y, Z).
pub fn mouth(s: &ShellData, k: usize, n: usize) -> Result<Vec<Vec3>> {
    let (start, width) = mouth_range(s, k)?;
    (0..=n)
        .map(|j| {
            let a = start + width * j as f64 / n as f64;
            Ok(on_ray(s, a, edge_radius(s, a)?).at_z(edge_height(s, a)?))
        })
        .collect()
}

/// `mouth_crown(k)`: mouth k's middle on its edge.
pub fn mouth_crown(s: &ShellData, k: usize) -> Result<Vec3> {
    let (start, width) = mouth_range(s, k)?;
    let a = start + width / 2.0;
    Ok(on_ray(s, a, edge_radius(s, a)?).at_z(edge_height(s, a)?))
}

/// `spine_foot(i)`: where tower i's spine meets its tower edge (plan).
pub fn spine_foot(s: &ShellData, i: usize) -> Result<Vec2> {
    let a = s
        .seats
        .get(i)
        .ok_or(ShellError::Index { what: "seat", index: i })?
        .truss
        .angle;
    let r = chain_radius(s.root, &edge(s, i)?.chain, s.fans.get(i), wrap(a))?;
    Ok(on_ray(s, a, r))
}

/// `lift(shell, a, b, n)`: n + 1 points of the plan segment ab lifted onto S.
pub fn lift(s: &ShellData, a: Vec2, b: Vec2, n: usize) -> Result<Vec<Vec3>> {
    (0..=n)
        .map(|j| {
            let (jf, nf) = (j as f64, n as f64);
            point(s, Vec2::new(a.x + (b.x - a.x) * jf / nf, a.y + (b.y - a.y) * jf / nf))
        })
        .collect()
}

/// `spine(i, n)`: n + 1 points on S from tower i's spine foot to the root (no seat carries a `spine_start`).
pub fn spine(s: &ShellData, i: usize, n: usize) -> Result<Vec<Vec3>> {
    lift(s, spine_foot(s, i)?, s.root, n)
}

/// `outline(per_mouth)`: the plan outline, CCW: each tower edge, its mouth's inner points and the return's E.
pub fn outline(s: &ShellData, per_mouth: usize) -> Result<Vec<Vec2>> {
    let mut out: Vec<Vec2> = Vec::new();
    for (k, e) in s.edges.iter().enumerate() {
        let m = mouth(s, k, per_mouth)?;
        let inner = m
            .get(1..m.len().saturating_sub(1))
            .unwrap_or(&[])
            .iter()
            .map(|q| q.plan());
        let tail = find_return(s, k).map(|r| r.e);
        for p in e.chain.iter().copied().chain(inner).chain(tail) {
            if out.last().is_none_or(|l| dist(*l, p) > NEAR_TOL) {
                out.push(p);
            }
        }
    }
    Ok(out)
}

/// `mouth_springs()`: each tower edge's two ends, then each return's E.
pub fn mouth_springs(s: &ShellData) -> Result<Vec<Vec2>> {
    let mut out = Vec::new();
    for e in &s.edges {
        let (Some(a), Some(b)) = (e.chain.first(), e.chain.last()) else {
            return Err(ShellError::NoSeats);
        };
        out.extend([*a, *b]);
    }
    out.extend(s.returns.iter().map(|r| r.e));
    Ok(out)
}

/// `spring_distance(p)`: a plan point's distance from the nearest mouth spring.
pub fn spring_distance(s: &ShellData, p: Vec2) -> Result<f64> {
    Ok(mouth_springs(s)?
        .iter()
        .map(|q| dist(p, *q))
        .fold(f64::INFINITY, f64::min))
}

/// `spring_points(i)`: tower i's springs on its face.
pub fn spring_points(s: &ShellData, i: usize) -> Result<SpringPoints> {
    let seat = s.seats.get(i).ok_or(ShellError::Index { what: "seat", index: i })?;
    let a = seat.truss.angle;
    let r = chain_radius(s.root, &seat.face, None, wrap(a))?;
    let (Some(right), Some(left)) = (seat.face.first(), seat.face.last()) else {
        return Err(ShellError::NoSeats);
    };
    Ok(SpringPoints {
        spine: on_ray(s, a, r),
        right: *right,
        left: *left,
    })
}

/// `mouth_dir(i, side)`: the unit plan direction the mouth leaves tower i's edge by on that side (from E where a
/// return lands on tower i).
pub fn mouth_dir(s: &ShellData, i: usize, side: Side) -> Result<Vec2> {
    let e = edge(s, i)?;
    let landing = s.returns.iter().find(|r| next(s, r.mouth) == i);
    let a = match (side, landing) {
        (Side::Left, _) => e.a0 + e.span,
        (Side::Right, None) => e.a0,
        (Side::Right, Some(r)) => r.ray,
    };
    let b = if side == Side::Left {
        a + TANGENT_STEP
    } else {
        a - TANGENT_STEP
    };
    let (ra, rb) = (edge_radius(s, a)?, edge_radius(s, b)?);
    let u = unit3(
        [rb * b.cos() - ra * a.cos(), rb * b.sin() - ra * a.sin(), 0.0],
        "mouth_dir",
    )?;
    Ok(Vec2::new(u[0], u[1]))
}

/// `return_edge(k)`: [E, J], or None without a return.
#[must_use]
pub fn return_edge(s: &ShellData, k: usize) -> Option<[Vec2; 2]> {
    find_return(s, k).map(|r| [r.e, r.j])
}

/// `return_face(k)`: the arrival face mouth k's return is cut to, or None.
#[must_use]
pub fn return_face(s: &ShellData, k: usize) -> Option<ArrivalFace> {
    find_return(s, k).and_then(|r| r.face)
}

/// `return_cut(k, width)`: (J, the inner end), a beam `width` wide on the root's side of E J, along the cut plane.
pub fn return_cut(s: &ShellData, k: usize, width: f64) -> Result<(Vec2, Vec2)> {
    let r = find_return(s, k).ok_or(ShellError::NoReturn { mouth: k })?;
    let d = unit2(r.e - r.j, "return_cut")?;
    let side = stage_side(r.j, d, s.root);
    let inner = Vec2::new(r.j.x + side.x * width, r.j.y + side.y * width);
    let Some(face) = r.face else {
        return Ok((r.j, inner));
    };
    let n = face.normal;
    let t = -width * (side.x * n.x + side.y * n.y) / (d.x * n.x + d.y * n.y);
    Ok((r.j, Vec2::new(inner.x + d.x * t, inner.y + d.y * t)))
}

/// `inside(x, y)`: whether a plan point lies within the outline (EPS over).
pub fn inside(s: &ShellData, p: Vec2) -> Result<bool> {
    Ok((p.x - s.root.x).hypot(p.y - s.root.y) <= edge_radius(s, bearing(s, p))? + EPS)
}
