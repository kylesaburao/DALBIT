//! Prepared solids against the plain path, from a fixed seed: overlap_prepared gives overlap_solids' answer (the same
//! verdict, depth and axis within 1e-12, and the same bits for pairs with no block) over random turned blocks, wedges,
//! hulls, prisms and cylinders, overlapping, apart and flush; the bounding-box reject never drops a pair GJK finds
//! deeper than the tolerance; proximity_prepared gives proximity's answer; and the typed errors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::f64::consts::TAU;

use geom::gjk::{Proximity, proximity, proximity_prepared};
use geom::sat::overlap_solids;
use geom::solid::{Ball, Block, Capsule, ConvexHull, Cylinder, Prism, Wedge};
use geom::{Frame, GeomError, Prepared, RowAngles, Solid, Vec2, Vec3, overlap_prepared};

/// Knuth's MMIX LCG constants.
const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
const SEED: u64 = 6_262;
const PAIRS: usize = 4_000;
/// The tolerances the pairs cycle through: none, the generators' usual, and a coarse one.
const TOLS: [f64; 3] = [0.0, 1e-3, 0.05];
/// The least tolerance flush pairs are tested at.
const FLUSH_TOL: f64 = 1e-3;
/// How close the two paths' depths and axes must be.
const SAME: f64 = 1e-12;
/// Slack on GJK's depth for the reject's soundness.
const GJK_SLACK: f64 = 1e-9;
/// Kinds drawn: block, wedge, hull, prism, cylinder.
const KINDS: u64 = 5;
/// A hull's points.
const HULL_POINTS: usize = 10;
/// A prism polygon's most corners.
const PRISM_MAX_CORNERS: usize = 8;

struct Lcg(u64);

impl Lcg {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(LCG_MUL).wrapping_add(LCG_ADD);
        (self.0 >> 11) as f64 / (1u64 << 53) as f64
    }

    fn range(&mut self, lo: f64, hi: f64) -> f64 {
        lo + (hi - lo) * self.next()
    }

    fn point(&mut self, reach: f64) -> Vec3 {
        Vec3::new(
            self.range(-reach, reach),
            self.range(-reach, reach),
            self.range(-reach, reach),
        )
    }

    fn frame(&mut self, reach: f64) -> Frame {
        let angles = RowAngles {
            yaw: self.range(-180.0, 180.0),
            pitch: self.range(-90.0, 90.0),
            roll: self.range(-180.0, 180.0),
        };
        Frame::from_row(self.point(reach), angles)
    }

    fn size(&mut self) -> Vec3 {
        Vec3::new(self.range(0.2, 3.0), self.range(0.2, 3.0), self.range(0.2, 3.0))
    }

    fn solid(&mut self, reach: f64) -> Solid {
        match (self.next() * KINDS as f64) as u64 {
            0 => Solid::Block(Block::new(self.frame(reach), self.size()).unwrap()),
            1 => Solid::Wedge(Wedge::new(self.frame(reach), self.size()).unwrap()),
            2 => {
                let c = self.point(reach);
                let pts: Vec<Vec3> = (0..HULL_POINTS).map(|_| c + self.point(1.2)).collect();
                Solid::Hull(ConvexHull::from_points(&pts).unwrap())
            }
            3 => {
                let (c, r) = (self.point(reach), self.range(0.3, 1.5));
                let n = 3 + (self.next() * (PRISM_MAX_CORNERS - 2) as f64) as usize;
                let turn = self.range(0.0, TAU);
                let ring: Vec<Vec2> = (0..n)
                    .map(|k| {
                        let a = turn + TAU * k as f64 / n as f64;
                        Vec2::new(c.x + r * a.cos(), c.y + r * a.sin())
                    })
                    .collect();
                Solid::Prism(Prism::new(&ring, c.z - self.range(0.1, 1.5), c.z + self.range(0.1, 1.5)).unwrap())
            }
            _ => Solid::Cylinder(Cylinder::new(self.frame(reach), self.range(0.3, 3.0), self.range(0.1, 1.0)).unwrap()),
        }
    }

    /// A block flush against `a` (a block) on one of its faces, sharing its turn.
    fn flush(&mut self, a: &Block) -> Solid {
        let size = self.size();
        let axis = (self.next() * 3.0) as usize;
        let [u, v, w] = a.frame().axes();
        let (dir, reach) = match axis {
            0 => (u, 0.5 * (a.size().x + size.x)),
            1 => (v, 0.5 * (a.size().y + size.y)),
            _ => (w, 0.5 * (a.size().z + size.z)),
        };
        let at = a.frame().position + dir * reach;
        Solid::Block(Block::new(a.frame().moved_to(at), size).unwrap())
    }
}

#[test]
fn overlap_prepared_matches_overlap_solids() {
    let mut rng = Lcg(SEED);
    let (mut overlaps, mut apart, mut rejected) = (0, 0, 0);
    for n in 0..PAIRS {
        let mut tol = TOLS[n % TOLS.len()];
        let a = rng.solid(1.5);
        let b = match &a {
            Solid::Block(block) if n % 4 == 0 => {
                // Flush faces overlap by rounding only: at tol 0 the verdict is the rounding's, so test them above it.
                tol = tol.max(FLUSH_TOL);
                rng.flush(block)
            }
            _ => rng.solid(1.5),
        };
        let (pa, pb) = (Prepared::new(&a).unwrap(), Prepared::new(&b).unwrap());
        let want = overlap_solids(&a, &b, tol).unwrap();
        let got = overlap_prepared(&pa, &pb, tol).unwrap();
        match (want, got) {
            (None, None) => apart += 1,
            (Some(w), Some(g)) => {
                assert!((w.depth - g.depth).abs() <= SAME, "pair {n}: {w:?} {g:?}");
                assert!(w.axis.distance(g.axis) <= SAME, "pair {n}: {w:?} {g:?}");
                overlaps += 1;
            }
            _ => panic!("pair {n} at tol {tol}: overlap_solids {want:?}, overlap_prepared {got:?}"),
        }
        if !pa.is_box() && !pb.is_box() {
            assert_eq!(want, got, "pair {n}: no block, the same bits");
        }
        if pa.bounds_apart(&pb, tol) {
            rejected += 1;
            assert_eq!(got, None);
        }
        if let Proximity::Overlapping(p) = proximity(&a, &b).unwrap()
            && p.depth > tol + GJK_SLACK
        {
            assert!(
                !pa.bounds_apart(&pb, tol),
                "pair {n}: the reject dropped a pair {p:?} deep"
            );
        }
    }
    assert!(overlaps > PAIRS / 4, "{overlaps} overlaps");
    assert!(apart > PAIRS / 10, "{apart} apart");
    assert!(rejected > PAIRS / 20, "{rejected} rejected by bounds");
}

#[test]
fn proximity_prepared_matches_proximity() {
    let mut rng = Lcg(SEED + 1);
    for n in 0..PAIRS / 4 {
        let a = if n % 3 == 0 {
            let c = rng.point(1.5);
            Solid::Capsule(Capsule::new(c, c + rng.point(1.5), rng.range(0.1, 0.8)).unwrap())
        } else if n % 3 == 1 {
            Solid::Ball(Ball::new(rng.point(1.5), rng.range(0.1, 1.5)).unwrap())
        } else {
            rng.solid(1.5)
        };
        let b = rng.solid(1.5);
        let (pa, pb) = (Prepared::new(&a).unwrap(), Prepared::new(&b).unwrap());
        assert_eq!(
            proximity(&a, &b).unwrap(),
            proximity_prepared(&pa, &pb).unwrap(),
            "pair {n}"
        );
        assert_eq!(
            proximity(&b, &a).unwrap(),
            proximity_prepared(&pb, &pa).unwrap(),
            "pair {n} reversed"
        );
    }
}

#[test]
fn errors_are_typed() {
    let ball = Prepared::new(&Solid::Ball(Ball::new(Vec3::ZERO, 1.0).unwrap())).unwrap();
    let block = Prepared::new(&Solid::Block(
        Block::new(Frame::IDENTITY, Vec3::new(1.0, 1.0, 1.0)).unwrap(),
    ))
    .unwrap();
    assert!(!ball.is_faced() && block.is_faced() && block.is_box());
    assert!(matches!(
        overlap_prepared(&ball, &block, 0.0),
        Err(GeomError::NotPolyhedral { .. })
    ));
    assert!(matches!(
        overlap_prepared(&block, &block, -1.0),
        Err(GeomError::InvalidValue { .. })
    ));
    assert!(overlap_prepared(&block, &block, 0.0).unwrap().is_some());
}
