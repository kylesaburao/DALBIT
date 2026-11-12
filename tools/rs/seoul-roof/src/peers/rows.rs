//! The Roof's classes of a section's Parts rows (`seoul_roof_checks_peers.peer_solids`' tags), given to
//! `seoul_core::peers::rows::peer_rows`, which reads the rows (the walk, the Meta and model rows and [`solid_of`]):
//!
//! - a Stadium row in the wall's fork family (a model it is in, or a parent of it, named with `FAMILY.model_prefix`)
//!   [`PEER_FORK_SHOE`] by `FAMILY.top_shoe` or [`PEER_FORK`], any other [`PEER_DRUM`];
//! - a Towers row by seoul-core's [`tower_tag`] (`seoul_roof_tower_rules.tower_tag`);
//! - a Production row by `seoul_roof_checks_peers.production_tags` but the exposed ids, which need the rig envelopes
//!   (the checks raise a [`PEER_RIG`] row to [`PEER_EXPOSED`](crate::names::peers::class::PEER_EXPOSED)).
//!
//! A row with no Meta has empty names and its section's default class.

use std::collections::BTreeMap;

use seoul_core::ElementRows;
use seoul_core::SeoulError;
use seoul_core::consts::RoofDims;
use seoul_core::consts::forks::FAMILY;
use seoul_core::facts::{PeerRow, PeerSection};
use seoul_core::peers::rows::{RowPlace, model_at};
use seoul_core::rows::Ref;

use crate::error::RoofError;
use crate::names::peers::class::{
    PEER_DROPPED, PEER_DRUM, PEER_FORK, PEER_FORK_SHOE, PEER_HANGER, PEER_RIG, PEER_RING, PEER_TRUSS,
};
use crate::peers::tables::Rig;

pub use seoul_core::peers::towers::{role_of, tower_tag};
pub use seoul_core::rows::geometry::solid_of;

/// A section's rows with the Roof's classes; `rig` is Production's rig tables (their ids class its rows).
pub fn peer_rows(table: &luaupage::Map, section: PeerSection, rig: &Rig) -> Result<Vec<PeerRow>, RoofError> {
    let tags = production_tags(rig);
    let mut family: BTreeMap<u32, bool> = BTreeMap::new();
    let rows = seoul_core::peers::rows::peer_rows(table, section, |r| {
        Ok::<_, SeoulError>(match section {
            PeerSection::Stadium => {
                let forked = match (r.meta, r.model) {
                    (Some(_), Some((m, _))) => in_family(r.rows, m, &mut family, &r.place)?,
                    _ => false,
                };
                stadium_class(forked, r.component)
            }
            PeerSection::Towers => tower_tag(r.source, r.component),
            PeerSection::Production => tags.get(r.source).copied().unwrap_or(PEER_RIG),
        })
    })?;
    Ok(rows)
}

/// A Stadium row's class: in the fork family a shoe by its component, else the drum.
fn stadium_class(forked: bool, component: &str) -> &'static str {
    match (forked, component == FAMILY.top_shoe) {
        (false, _) => PEER_DRUM,
        (true, true) => PEER_FORK_SHOE,
        (true, false) => PEER_FORK,
    }
}

/// Archive id -> class for the Production rows the rig tables name (`production_tags`, its order: a later entry wins),
/// and the dropped members (`RoofDims::DROPPED_RIG`).
fn production_tags(rig: &Rig) -> BTreeMap<&str, &'static str> {
    let mut tags = BTreeMap::new();
    for r in &rig.rings {
        tags.insert(r.id.as_str(), PEER_RING);
    }
    for h in &rig.hangers {
        tags.insert(h.bar.id.as_str(), PEER_HANGER);
    }
    for s in rig.hangers.iter().filter_map(|h| h.saddle.as_ref()) {
        tags.insert(s.id.as_str(), PEER_HANGER);
    }
    for t in &rig.trusses {
        for b in t.chords.iter().chain(&t.verticals).chain(&t.diagonals) {
            tags.insert(b.id.as_str(), PEER_TRUSS);
        }
    }
    for id in RoofDims::DROPPED_RIG {
        tags.insert(id, PEER_DROPPED);
    }
    tags
}

/// Whether model `m` or a parent of it is named with the fork family's prefix (`seoul_roof_fork_rules.in_family`),
/// memoised per model.
fn in_family(
    rows: &ElementRows,
    m: u32,
    memo: &mut BTreeMap<u32, bool>,
    place: &RowPlace<'_>,
) -> Result<bool, SeoulError> {
    if let Some(&known) = memo.get(&m) {
        return Ok(known);
    }
    let mut at = m;
    let mut found = false;
    for _ in 0..rows.models.len() {
        let model = model_at(rows, at, place)?;
        if model.name.starts_with(FAMILY.model_prefix) {
            found = true;
            break;
        }
        match model.parent {
            Ref::Local(p) => at = p,
            _ => {
                memo.insert(m, false);
                return Ok(false);
            }
        }
    }
    if !found {
        return Err(place.error(&format!("model {m}'s parents loop")));
    }
    memo.insert(m, true);
    Ok(true)
}
