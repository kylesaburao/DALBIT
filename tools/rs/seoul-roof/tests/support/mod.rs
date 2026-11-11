//! What the joint tests share: the repo, Kit.Detail's joint rules, the rib's section and bars along plan directions.
#![allow(dead_code)]

use std::path::{Path, PathBuf};

use geom::Vec3;
use kit::Kit;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::KitDetail;
use seoul_roof::joint::{Bar, JointRules, Section};

/// The repo's root.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The lattice's joint rules from Kit.Detail.
pub fn rules() -> JointRules {
    let kit = Kit::load(&repo()).unwrap();
    JointRules::from_kit(&KitDetail::load(&kit).unwrap())
}

/// The rib's section (`RIB_W`, `RIB_H`).
pub fn rib() -> Section {
    Section {
        w: RoofDims::RIB_W,
        h: RoofDims::RIB_H,
    }
}

/// Plan up.
pub const UP: Vec3 = Vec3::new(0.0, 0.0, 1.0);

/// A unit plan direction at `deg` from +x.
pub fn dir(deg: f64) -> Vec3 {
    let a = deg.to_radians();
    Vec3::new(a.cos(), a.sin(), 0.0)
}

/// A rib piece from `a` to `b`, its up plan up, as the gate reads it.
pub fn piece(a: Vec3, b: Vec3, sec: Section) -> Bar {
    let d = b - a;
    let len = d.length();
    Bar::part((a + b) * 0.5, d * (1.0 / len), UP, len, sec.w, sec.h)
}

/// Whether `a` and `b` agree within `tol` on every part.
pub fn near(a: Vec3, b: Vec3, tol: f64) -> bool {
    (a - b).length() <= tol
}
