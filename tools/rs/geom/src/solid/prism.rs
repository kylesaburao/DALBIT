//! [`Prism`]: a convex plan polygon times a z range. A concave footprint is split into convex pieces by the caller.

use crate::aabb::Aabb3;
use crate::error::{GeomError, Result, finite, non_negative};
use crate::solid::polyhedron::{MIN_FACE_VERTICES, Polyhedron};
use crate::vec::{Vec2, Vec3};

/// A turn between two edges smaller than this, relative to the polygon's size squared, is straight (no corner).
const CONVEX_EPS: f64 = 1e-12;
/// One full turn, radians: a convex polygon's turns add up to it.
const FULL_TURN: f64 = 2.0 * std::f64::consts::PI;
/// Slack on the turns' sum, radians.
const TURN_EPS: f64 = 1e-9;

/// A convex plan polygon (counter-clockwise, as stored) from `z0` up to `z1`.
#[derive(Clone, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Prism {
    polygon: Vec<Vec2>,
    z0: f64,
    z1: f64,
}

impl Prism {
    /// The prism over the polygon (either way round; stored counter-clockwise, repeated corners dropped) from `z0` to
    /// `z1`. An error when a value isn't finite, `z0 >= z1`, the polygon has fewer than three corners or no area, or it
    /// isn't convex.
    pub fn new(polygon: &[Vec2], z0: f64, z1: f64) -> Result<Self> {
        const WHAT: &str = "Prism::new";
        if finite(WHAT, z0)? >= finite(WHAT, z1)? {
            return Err(GeomError::InvalidValue {
                what: WHAT,
                value: z1 - z0,
            });
        }
        if !polygon.iter().all(|p| p.x.is_finite() && p.y.is_finite()) {
            return Err(GeomError::NonFinite { what: WHAT });
        }
        let mut pts: Vec<Vec2> = Vec::with_capacity(polygon.len());
        for p in polygon {
            if pts.last() != Some(p) {
                pts.push(*p);
            }
        }
        while pts.len() > 1 && pts.first() == pts.last() {
            pts.pop();
        }
        if pts.len() < MIN_FACE_VERTICES {
            return Err(GeomError::Degenerate { what: WHAT });
        }
        if signed_area(&pts) < 0.0 {
            pts.reverse();
        }
        check_convex(&pts)?;
        Ok(Self { polygon: pts, z0, z1 })
    }

    /// The polygon, counter-clockwise.
    #[must_use]
    pub fn polygon(&self) -> &[Vec2] {
        &self.polygon
    }

    /// The z range `(z0, z1)`.
    #[must_use]
    pub fn z_range(&self) -> (f64, f64) {
        (self.z0, self.z1)
    }

    /// The point furthest along `dir` (the first such corner on a tie).
    #[must_use]
    pub fn support(&self, dir: Vec3) -> Vec3 {
        let plan = dir.plan();
        let mut best = self.polygon.first().copied().unwrap_or(Vec2::ZERO);
        for p in &self.polygon {
            if p.dot(plan) > best.dot(plan) {
                best = *p;
            }
        }
        best.at_z(if dir.z < 0.0 { self.z0 } else { self.z1 })
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        let pts: Vec<Vec3> = self
            .polygon
            .iter()
            .flat_map(|p| [p.at_z(self.z0), p.at_z(self.z1)])
            .collect();
        Aabb3::from_points(&pts)
    }

    /// The prism as a polyhedron: the bottom ring's corners, then the top ring's.
    pub fn polyhedron(&self) -> Result<Polyhedron> {
        let n = self.polygon.len();
        let vertices: Vec<Vec3> = self
            .polygon
            .iter()
            .map(|p| p.at_z(self.z0))
            .chain(self.polygon.iter().map(|p| p.at_z(self.z1)))
            .collect();
        let mut faces = vec![(0..n).rev().collect::<Vec<_>>(), (n..2 * n).collect()];
        for k in 0..n {
            let next = (k + 1) % n;
            faces.push(vec![k, next, n + next, n + k]);
        }
        Polyhedron::from_faces(vertices, &faces)
    }

    /// The prism with every side moved out by `clearance` (each corner where the moved sides meet, a mitre) and its z
    /// range grown by it at both ends: every face plane moves out by exactly the clearance, so it holds the prism grown
    /// by a ball of that radius and is larger only near edges and corners (most at sharp corners, where the mitre runs
    /// out to `clearance / sin(half the corner's angle)`).
    pub fn inflate(&self, clearance: f64) -> Result<Self> {
        let c = non_negative("Prism::inflate", clearance)?;
        let n = self.polygon.len();
        let normals: Vec<Vec2> = (0..n)
            .map(|k| {
                let (a, b) = (self.at(k), self.at(k + 1));
                Vec2::new(b.y - a.y, a.x - b.x).normalise()
            })
            .collect::<Result<_>>()?;
        let mut grown = Vec::with_capacity(n);
        for k in 0..n {
            let before = normals.get((k + n - 1) % n).copied().unwrap_or(Vec2::ZERO);
            let after = normals.get(k).copied().unwrap_or(Vec2::ZERO);
            grown.push(self.at(k) + (before + after) * (c / (1.0 + before.dot(after))));
        }
        Self::new(&grown, self.z0 - c, self.z1 + c)
    }

    /// Corner `k`, wrapping round.
    fn at(&self, k: usize) -> Vec2 {
        self.polygon.get(k % self.polygon.len()).copied().unwrap_or(Vec2::ZERO)
    }
}

/// Twice the polygon's signed area (positive counter-clockwise).
fn signed_area(pts: &[Vec2]) -> f64 {
    let n = pts.len();
    (0..n)
        .map(|k| {
            pts.get(k)
                .copied()
                .unwrap_or(Vec2::ZERO)
                .cross(pts.get((k + 1) % n).copied().unwrap_or(Vec2::ZERO))
        })
        .sum()
}

/// An error unless every turn of the counter-clockwise polygon is left or straight, with some area.
fn check_convex(pts: &[Vec2]) -> Result<()> {
    let n = pts.len();
    let size = pts
        .iter()
        .flat_map(|a| pts.iter().map(move |b| (*a - *b).length()))
        .fold(0.0, f64::max);
    let eps = CONVEX_EPS * size * size;
    if signed_area(pts) <= eps {
        return Err(GeomError::Degenerate { what: "Prism::new" });
    }
    let mut turning = 0.0;
    for k in 0..n {
        let get = |i: usize| pts.get(i % n).copied().unwrap_or(Vec2::ZERO);
        let (a, b, c) = (get(k), get(k + 1), get(k + 2));
        let (e, f) = (b - a, c - b);
        if e.cross(f) < -eps {
            return Err(GeomError::NotConvex);
        }
        turning += e.cross(f).atan2(e.dot(f));
    }
    // A convex polygon turns once round; a star whose every turn is left turns more.
    if turning > FULL_TURN + TURN_EPS {
        Err(GeomError::NotConvex)
    } else {
        Ok(())
    }
}
