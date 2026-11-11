//! GJK against an independent brute force at arbitrary turns: flat-faced pairs (blocks and wedges) from a fixed seed,
//! compared with `seoul_roof_checks.convex_distance`'s method written out here (every corner to every face, every
//! edge to every edge); a turned cylinder bracketed by its circumscribed prism; and the parting depth under
//! containment.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::f64::consts::PI;

use geom::gjk::{Proximity, distance, proximity};
use geom::solid::{Block, CYLINDER_FACETS, ConvexHull, Cylinder, Polyhedron, Wedge};
use geom::{Frame, RowAngles, Solid, Vec3};

/// Knuth's MMIX LCG constants.
const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
const SEED: u64 = 62;
const PAIRS: usize = 400;
const EPS: f64 = 1e-7;

struct Lcg(u64);

impl Lcg {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(LCG_MUL).wrapping_add(LCG_ADD);
        (self.0 >> 11) as f64 / (1u64 << 53) as f64
    }

    fn range(&mut self, lo: f64, hi: f64) -> f64 {
        lo + (hi - lo) * self.next()
    }

    fn frame(&mut self, reach: f64) -> Frame {
        let position = Vec3::new(
            self.range(-reach, reach),
            self.range(-reach, reach),
            self.range(-reach, reach),
        );
        let angles = RowAngles {
            yaw: self.range(-180.0, 180.0),
            pitch: self.range(-90.0, 90.0),
            roll: self.range(-180.0, 180.0),
        };
        Frame::from_row(position, angles)
    }

    fn size(&mut self) -> Vec3 {
        Vec3::new(self.range(0.2, 3.0), self.range(0.2, 3.0), self.range(0.2, 3.0))
    }

    fn solid(&mut self, reach: f64) -> Solid {
        let (frame, size) = (self.frame(reach), self.size());
        if self.next() < 0.5 {
            Solid::Block(Block::new(frame, size).unwrap())
        } else {
            Solid::Wedge(Wedge::new(frame, size).unwrap())
        }
    }
}

fn point_segment(p: Vec3, a: Vec3, b: Vec3) -> f64 {
    let d = b - a;
    let t = ((p - a).dot(d) / d.length_squared()).clamp(0.0, 1.0);
    p.distance(a + d * t)
}

/// Ericson's clamped closest points of two segments.
fn segment_segment(p1: Vec3, q1: Vec3, p2: Vec3, q2: Vec3) -> f64 {
    let (d1, d2, r) = (q1 - p1, q2 - p2, p1 - p2);
    let (a, e, f) = (d1.length_squared(), d2.length_squared(), d2.dot(r));
    let (c, b) = (d1.dot(r), d1.dot(d2));
    let denom = a * e - b * b;
    let mut s = if denom > 0.0 {
        ((b * f - c * e) / denom).clamp(0.0, 1.0)
    } else {
        0.0
    };
    let mut t = (b * s + f) / e;
    if t < 0.0 {
        t = 0.0;
        s = (-c / a).clamp(0.0, 1.0);
    } else if t > 1.0 {
        t = 1.0;
        s = ((b - c) / a).clamp(0.0, 1.0);
    }
    (p1 + d1 * s).distance(p2 + d2 * t)
}

fn point_face(p: Vec3, poly: &Polyhedron, face: usize) -> f64 {
    let f = &poly.faces()[face];
    let pts: Vec<Vec3> = f.vertices.iter().map(|&i| poly.vertices()[i]).collect();
    let d = f.normal.dot(p) - f.offset;
    let q = p - f.normal * d;
    let n = pts.len();
    let inside = (0..n).all(|k| (pts[(k + 1) % n] - pts[k]).cross(q - pts[k]).dot(f.normal) >= -1e-12);
    if inside {
        d.abs()
    } else {
        (0..n)
            .map(|k| point_segment(p, pts[k], pts[(k + 1) % n]))
            .fold(f64::INFINITY, f64::min)
    }
}

/// The least distance between two apart convex polyhedra: corner to face, or edge to edge.
fn brute(a: &Polyhedron, b: &Polyhedron) -> f64 {
    let mut best = f64::INFINITY;
    for (x, y) in [(a, b), (b, a)] {
        for p in x.vertices() {
            for f in 0..y.faces().len() {
                best = best.min(point_face(*p, y, f));
            }
        }
    }
    for (i, j) in a.edges() {
        for (k, l) in b.edges() {
            let (va, vb) = (a.vertices(), b.vertices());
            best = best.min(segment_segment(va[i], va[j], vb[k], vb[l]));
        }
    }
    best
}

#[test]
fn flat_faced_pairs_match_brute_force() {
    let mut rng = Lcg(SEED);
    let (mut apart, mut overlapping) = (0, 0);
    for _ in 0..PAIRS {
        let (a, b) = (rng.solid(2.0), rng.solid(2.0));
        let (pa, pb) = (a.polyhedron().unwrap(), b.polyhedron().unwrap());
        match proximity(&a, &b).unwrap() {
            Proximity::Apart(s) => {
                apart += 1;
                let want = brute(&pa, &pb);
                assert!((s.distance - want).abs() < EPS, "{a:?} {b:?}: {} vs {want}", s.distance);
                assert!((s.point_a.distance(s.point_b) - s.distance).abs() < EPS);
            }
            Proximity::Overlapping(o) => {
                overlapping += 1;
                assert!(o.exact && o.depth >= 0.0);
                // Moving b by the depth along the axis leaves them only touching.
                let moved = match &b {
                    Solid::Block(k) => Solid::Block(
                        Block::new(k.frame().moved_to(k.frame().position + o.axis * o.depth), k.size()).unwrap(),
                    ),
                    Solid::Wedge(k) => Solid::Wedge(
                        Wedge::new(k.frame().moved_to(k.frame().position + o.axis * o.depth), k.size()).unwrap(),
                    ),
                    _ => unreachable!(),
                };
                let after = proximity(&a, &moved).unwrap();
                let left = match after {
                    Proximity::Apart(s) => -s.distance,
                    Proximity::Overlapping(p) => p.depth,
                };
                assert!(left.abs() < EPS, "{a:?} {b:?} {o:?}: {after:?}");
            }
        }
    }
    assert!(
        apart > PAIRS / 4 && overlapping > PAIRS / 10,
        "{apart} apart, {overlapping} overlapping"
    );
}

#[test]
fn a_turned_cylinder_is_bracketed_by_its_prism() {
    let mut rng = Lcg(SEED + 1);
    for _ in 0..PAIRS / 4 {
        let block = Solid::Block(Block::new(rng.frame(1.0), rng.size()).unwrap());
        let (length, radius) = (rng.range(0.5, 4.0), rng.range(0.2, 1.5));
        let mut frame = rng.frame(1.0);
        frame.position += Vec3::new(6.0, 0.0, 0.0);
        let cyl = Cylinder::new(frame, length, radius).unwrap();
        let prism = Solid::Hull(ConvexHull::from_polyhedron(cyl.polyhedron().unwrap()));
        let exact = distance(&block, &Solid::Cylinder(cyl)).unwrap();
        let lower = distance(&block, &prism).unwrap();
        let over = radius / (PI / CYLINDER_FACETS as f64).cos() - radius;
        assert!(
            exact >= lower - EPS && exact <= lower + over + EPS,
            "{lower} <= {exact} <= {lower} + {over}"
        );
    }
}

#[test]
fn containment_depth_is_the_parting_distance() {
    // A 0.5 cube at (0.5, 0, 0) inside the 2-stud cube: it leaves soonest along +x, 1 - (0.5 - 0.25) = 0.75.
    let a = Solid::Block(Block::new(Frame::IDENTITY, Vec3::new(2.0, 2.0, 2.0)).unwrap());
    let b = Solid::Block(
        Block::new(
            Frame::IDENTITY.moved_to(Vec3::new(0.5, 0.0, 0.0)),
            Vec3::new(0.5, 0.5, 0.5),
        )
        .unwrap(),
    );
    let Proximity::Overlapping(o) = proximity(&a, &b).unwrap() else {
        panic!()
    };
    assert!(
        (o.depth - 0.75).abs() < EPS && o.axis.distance(Vec3::X) < EPS && o.exact,
        "{o:?}"
    );
}
