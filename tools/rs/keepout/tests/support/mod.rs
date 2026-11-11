//! Shared helpers for the keepout tests: ids, classes, clearances, boxes and keep-outs, and a tiny seeded LCG (no rand
//! dependency) for the random and shuffled cases.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use geom::solid::Block;
use geom::{Aabb3, Frame, Solid, Vec3};
use graph::NodeId;
use keepout::{Clearance, KeepOut, KeepOutClass};

/// The tool every test id belongs to.
pub const TOOL: &str = "testgen";
/// The section every test id belongs to.
pub const SECTION: &str = "sec";
/// The classes the tests use.
pub const STRUCTURE: &str = "structure";
pub const FIXTURE: &str = "fixture";
/// The clearance constant the tests grow keep-outs by.
pub const CLEAR_NAME: &str = "TEST_CLEAR";
pub const CLEAR: f64 = 0.25;
/// Knuth's MMIX LCG constants.
const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;

/// A seeded LCG.
pub struct Lcg(pub u64);

impl Lcg {
    /// A float in [0, 1) from the state's top 53 bits.
    pub fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(LCG_MUL).wrapping_add(LCG_ADD);
        (self.0 >> 11) as f64 / (1u64 << 53) as f64
    }

    /// A float in [lo, hi).
    pub fn range(&mut self, lo: f64, hi: f64) -> f64 {
        lo + (hi - lo) * self.next()
    }

    /// The items in a shuffled order (Fisher-Yates).
    pub fn shuffled<T: Clone>(&mut self, items: &[T]) -> Vec<T> {
        let mut out = items.to_vec();
        for i in (1..out.len()).rev() {
            let j = (self.next() * (i + 1) as f64) as usize;
            out.swap(i, j.min(i));
        }
        out
    }
}

/// The element id `<TOOL>.<SECTION>.elem.<key>`.
pub fn owner(key: &str) -> NodeId {
    NodeId::new(format!("{TOOL}.{SECTION}.elem.{key}")).unwrap()
}

/// A class.
pub fn class(name: &str) -> KeepOutClass {
    KeepOutClass::new(name).unwrap()
}

/// The test clearance.
pub fn clearance() -> Clearance {
    Clearance::new(CLEAR_NAME, CLEAR).unwrap()
}

/// An axis-aligned block solid centred at `c` of size `s`.
pub fn block(c: Vec3, s: Vec3) -> Solid {
    Solid::Block(Block::new(Frame::IDENTITY.moved_to(c), s).unwrap())
}

/// A keep-out of `class` owned by `key`: the axis-aligned block at `c` of size `s`, grown by the test clearance.
pub fn keep_out(key: &str, class_name: &str, c: Vec3, s: Vec3) -> KeepOut {
    KeepOut::inflated(owner(key), class(class_name), &block(c, s), clearance()).unwrap()
}

/// An axis-aligned box.
pub fn aabb(lo: Vec3, hi: Vec3) -> Aabb3 {
    Aabb3::new(lo, hi).unwrap()
}

/// A random small box keep-out in a 100-stud cube around the origin.
pub fn random_keep_out(rng: &mut Lcg, key: &str, class_name: &str) -> KeepOut {
    let c = Vec3::new(rng.range(-50.0, 50.0), rng.range(-50.0, 50.0), rng.range(-50.0, 50.0));
    let s = Vec3::new(rng.range(0.5, 12.0), rng.range(0.5, 12.0), rng.range(0.5, 12.0));
    keep_out(key, class_name, c, s)
}
