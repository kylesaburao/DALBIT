//! cut_linear at arbitrary turns, checked independently of its slice SAT: for turned members and turned block and
//! wedge keep-outs from a fixed seed, a thin slice of the member just outside each removed interval's end is apart
//! from the keep-out (GJK distance above 0) and one just inside meets it (distance 0); and `cut_linear_prepared` on the
//! keep-out prepared gives `cut_linear`'s result exactly.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::cut::{cut_linear, cut_linear_prepared};
use geom::gjk::distance;
use geom::solid::{Block, Wedge};
use geom::{Frame, Prepared, RowAngles, Solid, Vec3};

const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
const SEED: u64 = 6_200;
const CASES: usize = 200;
/// The test slice's length and how far its centre sits from an interval's end, studs.
const THIN: f64 = 1e-5;
const STEP: f64 = 1e-3;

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
}

/// The member's slice of length THIN centred at parameter `t`.
fn slice(member: &Block, t: f64) -> Solid {
    let f = member.frame();
    let at = f.point_to_world(Vec3::new(t, 0.0, 0.0));
    Solid::Block(Block::new(f.moved_to(at), Vec3::new(THIN, member.size().y, member.size().z)).unwrap())
}

#[test]
fn removed_interval_ends_are_where_the_slice_meets_the_keep_out() {
    let mut rng = Lcg(SEED);
    let mut ends_checked = 0;
    for _ in 0..CASES {
        let member_frame = Frame::from_row(Vec3::ZERO, rng.angles());
        let member = Block::new(member_frame, Vec3::new(20.0, rng.range(0.1, 1.0), rng.range(0.1, 1.0))).unwrap();
        let along = member_frame.point_to_world(Vec3::new(
            rng.range(-6.0, 6.0),
            rng.range(-1.0, 1.0),
            rng.range(-1.0, 1.0),
        ));
        let size = Vec3::new(rng.range(0.3, 3.0), rng.range(0.3, 3.0), rng.range(0.3, 3.0));
        let frame = Frame::from_row(along, rng.angles());
        let keep = if rng.next() < 0.5 {
            Solid::Block(Block::new(frame, size).unwrap())
        } else {
            Solid::Wedge(Wedge::new(frame, size).unwrap())
        };
        let cut = cut_linear(&member, std::slice::from_ref(&keep), 0.0, 0.0).unwrap();
        let prepared = Prepared::new(&keep).unwrap();
        assert_eq!(cut_linear_prepared(&member, &[&prepared], 0.0, 0.0).unwrap(), cut);
        let mut whole = 0.0;
        for p in cut.kept.iter().chain(&cut.dropped) {
            whole += p.to - p.from;
        }
        for &(lo, hi) in &cut.removed {
            whole += hi - lo;
            if hi - lo > 2.0 * STEP {
                assert!(
                    distance(&slice(&member, lo + STEP), &keep).unwrap() == 0.0,
                    "inside lo {lo}"
                );
                assert!(
                    distance(&slice(&member, hi - STEP), &keep).unwrap() == 0.0,
                    "inside hi {hi}"
                );
            }
            if lo > -10.0 + STEP {
                assert!(
                    distance(&slice(&member, lo - STEP), &keep).unwrap() > 0.0,
                    "outside lo {lo}"
                );
                ends_checked += 1;
            }
            if hi < 10.0 - STEP {
                assert!(
                    distance(&slice(&member, hi + STEP), &keep).unwrap() > 0.0,
                    "outside hi {hi}"
                );
                ends_checked += 1;
            }
        }
        if cut.removed.is_empty() {
            // Not cut: no slice along the member meets the keep-out.
            assert!(distance(&Solid::Block(member), &keep).unwrap() > 0.0 || touching(&member, &keep));
        }
        assert!(
            (whole - 20.0).abs() < 1e-9,
            "the pieces and the removed intervals cover the member"
        );
    }
    assert!(ends_checked > CASES / 2, "{ends_checked} ends checked");
}

/// Whether the member and keep-out only touch (distance 0 though no interval was removed).
fn touching(member: &Block, keep: &Solid) -> bool {
    match geom::gjk::proximity(&Solid::Block(*member), keep).unwrap() {
        geom::gjk::Proximity::Overlapping(p) => p.depth < 1e-9,
        geom::gjk::Proximity::Apart(_) => true,
    }
}
