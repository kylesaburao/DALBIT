//! cut_linear's tolerance rule against sat::overlap at the same tolerance: from a fixed seed, every piece it leaves
//! (kept or dropped) of a turned member cut against turned blocks, wedges, hulls, prisms and cylinders overlaps none of
//! them deeper than the tolerance; and by hand, a keep-out face across the member's corner diagonal is cut exactly
//! when SAT finds the member reaching more than the tolerance into it. On every random case `cut_linear_prepared` on the
//! keep-outs prepared gives `cut_linear`'s result exactly.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::f64::consts::{FRAC_1_SQRT_2, FRAC_PI_4, TAU};

use geom::cut::{cut_linear, cut_linear_prepared};
use geom::sat::overlap_solids;
use geom::solid::{Block, ConvexHull, Cylinder, Prism, Wedge};
use geom::{Frame, Mat3, Prepared, RowAngles, Solid, Vec2, Vec3};

/// Knuth's MMIX LCG constants.
const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
const SEED: u64 = 6_263;
const CASES: usize = 1_000;
/// The tolerances the cases cycle through.
const TOLS: [f64; 3] = [1e-3, 0.05, 0.2];
/// The member's length and the most keep-outs per case.
const LENGTH: f64 = 20.0;
const MAX_KEEP_OUTS: usize = 4;
/// Kinds drawn: block, wedge, hull, prism, cylinder.
const KINDS: u64 = 5;
const HULL_POINTS: usize = 10;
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

    fn angles(&mut self) -> RowAngles {
        RowAngles {
            yaw: self.range(-180.0, 180.0),
            pitch: self.range(-90.0, 90.0),
            roll: self.range(-180.0, 180.0),
        }
    }

    fn size(&mut self) -> Vec3 {
        Vec3::new(self.range(0.3, 3.0), self.range(0.3, 3.0), self.range(0.3, 3.0))
    }

    /// A random keep-out centred at `c`.
    fn keep_out(&mut self, c: Vec3) -> Solid {
        let frame = Frame::from_row(c, self.angles());
        match (self.next() * KINDS as f64) as u64 {
            0 => Solid::Block(Block::new(frame, self.size()).unwrap()),
            1 => Solid::Wedge(Wedge::new(frame, self.size()).unwrap()),
            2 => {
                let pts: Vec<Vec3> = (0..HULL_POINTS)
                    .map(|_| c + Vec3::new(self.range(-1.2, 1.2), self.range(-1.2, 1.2), self.range(-1.2, 1.2)))
                    .collect();
                Solid::Hull(ConvexHull::from_points(&pts).unwrap())
            }
            3 => {
                let r = self.range(0.3, 1.5);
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
            _ => Solid::Cylinder(Cylinder::new(frame, self.range(0.3, 3.0), self.range(0.1, 1.0)).unwrap()),
        }
    }
}

#[test]
fn pieces_never_overlap_a_keep_out_deeper_than_the_tolerance() {
    let mut rng = Lcg(SEED);
    let (mut clashed_whole, mut pieces) = (0, 0);
    for case in 0..CASES {
        let tol = TOLS[case % TOLS.len()];
        let frame = Frame::from_row(Vec3::ZERO, rng.angles());
        let member = Block::new(frame, Vec3::new(LENGTH, rng.range(0.1, 1.5), rng.range(0.1, 1.5))).unwrap();
        let count = 1 + (rng.next() * MAX_KEEP_OUTS as f64) as usize;
        let keep_outs: Vec<Solid> = (0..count)
            .map(|_| {
                let at = Vec3::new(rng.range(-8.0, 8.0), rng.range(-1.5, 1.5), rng.range(-1.5, 1.5));
                rng.keep_out(frame.point_to_world(at))
            })
            .collect();
        let whole = Solid::Block(member);
        for k in &keep_outs {
            if overlap_solids(&whole, k, tol).unwrap().is_some() {
                clashed_whole += 1;
            }
        }
        let cut = cut_linear(&member, &keep_outs, 0.0, tol).unwrap();
        let prepared: Vec<Prepared> = keep_outs.iter().map(|k| Prepared::new(k).unwrap()).collect();
        let refs: Vec<&Prepared> = prepared.iter().collect();
        assert_eq!(
            cut_linear_prepared(&member, &refs, 0.0, tol).unwrap(),
            cut,
            "case {case}: prepared"
        );
        for p in cut.kept.iter().chain(&cut.dropped) {
            pieces += 1;
            let piece = Solid::Block(p.block);
            for k in &keep_outs {
                let o = overlap_solids(&piece, k, tol).unwrap();
                assert!(
                    o.is_none(),
                    "case {case} at tol {tol}: piece {:?} overlaps {o:?}",
                    (p.from, p.to)
                );
            }
        }
    }
    assert!(clashed_whole > CASES, "{clashed_whole} keep-outs met the uncut member");
    assert!(pieces > CASES, "{pieces} pieces checked");
}

/// A 10-stud member along x, 1 square, and a keep-out turned 45 degrees about x whose face (normal `-(0, 1, 1) / sqrt
/// 2`) cuts `depth` into the member's corner edge along that diagonal, over x from -1 to 1.
fn corner_case(depth: f64) -> (Block, Solid) {
    let member = Block::new(Frame::IDENTITY, Vec3::new(10.0, 1.0, 1.0)).unwrap();
    let n = Vec3::new(0.0, FRAC_1_SQRT_2, FRAC_1_SQRT_2);
    let half = 2.0;
    let corner = n.dot(Vec3::new(0.0, 0.5, 0.5));
    let frame = Frame {
        position: n * (corner - depth + half),
        rotation: Mat3::rotation_x(FRAC_PI_4),
    };
    let keep = Solid::Block(Block::new(frame, Vec3::new(2.0, 2.0 * half, 2.0 * half)).unwrap());
    (member, keep)
}

#[test]
fn a_keep_out_across_the_corner_is_cut_when_sat_finds_it_deeper_than_the_tolerance() {
    let tol = 0.01;
    // 1.2 tol along the diagonal: SAT finds the member overlapping it, so it is cut over the keep-out's x range.
    let (member, keep) = corner_case(1.2 * tol);
    assert!(overlap_solids(&Solid::Block(member), &keep, tol).unwrap().is_some());
    let cut = cut_linear(&member, std::slice::from_ref(&keep), 0.0, tol).unwrap();
    let &[(lo, hi)] = cut.removed.as_slice() else {
        panic!("{cut:?}")
    };
    assert!(lo < -0.9 && hi > 0.9, "{lo} {hi}");
    for p in &cut.kept {
        assert!(overlap_solids(&Solid::Block(p.block), &keep, tol).unwrap().is_none());
    }
    // 0.8 tol: within the tolerance, so SAT finds no overlap and the member stays whole.
    let (member, keep) = corner_case(0.8 * tol);
    assert!(overlap_solids(&Solid::Block(member), &keep, tol).unwrap().is_none());
    let cut = cut_linear(&member, std::slice::from_ref(&keep), 0.0, tol).unwrap();
    assert!(cut.removed.is_empty() && cut.kept.len() == 1, "{cut:?}");
}
