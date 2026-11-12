//! The skin's test inputs (package P15): the Shell from the rib parts oracle's seats (`tests/fixtures/ribparts.json`),
//! the skin's rules from Kit.Detail, the Python's lobe domain (`_lobe_poly`: tower-edge points moved `tower_set`
//! toward the root except near a spine foot, then the spine set-back) and its caps' outline, and the committed Roof
//! page ([`roof_page`]): its skin rows by sourceId and its members and ribs as the keep-outs the skin lifts over.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

#[path = "../support/roof_page.rs"]
pub mod roof_page;

use std::collections::BTreeMap;

use geom::Vec2;
use geom::pymath::dist;
use keepout::KeepOut;
use kit::Kit;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::KitDetail;
use seoul_core::facts::shell::{Seat, ShellData, ShellParams};
use seoul_core::rows::Part;
use seoul_roof::lattice::lines::lobe_bounds;
use seoul_roof::skin::consts::{CAP_W, EPS, SkinRules};
use seoul_roof::skin::courses::off_spines;
use seoul_roofshell::{Sector, ShellEval, build_shell};
use serde_json::Value;

pub use roof_page::repo;

/// The rib parts dump's committed sample (its seats and params make the Shell).
pub const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/ribparts.json");

/// The Shell from the fixture's seats.
pub fn shell() -> ShellData {
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(FIXTURE).unwrap()).unwrap();
    let root: Vec2 = serde_json::from_value(dump["root"].clone()).unwrap();
    let params: ShellParams = serde_json::from_value(dump["params"].clone()).unwrap();
    let seats: Vec<Seat> = serde_json::from_value(dump["seats"].clone()).unwrap();
    build_shell(root, seats, params).unwrap()
}

/// The skin's rules from Kit.Detail.
pub fn rules() -> SkinRules {
    let d = KitDetail::load(&Kit::load(&repo()).unwrap()).unwrap();
    SkinRules {
        coplanar_set: d.coplanar_set.value,
        coplanar_tol: d.coplanar_tol.value,
        joint_tol: d.joint_tol.value,
        joint_aspect: d.joint_aspect.value,
    }
}

/// `_off_towers`: the points on a tower edge moved `tower_set` toward the root, those within twice CAP_W of a foot
/// as they are.
pub fn off_towers(s: &ShellData, r: &SkinRules, poly: &[Vec2], feet: &[Vec2]) -> Vec<Vec2> {
    poly.iter()
        .map(|&p| {
            let rr = dist(p, s.root);
            let tower = matches!(s.sector(s.bearing(p)).unwrap(), Sector::Tower { .. });
            if rr > EPS && tower && feet.iter().all(|f| dist(p, *f) > 2.0 * CAP_W) {
                p + (s.root - p) * (r.tower_set() / rr)
            } else {
                p
            }
        })
        .collect()
}

/// The Python's lobe domain (`_lobe_poly`).
pub fn python_poly(s: &ShellData, k: usize, r: &SkinRules) -> Vec<Vec2> {
    let feet: Vec<Vec2> = (0..s.seats.len()).map(|i| s.spine_foot(i).unwrap()).collect();
    let bounds = lobe_bounds(s, k, RoofDims::EDGE_SAMPLES as usize).unwrap();
    let pts: Vec<Vec2> = bounds.iter().map(|b| b.a).collect();
    off_spines(s, k, &off_towers(s, r, &pts, &feet), r).unwrap()
}

/// The Python's caps' outline (`_caps`: the whole outline off the tower edges, no foot left as it is).
pub fn python_outline(s: &ShellData, r: &SkinRules) -> Vec<Vec2> {
    off_towers(s, r, &s.outline(RoofDims::EDGE_SAMPLES as usize).unwrap(), &[])
}

/// The page's skin parts by sourceId, each with its Meta component.
pub fn page_skin() -> BTreeMap<String, Vec<(Part, String)>> {
    roof_page::by_source(&roof_page::rows(), &roof_page::PLATES)
}

/// The page's members (`structure`) and ribs (`lattice`), the keep-outs the skin lifts over.
pub fn page_keep_outs() -> Vec<KeepOut> {
    let mut lists = roof_page::keep_outs(&roof_page::rows(), 0.0);
    lists.truncate(2);
    lists.concat()
}
