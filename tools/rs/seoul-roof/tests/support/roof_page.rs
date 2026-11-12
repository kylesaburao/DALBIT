//! The committed Roof page as the fills' tests read it (`studio/context/SeoulPlanRoof*.luau`, through
//! `seoul_core::decode`): its rows by sourceId kind, and its rows classed into the keep-outs a fill reads: the
//! members (spines, the crown, mouths, returns, tower edges; never the spine lights) as `structure`, the ribs as
//! `lattice`, the nodes as `node`, each at contact, and each skin plate (courses, spine caps, the crown cap) grown by
//! `COPLANAR_SET` as `skin-inner`. One reader for the skin's and the deck's tests; include it with
//! `#[path = "../support/roof_page.rs"] mod roof_page;` from a test's input module.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use keepout::{Clearance, KeepOut, Registry};
use seoul_core::decode::read_section;
use seoul_core::rows::Part;
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{CONTACT, LATTICE, NODE, SKIN_INNER, STRUCTURE, class, row};
use seoul_roof::names::rows::{HOUSE_ROOF, source};
use seoul_roof::peers::rows::solid_of;
use seoul_roof::ribs::reads::REGISTRY_CELL;

/// The pages' folder under the repo.
pub const PAGES: &str = "studio/context";
/// The Roof's section key.
pub const ROOF: &str = "Roof";
/// The sourceId kinds of the members' rows (`structure`).
pub const MEMBERS: [&str; 5] = [
    source::SPINE,
    source::SPINE_CROWN,
    source::MOUTH_EDGE,
    source::TOWER_EDGE,
    source::RETURN_EDGE,
];
/// The sourceId kinds of the skin's plates (`skin-inner`).
pub const PLATES: [&str; 3] = [source::SKIN_COURSE, source::SPINE_CAP, source::CROWN_CAP];
/// The keep-out classes [`keep_outs`] makes, in its lists' order.
pub const CLASSES: [&str; 4] = [STRUCTURE, LATTICE, NODE, SKIN_INNER];

/// The repo's root.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// A sourceId's kind: its segment after `house.roof.`.
pub fn kind(sid: &str) -> Option<&str> {
    sid.strip_prefix(HOUSE_ROOF)?.strip_prefix('.')?.split('.').next()
}

/// Every Roof row with its Meta's sourceId and component, in page order.
pub fn rows() -> Vec<(Part, String, String)> {
    let decoded = read_section(&repo().join(PAGES), ROOF).unwrap();
    let rows = &decoded.rows;
    rows.parts
        .iter()
        .filter_map(|p| {
            let meta = p.meta.checked_sub(1).and_then(|i| rows.meta.get(i as usize))?;
            Some((p.clone(), meta.source_id.clone(), meta.component.clone()))
        })
        .collect()
}

/// The rows of the given sourceId kinds, by sourceId, each with its component.
pub fn by_source(rows: &[(Part, String, String)], kinds: &[&str]) -> BTreeMap<String, Vec<(Part, String)>> {
    let mut out: BTreeMap<String, Vec<(Part, String)>> = BTreeMap::new();
    for (p, sid, comp) in rows {
        if kind(sid).is_some_and(|k| kinds.contains(&k)) {
            out.entry(sid.clone()).or_default().push((p.clone(), comp.clone()));
        }
    }
    out
}

/// The rows' keep-outs, one list per class of [`CLASSES`] (module doc); `skin-inner` grown by `coplanar_set`.
pub fn keep_outs(rows: &[(Part, String, String)], coplanar_set: f64) -> Vec<Vec<KeepOut>> {
    let mut lists: Vec<Vec<KeepOut>> = vec![Vec::new(); CLASSES.len()];
    let owners: Vec<_> = CLASSES
        .iter()
        .map(|&c| {
            let value = if c == SKIN_INNER { coplanar_set } else { 0.0 };
            let name = row(c).map_or(CONTACT, |r| r.clearance);
            (
                ids::roof("page", c.replace('-', "_").as_str()).unwrap(),
                class(c).unwrap(),
                Clearance::new(name, value).unwrap(),
            )
        })
        .collect();
    for (p, sid, _) in rows {
        let Some(k) = kind(sid) else { continue };
        let at = if MEMBERS.contains(&k) {
            0
        } else if k == source::RIB {
            1
        } else if k == source::NODE {
            2
        } else if PLATES.contains(&k) {
            3
        } else {
            continue;
        };
        let (owner, c, clear) = &owners[at];
        lists[at].push(KeepOut::inflated(owner.clone(), c.clone(), &solid_of(p).unwrap(), clear.clone()).unwrap());
    }
    lists
}

/// Keep-out lists as one registry.
pub fn registry(lists: &[Vec<KeepOut>]) -> Registry {
    Registry::from_lists(lists, REGISTRY_CELL).unwrap()
}
