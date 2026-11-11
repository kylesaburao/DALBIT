//! A section's Parts rows as [`PeerRow`]s, in page order (a row's position is its Python row index less 1), every row
//! kept: the region, seat and housed filters are the checks' (`seoul_roof_checks_peers.peer_solids`).
//!
//! - The solid is `seoul_roof_checks_solids.solid_of`'s: a wedge row a [`Wedge`], any other row the oriented box of
//!   `seoul_rows.corners` (a cyl's box sx long and its least cross size across, a ball's sx cube).
//! - The class is the Roof's rules': a Stadium row in the wall's fork family (a model it is in, or a parent of it,
//!   named with `FAMILY.model_prefix`) [`PEER_FORK_SHOE`] by `FAMILY.top_shoe` or [`PEER_FORK`], any other
//!   [`PEER_DRUM`]; a Towers row by `seoul_roof_tower_rules.tower_tag`; a Production row by
//!   `seoul_roof_checks_peers.production_tags` but the exposed ids, which need the rig envelopes (the checks raise a
//!   [`PEER_RIG`] row to [`PEER_EXPOSED`](crate::names::peers::class::PEER_EXPOSED)). A row with no Meta has empty
//!   names and its section's default class.

use std::collections::BTreeMap;
use std::fmt;

use geom::solid::{Block, Wedge};
use geom::{Solid, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::consts::forks::FAMILY;
use seoul_core::consts::seat::SHOE_ROLE;
use seoul_core::consts::towers::{BEARER_BEAM_ROLE, COMPONENT, COMPONENT_CAP, COMPONENT_PILASTER};
use seoul_core::decode::decode_section;
use seoul_core::facts::{PeerRow, PeerSection};
use seoul_core::rows::geometry::frame;
use seoul_core::rows::{Meta, Model, Part, Ref, Shape};
use seoul_core::{ElementRows, SeoulError};

use crate::error::RoofError;
use crate::names::ids::peer_key;
use crate::names::peers::ID_SEP;
use crate::names::peers::class::{
    PEER_BEARER, PEER_DROPPED, PEER_DRUM, PEER_FORK, PEER_FORK_SHOE, PEER_HANGER, PEER_RIG, PEER_RING, PEER_SHOE,
    PEER_STONE, PEER_TOWER, PEER_TRUSS,
};
use crate::peers::tables::Rig;

/// The kit's proud stone's Meta components (`seoul_roof_tower_rules.stone_components`).
const STONE_COMPONENTS: [&str; 3] = [COMPONENT, COMPONENT_PILASTER, COMPONENT_CAP];

/// A section's rows; `rig` is Production's rig tables (their ids class its rows).
pub fn peer_rows(table: &luaupage::Map, section: PeerSection, rig: &Rig) -> Result<Vec<PeerRow>, RoofError> {
    let decoded = decode_section(peer_key(section), table)?;
    let rows = &decoded.rows;
    let tags = production_tags(rig);
    let mut family: BTreeMap<u32, bool> = BTreeMap::new();
    let mut out = Vec::with_capacity(rows.parts.len());
    for (i, part) in rows.parts.iter().enumerate() {
        let place = RowPlace {
            section: peer_key(section),
            row: i + 1,
        };
        let meta = meta_of(rows, part.meta, &place)?;
        let model = match part.model {
            Ref::Local(m) => Some((m, model_at(rows, m, &place)?)),
            _ => None,
        };
        let (source, component) = meta.map_or(("", ""), |m| (m.source_id.as_str(), m.component.as_str()));
        let class = match section {
            PeerSection::Stadium => {
                let forked = match (meta, model) {
                    (Some(_), Some((m, _))) => in_family(rows, m, &mut family, &place)?,
                    _ => false,
                };
                stadium_class(forked, component)
            }
            PeerSection::Towers => tower_tag(source, component),
            PeerSection::Production => tags.get(source).copied().unwrap_or(PEER_RIG),
        };
        out.push(PeerRow {
            section,
            solid: solid_of(part)?,
            source_id: source.to_owned(),
            component: component.to_owned(),
            model: model.map_or_else(String::new, |(_, m)| m.name.clone()),
            class: class.to_owned(),
        });
    }
    Ok(out)
}

/// A row's solid (module doc).
pub fn solid_of(part: &Part) -> Result<Solid, RoofError> {
    let s = part.size_f64();
    let f = frame(part);
    let geom = |e| RoofError::Core(SeoulError::Geom(e));
    Ok(match part.shape {
        Shape::Wedge => Solid::Wedge(Wedge::new(f, Vec3::new(s[0], s[1], s[2])).map_err(geom)?),
        Shape::Box => Solid::Block(Block::new(f, Vec3::new(s[0], s[1], s[2])).map_err(geom)?),
        Shape::Cyl => {
            let across = s[1].min(s[2]);
            Solid::Block(Block::new(f, Vec3::new(s[0], across, across)).map_err(geom)?)
        }
        Shape::Ball => Solid::Block(Block::new(f, Vec3::new(s[0], s[0], s[0])).map_err(geom)?),
    })
}

/// A Towers row's class (`seoul_roof_tower_rules.tower_tag`): a shoe by its house id's role, the kit's stone and the
/// tip beam by their Meta components, else a tower row.
#[must_use]
pub fn tower_tag(source: &str, component: &str) -> &'static str {
    if role_of(source) == SHOE_ROLE {
        PEER_SHOE
    } else if STONE_COMPONENTS.contains(&component) {
        PEER_STONE
    } else if component == BEARER_BEAM_ROLE {
        PEER_BEARER
    } else {
        PEER_TOWER
    }
}

/// A house id's role, its second-last part (`seoul_roof_tower_rules.role_of`; "" for an id without one).
#[must_use]
pub fn role_of(source: &str) -> &str {
    source.rsplit(ID_SEP).nth(1).unwrap_or("")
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
) -> Result<bool, RoofError> {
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
        return Err(row_error(place, &format!("model {m}'s parents loop")));
    }
    memo.insert(m, true);
    Ok(true)
}

/// Meta row `i` (1-based; 0 is none).
fn meta_of<'r>(rows: &'r ElementRows, i: u32, place: &RowPlace<'_>) -> Result<Option<&'r Meta>, RoofError> {
    if i == 0 {
        return Ok(None);
    }
    index(i)
        .and_then(|k| rows.meta.get(k))
        .map(Some)
        .ok_or_else(|| row_error(place, &format!("names no Meta row ({i})")))
}

/// Models row `i` (1-based).
fn model_at<'r>(rows: &'r ElementRows, i: u32, place: &RowPlace<'_>) -> Result<&'r Model, RoofError> {
    index(i)
        .and_then(|k| rows.models.get(k))
        .ok_or_else(|| row_error(place, &format!("names no Models row ({i})")))
}

/// A 1-based row number's position.
fn index(i: u32) -> Option<usize> {
    usize::try_from(i).ok()?.checked_sub(1)
}

/// Where a row is, for its errors.
#[derive(Clone, Copy, Debug)]
struct RowPlace<'s> {
    /// The section's key.
    section: &'s str,
    /// The Parts row, from 1.
    row: usize,
}

impl fmt::Display for RowPlace<'_> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{} Parts row {}", self.section, self.row)
    }
}

fn row_error(place: &RowPlace<'_>, reason: &str) -> RoofError {
    RoofError::Core(SeoulError::Row {
        place: place.to_string(),
        reason: reason.to_owned(),
    })
}
