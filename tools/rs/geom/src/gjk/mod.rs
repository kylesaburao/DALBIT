//! The exact distance between two convex solids (GJK through their support functions), and their penetration when they
//! overlap.
//!
//! GJK runs on the solids' cores ([`Solid::core_support`]): a ball is its centre and a capsule its segment, each grown
//! by its radius ([`Solid::margin`]), so their distances are exact; a cylinder uses its exact support. It stops when the
//! lower bound meets the estimate within [`GJK_REL_TOL`] (van den Bergen's test), when a support point repeats, or
//! when the estimate stops shrinking, and errors at [`GJK_MAX_ITER`] iterations.
//!
//! On overlap the depth is the least distance that parts the solids. It is exact for rounded solids whose cores are
//! apart (the radii less the cores' distance) and for two flat-faced solids ([`crate::sat::least_parting`], the least
//! move along a SAT axis). When a cylinder, ball or capsule's core meets the other solid, it is
//! [`crate::sat::least_parting`] over the stand-ins (a cylinder's circumscribed prism, a ball's or capsule's bounding
//! box), flagged not exact.

mod convex;
mod simplex;

use crate::error::{GeomError, Result};
use crate::prepared::Prepared;
use crate::sat::least_parting;
use crate::solid::Solid;
use crate::vec::Vec3;
use convex::Convex;
use simplex::{Vertex, nearest};

/// Stop when `|v|^2 - v . w <= GJK_REL_TOL * |v|^2` (the lower bound within this share of the estimate).
pub const GJK_REL_TOL: f64 = 1e-12;
/// The most GJK iterations before [`GeomError::NoConvergence`].
pub const GJK_MAX_ITER: usize = 256;
/// Cores closer than this share of the pair's size meet (their distance is 0).
pub const GJK_TOUCH_REL: f64 = 1e-12;
/// The least size a pair counts as for [`GJK_TOUCH_REL`], studs, so tiny solids keep an absolute floor.
pub const GJK_MIN_SCALE: f64 = 1.0;

/// Two solids apart: their least distance and the nearest point of each.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Separation {
    /// The least distance (above 0).
    pub distance: f64,
    /// The point of a nearest b.
    pub point_a: Vec3,
    /// The point of b nearest a.
    pub point_b: Vec3,
}

/// Two solids touching or overlapping.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Penetration {
    /// How deep (0 when they only touch).
    pub depth: f64,
    /// The unit axis along which moving b by `depth` parts them, from a toward b.
    pub axis: Vec3,
    /// Whether `depth` is exact (module doc).
    pub exact: bool,
}

/// How two solids stand.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Proximity {
    /// Apart.
    Apart(Separation),
    /// Touching or overlapping.
    Overlapping(Penetration),
}

/// The least distance between two solids, 0 when they touch or overlap (as `seoul_roof_checks.convex_distance`).
pub fn distance(a: &Solid, b: &Solid) -> Result<f64> {
    Ok(match proximity(a, b)? {
        Proximity::Apart(s) => s.distance,
        Proximity::Overlapping(_) => 0.0,
    })
}

/// How two solids stand: apart (distance and nearest points) or overlapping (depth and axis).
pub fn proximity(a: &Solid, b: &Solid) -> Result<Proximity> {
    proximity_of(a, b)
}

/// [`proximity`] of two prepared solids, reading the bounds, supports and stand-in polyhedra they hold: the same answer
/// with nothing rebuilt per call.
pub fn proximity_prepared(a: &Prepared, b: &Prepared) -> Result<Proximity> {
    proximity_of(a, b)
}

/// [`proximity`] over anything GJK can read.
fn proximity_of<A: Convex, B: Convex>(a: &A, b: &B) -> Result<Proximity> {
    let (ba, bb) = (a.bounds()?, b.bounds()?);
    let scale = GJK_MIN_SCALE.max(ba.size().length() + bb.size().length());
    let touch = GJK_TOUCH_REL * scale;
    let margin = a.margin() + b.margin();
    let start = ba.centre() - bb.centre();
    match cores(a, b, start, touch)? {
        Some((v, pa, pb)) => {
            let gap = v.length();
            let n = v * (1.0 / gap);
            if gap - margin > touch {
                let s = Separation {
                    distance: gap - margin,
                    point_a: pa - n * a.margin(),
                    point_b: pb + n * b.margin(),
                };
                return Ok(Proximity::Apart(s));
            }
            Ok(Proximity::Overlapping(Penetration {
                depth: (margin - gap).max(0.0),
                axis: -n,
                exact: true,
            }))
        }
        None => {
            let (pa, pb) = (a.holding()?, b.holding()?);
            let o = least_parting(&pa, &pb).ok_or(GeomError::Degenerate { what: "gjk::proximity" })?;
            let exact = a.exact() && b.exact();
            Ok(Proximity::Overlapping(Penetration {
                depth: o.depth.max(0.0),
                axis: o.axis,
                exact,
            }))
        }
    }
}

/// GJK on the cores: `Some((v, pa, pb))` with `v = pa - pb` the nearest point of the cores' difference to the origin
/// (longer than `touch`), or `None` when the cores meet.
fn cores<A: Convex, B: Convex>(a: &A, b: &B, start: Vec3, touch: f64) -> Result<Option<(Vec3, Vec3, Vec3)>> {
    let support = |d: Vec3| {
        let (pa, pb) = (a.core_support(d), b.core_support(-d));
        Vertex {
            w: pa - pb,
            a: pa,
            b: pb,
        }
    };
    let first = if start.length_squared() > 0.0 { start } else { Vec3::X };
    let mut simplex = vec![support(-first)];
    let mut last = f64::INFINITY;
    for _ in 0..GJK_MAX_ITER {
        let near = nearest(&simplex);
        let v = near.point;
        let vv = v.length_squared();
        if near.inside || vv <= touch * touch {
            return Ok(None);
        }
        let witness = || {
            let pa = near.simplex.iter().fold(Vec3::ZERO, |s, (x, t)| s + x.a * *t);
            let pb = near.simplex.iter().fold(Vec3::ZERO, |s, (x, t)| s + x.b * *t);
            Some((pa - pb, pa, pb))
        };
        simplex = near.simplex.iter().map(|(x, _)| *x).collect();
        let w = support(-v);
        let repeat = simplex.iter().any(|x| x.w == w.w);
        if vv - v.dot(w.w) <= GJK_REL_TOL * vv || repeat || vv >= last {
            return Ok(witness());
        }
        last = vv;
        simplex.push(w);
    }
    Err(GeomError::NoConvergence {
        what: "gjk",
        iterations: GJK_MAX_ITER,
    })
}
