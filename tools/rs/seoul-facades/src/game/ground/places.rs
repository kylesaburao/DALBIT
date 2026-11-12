//! The places the ground level keeps from today's towers, as values (plan outlines and points; no rows): where Below's
//! lobby stair and service lift land in each tower's hall (the plan's section 8 item 7), so Below's landing doors find
//! the hall's `Lobby.Heads` model at its path, and the street entrance's side (item 2: the street face today's door is
//! on). [`read`] takes them from the committed Towers pages (`studio/context/SeoulPlanTowers.luau`: the `BelowHeads`
//! table `seoul_towers_lobby_design.add_design` writes, which the run keeps, and the `LobbyOpenings` table the run
//! writes, `run::openings`), at run time.

use std::collections::BTreeMap;
use std::path::Path;

use geom::Vec2;
use luaupage::{Map, read_tree};
use seoul_core::assemble::headers::MODULE_EXT;
use seoul_core::assemble::section_module;
use seoul_core::error::Result;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::peers::At;

/// The Towers section's key (`seoul_plan.SECTIONS`): its module is `SeoulPlanTowers.luau`.
pub const TOWERS_SECTION: &str = "Towers";

/// The keys read (`seoul_towers_lobby_design_plan.py`'s `heads_row`), and the `LobbyOpenings` rows' the run writes
/// (`run::openings`).
pub mod key {
    /// The table of the heads by tower.
    pub const BELOW_HEADS: &str = "BelowHeads";
    /// The table of the lobby's openings by tower.
    pub const LOBBY_OPENINGS: &str = "LobbyOpenings";
    /// An opening's kind.
    pub const KIND: &str = "kind";
    /// The street entrance's kind.
    pub const ENTRANCE: &str = "entrance";
    /// An opening's foot.
    pub const Z0: &str = "z0";
    /// An opening's head.
    pub const Z1: &str = "z1";
    /// The stair.
    pub const STAIR: &str = "stair";
    /// Its opening in the floor.
    pub const OPEN: &str = "open";
    /// The edge it arrives over.
    pub const ARRIVAL: &str = "arrival";
    /// The service lift's shaft.
    pub const SHAFT: &str = "shaft";
    /// An outline.
    pub const POLY: &str = "poly";
    /// The shaft's door.
    pub const DOOR: &str = "door";
    /// The shaft's walls' thickness.
    pub const WALL_T: &str = "wallT";
}

/// One tower's places: the heads (the stair's opening in the floor and the edge it arrives over, the service lift's
/// shaft, its door's span on the shaft's face, and the shaft's walls' thickness) and the street entrance's keep-clear's
/// middle, in plan.
#[derive(Clone, Debug, PartialEq)]
pub struct Places {
    /// The stair's opening.
    pub stair: Vec<Vec2>,
    /// The edge the stair arrives over.
    pub arrival: [Vec2; 2],
    /// The shaft's outline.
    pub shaft: Vec<Vec2>,
    /// The door's span.
    pub door: [Vec2; 2],
    /// The shaft's walls' thickness.
    pub wall_t: f64,
    /// The street entrance's middle.
    pub entrance: Vec2,
}

/// Each tower's places from the Towers pages in `folder` (`studio/context`).
pub fn read(folder: &Path) -> Result<BTreeMap<TowerKey, Places>> {
    let at = At::new(TOWERS_SECTION);
    let tree = read_tree(&folder.join(format!("{}{MODULE_EXT}", section_module(TOWERS_SECTION))))?;
    let section = at.map(&tree, TOWERS_SECTION)?;
    let all = at.map(at.get(section, key::BELOW_HEADS, TOWERS_SECTION)?, key::BELOW_HEADS)?;
    let openings = at.map(
        at.get(section, key::LOBBY_OPENINGS, TOWERS_SECTION)?,
        key::LOBBY_OPENINGS,
    )?;
    let mut out = BTreeMap::new();
    for tower in TowerKey::ALL {
        let place = format!("{}.{}", key::BELOW_HEADS, tower.key());
        let h = at.map(at.get(all, tower.key(), key::BELOW_HEADS)?, &place)?;
        let part = |k: &str| -> Result<&Map> { at.map(at.get(h, k, &place)?, k) };
        let (stair, shaft) = (part(key::STAIR)?, part(key::SHAFT)?);
        let mut entrance = None;
        for o in &at.list(at.get(openings, tower.key(), key::LOBBY_OPENINGS)?, key::LOBBY_OPENINGS)? {
            let o = at.map(o, key::LOBBY_OPENINGS)?;
            if at.string_at(o, key::KIND, key::LOBBY_OPENINGS)? == key::ENTRANCE {
                let poly = points(&at, o, key::POLY)?;
                let n = poly.len().max(1) as f64;
                entrance = Some(poly.iter().fold(Vec2::ZERO, |a, p| a + *p) * (1.0 / n));
            }
        }
        let entrance =
            entrance.ok_or_else(|| at.error(key::LOBBY_OPENINGS, &format!("{} has no entrance", tower.key())))?;
        out.insert(
            tower,
            Places {
                stair: points(&at, stair, key::OPEN)?,
                arrival: pair(&at, stair, key::ARRIVAL)?,
                shaft: points(&at, shaft, key::POLY)?,
                door: pair(&at, shaft, key::DOOR)?,
                wall_t: at.number_at(shaft, key::WALL_T, key::SHAFT)?,
                entrance,
            },
        );
    }
    Ok(out)
}

/// `m[k]` as a list of plan points.
fn points(at: &At<'_>, m: &Map, k: &str) -> Result<Vec<Vec2>> {
    at.list(at.get(m, k, k)?, k)?.iter().map(|p| at.vec2(p, k)).collect()
}

/// `m[k]` as two plan points.
fn pair(at: &At<'_>, m: &Map, k: &str) -> Result<[Vec2; 2]> {
    match points(at, m, k)?.as_slice() {
        [a, b] => Ok([*a, *b]),
        _ => Err(at.error(k, "isn't two points")),
    }
}
