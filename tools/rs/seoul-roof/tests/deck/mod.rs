//! The deck's test inputs (package P16): the Shell from the rib parts oracle's seats (`tests/fixtures/ribparts.json`),
//! Kit.Detail's deck rules, and the committed Roof page through the shared reader ([`roof_page`]): its keep-outs
//! (`structure`, `lattice`, `node`, and `skin-inner` grown by `COPLANAR_SET`), the Python's deck boards by sourceId (the
//! oracle) and the ribs' parts.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

#[path = "../support/roof_page.rs"]
pub mod roof_page;

use std::collections::BTreeMap;

use geom::Vec2;
use keepout::{KeepOut, Registry};
use kit::Kit;
use seoul_core::consts::kit_refs::KitDetail;
use seoul_core::facts::shell::{Seat, ShellData, ShellParams};
use seoul_core::rows::Part;
use seoul_roof::deck::consts::DeckRules;
use seoul_roof::names::rows::source::{DECK, RIB};
use seoul_roofshell::build_shell;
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

/// The deck's rules from Kit.Detail.
pub fn rules() -> DeckRules {
    let kit = Kit::load(&repo()).unwrap();
    let d = KitDetail::load(&kit).unwrap();
    DeckRules {
        seam_w: d.seam_w.value,
        joint_tol: d.joint_tol.value,
        coplanar_set: d.coplanar_set.value,
        pen_tol: d.coplanar_tol.value,
        joint_aspect: d.joint_aspect.value,
    }
}

/// The page's rows, read and classed.
pub struct Page {
    /// The keep-outs, one list per class of [`roof_page::CLASSES`].
    pub keep_outs: Vec<Vec<KeepOut>>,
    /// The Python's deck parts by board sourceId.
    pub boards: BTreeMap<String, Vec<Part>>,
    /// The ribs' parts (the cover's rib tops), by sourceId.
    pub ribs: Vec<Part>,
}

impl Page {
    /// The keep-outs as one registry.
    pub fn registry(&self) -> Registry {
        roof_page::registry(&self.keep_outs)
    }
}

/// Reads the committed Roof page (module doc).
pub fn page(rules: &DeckRules) -> Page {
    let rows = roof_page::rows();
    let parts = |kind: &str| roof_page::by_source(&rows, &[kind]);
    let boards = parts(DECK)
        .into_iter()
        .map(|(sid, ps)| (sid, ps.into_iter().map(|(p, _)| p).collect()))
        .collect();
    let ribs = parts(RIB).into_values().flatten().map(|(p, _)| p).collect();
    Page {
        keep_outs: roof_page::keep_outs(&rows, rules.coplanar_set),
        boards,
        ribs,
    }
}

/// A board sourceId's run: (lobe, pass, bay).
pub fn run_of(sid: &str) -> (u32, u32, u32) {
    let f: Vec<u32> = sid.rsplit('.').skip(1).take(3).map(|s| s.parse().unwrap()).collect();
    (f[2], f[1], f[0])
}
