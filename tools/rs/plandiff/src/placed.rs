//! A part made ready to match: its canonical size, its characteristic points and bounds, and the measures between two
//! matched parts.
//!
//! The measures compare solids, not row encodings, so a part written another way that builds the same solid shows no
//! change: a block's size key is its sorted extents and its points its 8 corners (a block turned 180 degrees, or
//! written with `sx` and `sy` swapped and a quarter turn, has the same corners); a wedge's are its size and 6 corners;
//! a cylinder's its length and diameter and its two cap centres (a roll about its axis changes nothing); a ball's its
//! diameter and centre.

use geom::solid::{Ball, Block, Cylinder, Wedge};
use geom::{Aabb3, Mat3, Milli, Vec3};

use crate::part::{Part, Shape};
use crate::{EPS, MATCH_RADIUS, SIZE_TOL};

/// A size key's entries (a block's three extents; fewer used by the other shapes, the rest 0).
pub(crate) const KEY_LEN: usize = 3;
/// The most characteristic points a shape has (a block's corners).
const MAX_POINTS: usize = 8;
/// An exact-match signature's entries: the size key, then the sorted points' coordinates, all on the lattice.
pub(crate) const SIGNATURE_LEN: usize = KEY_LEN + MAX_POINTS * 3;
/// Half of a length (a centre to an end).
const HALF: f64 = 0.5;
/// A turn by half a revolution, degrees: a cylinder's axis read either way is the same axis.
const HALF_TURN_DEG: f64 = 180.0;

/// An exact-match signature (on the lattice, so equal solids give equal signatures).
pub(crate) type Signature = [i64; SIGNATURE_LEN];

/// One part ready to match.
#[derive(Clone, Debug)]
pub(crate) struct Placed {
    /// The index of its base part in its plan's parts (a joined part's earliest piece).
    pub source: usize,
    /// The parts it spans: 1, or a joined part's pieces.
    pub pieces: usize,
    /// Its element's index in the diff's element list.
    pub element: usize,
    /// Its (shape, finish) group's index: parts only match inside a group.
    pub group: usize,
    /// Its shape.
    pub shape: Shape,
    /// Its centre.
    pub centre: Vec3,
    /// Its rotation (columns `u`, `v`, `w`).
    pub rotation: Mat3,
    /// Its size `(sx, sy, sz)`.
    pub size: Vec3,
    /// Its canonical size (module doc).
    pub key: [f64; KEY_LEN],
    /// Its characteristic points (module doc).
    pub points: Vec<Vec3>,
    /// Its bounding box.
    pub aabb: Aabb3,
    /// How far its centre may move and still match: [`MATCH_RADIUS`], or half its longest extent when that is more.
    pub radius: f64,
}

impl Placed {
    /// `part` ready to match; an error when it isn't a solid (a size not positive, a value not finite).
    pub(crate) fn new(part: &Part, source: usize, pieces: usize, element: usize, group: usize) -> geom::Result<Self> {
        let (frame, size) = (part.frame, part.size);
        let (key, points, aabb) = match part.shape {
            Shape::Block => {
                let mut key = [size.x, size.y, size.z];
                key.sort_by(f64::total_cmp);
                let points = Block::new(frame, size)?.corners();
                let aabb = Aabb3::from_points(&points)?;
                (key, points, aabb)
            }
            Shape::Wedge => {
                let points = Wedge::new(frame, size)?.corners();
                let aabb = Aabb3::from_points(&points)?;
                ([size.x, size.y, size.z], points, aabb)
            }
            Shape::Cylinder | Shape::Ring => {
                let solid = Cylinder::from_row(frame, size)?;
                let half = frame.axes()[0] * (size.x * HALF);
                let points = vec![frame.position - half, frame.position + half];
                ([size.x, size.y.min(size.z), 0.0], points, solid.aabb()?)
            }
            Shape::Ball => {
                let solid = Ball::new(frame.position, size.x * HALF)?;
                ([size.x, 0.0, 0.0], vec![frame.position], solid.aabb()?)
            }
        };
        let longest = key.iter().copied().fold(0.0, f64::max);
        Ok(Self {
            source,
            pieces,
            element,
            group,
            shape: part.shape,
            centre: frame.position,
            rotation: frame.rotation,
            size,
            key,
            points,
            aabb,
            radius: MATCH_RADIUS.max(longest * HALF),
        })
    }

    /// The exact-match signature: the size key and the sorted points, each on the lattice.
    pub(crate) fn signature(&self) -> geom::Result<Signature> {
        let mut out = [0i64; SIGNATURE_LEN];
        for (slot, v) in out.iter_mut().zip(self.key) {
            *slot = Milli::from_f64(v)?.0;
        }
        let mut points = Vec::with_capacity(self.points.len());
        for p in &self.points {
            points.push([
                Milli::from_f64(p.x)?.0,
                Milli::from_f64(p.y)?.0,
                Milli::from_f64(p.z)?.0,
            ]);
        }
        points.sort_unstable();
        for (slot, v) in out.iter_mut().skip(KEY_LEN).zip(points.iter().flatten()) {
            *slot = *v;
        }
        Ok(out)
    }

    /// Whether `other` may match this part: the same group and every size-key entry within [`SIZE_TOL`].
    pub(crate) fn compatible(&self, other: &Self) -> bool {
        self.group == other.group && self.size_change(other) <= SIZE_TOL + EPS
    }

    /// The largest difference between the two size keys, studs.
    pub(crate) fn size_change(&self, other: &Self) -> f64 {
        self.key
            .iter()
            .zip(other.key)
            .map(|(a, b)| (a - b).abs())
            .fold(0.0, f64::max)
    }

    /// How far the solid moved as a whole: the symmetric Hausdorff distance between the two point sets, studs (0 for a
    /// part that only changed its encoding).
    pub(crate) fn shape_shift(&self, other: &Self) -> f64 {
        self.shape_shift_by(other, Vec3::ZERO)
    }

    /// [`Placed::shape_shift`] with this part first translated by `t`.
    pub(crate) fn shape_shift_by(&self, other: &Self, t: Vec3) -> f64 {
        let moved: Vec<Vec3> = self.points.iter().map(|p| *p + t).collect();
        directed(&moved, &other.points).max(directed(&other.points, &moved))
    }

    /// The turn between the two solids, degrees: the least turn that carries one onto the other's orientation, over the
    /// shape's own symmetries (a block's sign-and-axis relabellings whose sizes agree, a cylinder's axis either way, a
    /// ball's every turn).
    pub(crate) fn rotation_change(&self, other: &Self) -> f64 {
        let a = &self.rotation;
        let b = &other.rotation;
        match self.shape {
            Shape::Ball => 0.0,
            Shape::Cylinder | Shape::Ring => {
                let cos = a.column(0).dot(b.column(0)).clamp(-1.0, 1.0);
                let deg = cos.acos().to_degrees();
                deg.min(HALF_TURN_DEG - deg)
            }
            Shape::Wedge => turn(a, b, [0, 1, 2], [1.0; 3]),
            Shape::Block => {
                let sa = self.size.to_array();
                let sb = other.size.to_array();
                let mut best = f64::INFINITY;
                for (perm, perm_sign) in PERMUTATIONS {
                    let fits = (0..3).all(|j| (sa[perm[j]] - sb[j]).abs() <= SIZE_TOL + EPS);
                    if !fits {
                        continue;
                    }
                    for signs in SIGNS {
                        if perm_sign * signs[0] * signs[1] * signs[2] > 0.0 {
                            best = best.min(turn(a, b, perm, signs));
                        }
                    }
                }
                // Matched parts' sizes always fit some relabelling (`compatible`); the plain turn stands in otherwise.
                if best.is_finite() {
                    best
                } else {
                    turn(a, b, [0, 1, 2], [1.0; 3])
                }
            }
        }
    }
}

/// The six orderings of three axes, each with its sign.
const PERMUTATIONS: [([usize; 3], f64); 6] = [
    ([0, 1, 2], 1.0),
    ([1, 2, 0], 1.0),
    ([2, 0, 1], 1.0),
    ([0, 2, 1], -1.0),
    ([2, 1, 0], -1.0),
    ([1, 0, 2], -1.0),
];

/// The eight sign choices on three axes.
const SIGNS: [[f64; 3]; 8] = [
    [1.0, 1.0, 1.0],
    [1.0, 1.0, -1.0],
    [1.0, -1.0, 1.0],
    [1.0, -1.0, -1.0],
    [-1.0, 1.0, 1.0],
    [-1.0, 1.0, -1.0],
    [-1.0, -1.0, 1.0],
    [-1.0, -1.0, -1.0],
];

/// The turn, degrees, from `a` relabelled (its axis `perm[j]`, times `signs[j]`, as axis `j`) to `b`.
fn turn(a: &Mat3, b: &Mat3, perm: [usize; 3], signs: [f64; 3]) -> f64 {
    let trace: f64 = (0..3).map(|j| signs[j] * a.column(perm[j]).dot(b.column(j))).sum();
    ((trace - 1.0) * HALF).clamp(-1.0, 1.0).acos().to_degrees()
}

/// The farthest any point of `from` lies from its nearest point of `to`.
fn directed(from: &[Vec3], to: &[Vec3]) -> f64 {
    from.iter()
        .map(|p| to.iter().map(|q| p.distance(*q)).fold(f64::INFINITY, f64::min))
        .fold(0.0, f64::max)
}
