//! Convex polyhedra: vertices and faces with outward unit normals, the form SAT and `cut_linear` read.

use std::collections::BTreeSet;

use crate::aabb::Aabb3;
use crate::error::{GeomError, Result};
use crate::vec::Vec3;

/// Two unit directions with a dot (or, up to sign, an absolute dot) above this are the same axis (about 0.08 degrees
/// apart): `NORMAL_DOT` of `studio/context/seoul_stadium_checks.py`.
pub const NORMAL_DOT: f64 = 1.0 - 1e-6;
/// A cross product of two unit edge directions shorter than this: the edges are parallel and give no axis
/// (`AXIS_EPS` of `studio/context/seoul_stadium_checks.py`).
pub const AXIS_EPS: f64 = 1e-9;
/// The fewest corners a face has.
pub const MIN_FACE_VERTICES: usize = 3;
/// The fewest faces (and corners) a solid has: a tetrahedron's.
pub const MIN_SOLID_FACES: usize = 4;

/// One face: its outward unit normal, its plane's offset (`normal . p` for a point p on it) and its corners as
/// indices into the solid's vertices, counter-clockwise seen from outside.
#[derive(Clone, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Face {
    /// The outward unit normal.
    pub normal: Vec3,
    /// `normal . p` for the face's points.
    pub offset: f64,
    /// The corners in boundary order, counter-clockwise about `normal`.
    pub vertices: Vec<usize>,
}

/// A convex polyhedron (a closed solid): its corners and its faces.
#[derive(Clone, Debug, PartialEq)]
#[cfg_attr(feature = "serde", derive(serde::Serialize, serde::Deserialize))]
pub struct Polyhedron {
    vertices: Vec<Vec3>,
    faces: Vec<Face>,
}

impl Polyhedron {
    /// The solid with these corners and faces (each a cycle of corner indices in boundary order, either way round): the
    /// normals are worked out (Newell's method) and turned outward, away from the corners' centroid, with each face's
    /// order following its normal. An error when an index names no corner, a face has fewer than three corners or no
    /// area, or there are fewer than four faces.
    pub fn from_faces(vertices: Vec<Vec3>, faces: &[Vec<usize>]) -> Result<Self> {
        const WHAT: &str = "Polyhedron::from_faces";
        if faces.len() < MIN_SOLID_FACES || vertices.len() < MIN_SOLID_FACES {
            return Err(GeomError::Degenerate { what: WHAT });
        }
        if !vertices.iter().all(|v| v.is_finite()) {
            return Err(GeomError::NonFinite { what: WHAT });
        }
        let centre = centroid(&vertices);
        let mut out = Vec::with_capacity(faces.len());
        for idx in faces {
            let pts = idx
                .iter()
                .map(|&i| vertices.get(i).copied())
                .collect::<Option<Vec<_>>>()
                .ok_or(GeomError::Degenerate { what: WHAT })?;
            if pts.len() < MIN_FACE_VERTICES {
                return Err(GeomError::Degenerate { what: WHAT });
            }
            let mut normal = newell(&pts).normalise()?;
            let mut order = idx.clone();
            let face_centre = centroid(&pts);
            if normal.dot(face_centre - centre) < 0.0 {
                normal = -normal;
                order.reverse();
            }
            out.push(Face {
                normal,
                offset: normal.dot(face_centre),
                vertices: order,
            });
        }
        Ok(Self { vertices, faces: out })
    }

    /// A solid from parts already checked by the hull builders.
    pub(crate) fn from_parts(vertices: Vec<Vec3>, faces: Vec<Face>) -> Self {
        Self { vertices, faces }
    }

    /// The corners.
    #[must_use]
    pub fn vertices(&self) -> &[Vec3] {
        &self.vertices
    }

    /// The faces.
    #[must_use]
    pub fn faces(&self) -> &[Face] {
        &self.faces
    }

    /// The corner furthest along `dir` (the first such corner on a tie).
    #[must_use]
    pub fn support(&self, dir: Vec3) -> Vec3 {
        let mut best = Vec3::ZERO;
        let mut reach = f64::NEG_INFINITY;
        for v in &self.vertices {
            let d = v.dot(dir);
            if d > reach {
                reach = d;
                best = *v;
            }
        }
        best
    }

    /// The least and greatest `axis . p` over the corners.
    #[must_use]
    pub fn span(&self, axis: Vec3) -> (f64, f64) {
        self.vertices
            .iter()
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), v| {
                let d = v.dot(axis);
                (lo.min(d), hi.max(d))
            })
    }

    /// The bounding box.
    pub fn aabb(&self) -> Result<Aabb3> {
        Aabb3::from_points(&self.vertices)
    }

    /// The edges, each once as a corner-index pair `(low, high)`, sorted.
    #[must_use]
    pub fn edges(&self) -> Vec<(usize, usize)> {
        let mut set = BTreeSet::new();
        for f in &self.faces {
            for (k, &a) in f.vertices.iter().enumerate() {
                let b = f.vertices.get((k + 1) % f.vertices.len()).copied().unwrap_or(a);
                if a != b {
                    set.insert((a.min(b), a.max(b)));
                }
            }
        }
        set.into_iter().collect()
    }

    /// The face normals, one per direction up to sign ([`NORMAL_DOT`]), in face order: SAT's face axes.
    #[must_use]
    pub fn face_axes(&self) -> Vec<Vec3> {
        let mut out = Vec::new();
        for f in &self.faces {
            add_axis(&mut out, f.normal);
        }
        out
    }

    /// The edges' unit directions, one per direction up to sign ([`NORMAL_DOT`]): SAT's edge directions.
    #[must_use]
    pub fn edge_directions(&self) -> Vec<Vec3> {
        let mut out = Vec::new();
        for (a, b) in self.edges() {
            if let (Some(p), Some(q)) = (self.vertices.get(a), self.vertices.get(b))
                && let Ok(d) = (*q - *p).normalise()
            {
                add_axis(&mut out, d);
            }
        }
        out
    }
}

/// Adds `d` unless an axis already held is the same up to sign.
pub(crate) fn add_axis(out: &mut Vec<Vec3>, d: Vec3) {
    if out.iter().all(|a| d.dot(*a).abs() < NORMAL_DOT) {
        out.push(d);
    }
}

/// The mean of the points (the origin for none).
pub(crate) fn centroid(points: &[Vec3]) -> Vec3 {
    if points.is_empty() {
        return Vec3::ZERO;
    }
    #[allow(clippy::cast_precision_loss)]
    let n = points.len() as f64;
    points.iter().fold(Vec3::ZERO, |s, p| s + *p) * (1.0 / n)
}

/// Newell's normal of a polygon (its area vector times two), following the corners' order.
fn newell(pts: &[Vec3]) -> Vec3 {
    let mut n = Vec3::ZERO;
    for (k, p) in pts.iter().enumerate() {
        let q = pts.get((k + 1) % pts.len()).copied().unwrap_or(*p);
        n += Vec3::new(
            (p.y - q.y) * (p.z + q.z),
            (p.z - q.z) * (p.x + q.x),
            (p.x - q.x) * (p.y + q.y),
        );
    }
    n
}
