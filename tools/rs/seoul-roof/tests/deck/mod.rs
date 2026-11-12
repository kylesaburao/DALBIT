//! The deck's test inputs (package P16): the Shell from the rib parts oracle's seats (`tests/fixtures/ribparts.json`),
//! Kit.Detail's deck rules, and the committed Roof pages' rows (`studio/context/SeoulPlanRoof*.luau`, read through
//! `seoul_core::decode`) classed by sourceId into the keep-outs the deck reads: the members' rows (spines, the crown,
//! mouths, returns, tower edges; never the spine lights) as `structure`, the ribs' as `lattice`, the nodes' as `node`,
//! and each skin plate (courses, spine caps, the crown cap) grown by `COPLANAR_SET` as `skin-inner`; and the Python's
//! deck boards by sourceId, the oracle.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::Path;

use geom::{Solid, Vec2};
use graph::NodeId;
use keepout::{Clearance, KeepOut, KeepOutClass, Registry};
use kit::Kit;
use seoul_core::consts::kit_refs::KitDetail;
use seoul_core::decode::read_section;
use seoul_core::facts::shell::{Seat, ShellData, ShellParams};
use seoul_core::rows::Part;
use seoul_roof::deck::consts::DeckRules;
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{CONTACT, LATTICE, NODE, SKIN_INNER, STRUCTURE, class, row};
use seoul_roof::names::rows::{HOUSE_ROOF, source};
use seoul_roof::peers::rows::solid_of;
use seoul_roof::ribs::reads::REGISTRY_CELL;
use seoul_roofshell::build_shell;
use serde_json::Value;

/// The rib parts dump's committed sample (its seats and params make the Shell).
pub const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/ribparts.json");
/// The pages' folder under the repo.
pub const PAGES: &str = "studio/context";
/// The Roof's section key.
pub const ROOF: &str = "Roof";

/// The sourceId kinds of the members' rows (`structure`).
const MEMBERS: [&str; 5] = [
    source::SPINE,
    source::SPINE_CROWN,
    source::MOUTH_EDGE,
    source::TOWER_EDGE,
    source::RETURN_EDGE,
];
/// The sourceId kinds of the skin's plates (`skin-inner`).
const PLATES: [&str; 3] = [source::SKIN_COURSE, source::SPINE_CAP, source::CROWN_CAP];

/// The repo's root.
pub fn repo() -> std::path::PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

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

/// A sourceId's kind: its segment after `house.roof.`.
fn kind(sid: &str) -> Option<&str> {
    sid.strip_prefix(HOUSE_ROOF)?.strip_prefix('.')?.split('.').next()
}

/// The page's rows, read and classed.
pub struct Page {
    /// The keep-outs, one list per class.
    pub keep_outs: Vec<Vec<KeepOut>>,
    /// The Python's deck parts by board sourceId.
    pub boards: BTreeMap<String, Vec<Part>>,
    /// The ribs' parts (the cover's rib tops).
    pub ribs: Vec<Part>,
}

impl Page {
    /// The keep-outs as one registry.
    pub fn registry(&self) -> Registry {
        Registry::from_lists(&self.keep_outs, REGISTRY_CELL).unwrap()
    }
}

/// Reads the committed Roof pages (module doc).
pub fn page(rules: &DeckRules) -> Page {
    let decoded = read_section(&repo().join(PAGES), ROOF).unwrap();
    let rows = &decoded.rows;
    let classes: [(&str, f64); 4] = [
        (STRUCTURE, 0.0),
        (LATTICE, 0.0),
        (NODE, 0.0),
        (SKIN_INNER, rules.coplanar_set),
    ];
    let mut lists: Vec<Vec<KeepOut>> = vec![Vec::new(); classes.len()];
    let owners: Vec<(NodeId, KeepOutClass, Clearance)> = classes
        .iter()
        .map(|&(c, v)| {
            let name = row(c).map_or(CONTACT, |r| r.clearance);
            (
                ids::roof("page", c.replace('-', "_").as_str()).unwrap(),
                class(c).unwrap(),
                Clearance::new(name, v).unwrap(),
            )
        })
        .collect();
    let mut boards: BTreeMap<String, Vec<Part>> = BTreeMap::new();
    let mut ribs = Vec::new();
    for p in &rows.parts {
        let Some(meta) = p.meta.checked_sub(1).and_then(|i| rows.meta.get(i as usize)) else {
            continue;
        };
        let sid = meta.source_id.as_str();
        let Some(k) = kind(sid) else { continue };
        let at = if MEMBERS.contains(&k) {
            0
        } else if k == source::RIB {
            ribs.push(p.clone());
            1
        } else if k == source::NODE {
            2
        } else if PLATES.contains(&k) {
            3
        } else {
            if k == source::DECK {
                boards.entry(sid.to_owned()).or_default().push(p.clone());
            }
            continue;
        };
        let (owner, c, clear) = &owners[at];
        let solid: Solid = solid_of(p).unwrap();
        lists[at].push(KeepOut::inflated(owner.clone(), c.clone(), &solid, clear.clone()).unwrap());
    }
    Page {
        keep_outs: lists,
        boards,
        ribs,
    }
}

/// A board sourceId's run: (lobe, pass, bay).
pub fn run_of(sid: &str) -> (u32, u32, u32) {
    let f: Vec<u32> = sid.rsplit('.').skip(1).take(3).map(|s| s.parse().unwrap()).collect();
    (f[2], f[1], f[0])
}
