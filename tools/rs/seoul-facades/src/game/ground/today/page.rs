//! Reads each tower's lobby today ([`Today`]) from the committed Towers pages through `seoul_core`'s decoder
//! ([`read_section`]): the rows of `<Tower>.Lobby`'s Core, LiftLobby, Fitout and Heads with their names, lights, signs
//! and zones, and the section's `Lifts`, `BelowHeads` and `LobbyOpenings` tables. A page that lacks what the ground
//! level reads, or a name the [`PartName`] table lacks, is an error.

use std::collections::BTreeMap;
use std::path::Path;

use geom::{Milli, Vec2, Vec3};
use luaupage::{Map, Value};
use seoul_core::decode::{DecodedSection, read_section};
use seoul_core::element::ElementRows;
use seoul_core::error::{Result, SeoulError};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::peers::At;
use seoul_core::rows::names::{FLAG_DECOR, FLAG_NO_SHADOW, FLAG_SEAT};
use seoul_core::rows::{Cell, Flags, Part, Ref, RowKey};

use super::{Extra, LiftWall, PartName, Sub, Today, TodayRow};
use crate::game::ground::{M_CORE, M_FITOUT, M_HEADS, M_LIFT, M_LOBBY};
use crate::game::{GameLight, RowFlags};

/// The Towers section's key (`seoul_plan.SECTIONS`): its module is `SeoulPlanTowers.luau`.
pub const TOWERS_SECTION: &str = "Towers";

/// The keys read from the section's tables (`seoul_towers_layout.py` and `seoul_below_heads.py`).
mod key {
    /// The lift rows by tower and floor.
    pub const LIFTS: &str = "Lifts";
    /// The below-street heads by tower.
    pub const BELOW_HEADS: &str = "BelowHeads";
    /// The lobby's openings by tower.
    pub const LOBBY_OPENINGS: &str = "LobbyOpenings";
    /// The lobby's floor key in `Lifts`.
    pub const LOBBY: &str = "Lobby";
    /// An opening's kind, and the street entrance's.
    pub const KIND: &str = "kind";
    pub const ENTRANCE: &str = "entrance";
    /// An outline.
    pub const POLY: &str = "poly";
    /// The heads' stair, its opening in the floor, and the service lift's shaft.
    pub const STAIR: &str = "stair";
    pub const OPEN: &str = "open";
    pub const SHAFT: &str = "shaft";
    /// The lift row's fields.
    pub const FACE_X: &str = "faceX";
    pub const INWARD: &str = "inward";
    pub const DOOR1_Y: &str = "door1Y";
    pub const PITCH: &str = "pitch";
    pub const DEPTH: &str = "depth";
    pub const PANEL_D: &str = "panelD";
    pub const BAY_WIDTH: &str = "bayWidth";
    pub const DOORS: &str = "doors";
    pub const FRAMED: &str = "framed";
    pub const CALL_PANEL: &str = "callPanel";
    pub const DIRECTORY: &str = "directory";
    pub const TELEPORT: &str = "teleport";
}

/// Each tower's lobby today from the Towers pages in `folder` (`studio/context`).
pub fn read(folder: &Path) -> Result<BTreeMap<TowerKey, Today>> {
    let section = read_section(folder, TOWERS_SECTION)?;
    let at = At::new(TOWERS_SECTION);
    let mut out = BTreeMap::new();
    for tower in TowerKey::ALL {
        out.insert(tower, today(&section, &at, tower)?);
    }
    Ok(out)
}

/// One tower's lobby today.
fn today(section: &DecodedSection, at: &At<'_>, tower: TowerKey) -> Result<Today> {
    let name = tower.key();
    let tower_table = |k: &str| -> Result<&Map> {
        let all = at.map(table(section, at, k)?, k)?;
        at.map(at.get(all, name, k)?, &format!("{k}.{name}"))
    };
    let lifts = tower_table(key::LIFTS)?;
    let lift = lift_wall(at, at.map(at.get(lifts, key::LOBBY, key::LIFTS)?, key::LIFTS)?)?;
    let heads = tower_table(key::BELOW_HEADS)?;
    let stair = at.map(at.get(heads, key::STAIR, key::BELOW_HEADS)?, key::STAIR)?;
    let shaft = at.map(at.get(heads, key::SHAFT, key::BELOW_HEADS)?, key::SHAFT)?;
    let openings = at.list(
        at.get(
            at.map(table(section, at, key::LOBBY_OPENINGS)?, key::LOBBY_OPENINGS)?,
            name,
            key::LOBBY_OPENINGS,
        )?,
        key::LOBBY_OPENINGS,
    )?;
    let mut entrance = None;
    for o in &openings {
        let o = at.map(o, key::LOBBY_OPENINGS)?;
        if at.string_at(o, key::KIND, key::LOBBY_OPENINGS)? == key::ENTRANCE {
            entrance = Some(points(at, at.get(o, key::POLY, key::ENTRANCE)?, key::ENTRANCE)?);
        }
    }
    let entrance = entrance.ok_or_else(|| at.error(key::LOBBY_OPENINGS, &format!("{name} has no entrance")))?;
    Ok(Today {
        lift,
        stair_open: points(at, at.get(stair, key::OPEN, key::STAIR)?, key::OPEN)?,
        shaft: points(at, at.get(shaft, key::POLY, key::SHAFT)?, key::SHAFT)?,
        entrance,
        rows: rows(&section.rows, at, tower)?,
    })
}

/// The section's table `k`, from the entries round its row block.
fn table<'s>(section: &'s DecodedSection, at: &At<'_>, k: &str) -> Result<&'s Value> {
    section
        .after
        .iter()
        .chain(&section.before)
        .find(|(name, _)| name == k)
        .map(|(_, v)| v)
        .ok_or_else(|| at.error(k, "no such table"))
}

/// A list of plan points.
fn points(at: &At<'_>, v: &Value, place: &str) -> Result<Vec<Vec2>> {
    at.list(v, place)?.iter().map(|p| at.vec2(p, place)).collect()
}

/// `m[k]` as a boolean.
fn flag_at(at: &At<'_>, m: &Map, k: &str, place: &str) -> Result<bool> {
    match at.get(m, k, place)? {
        Value::Bool(b) => Ok(*b),
        _ => Err(at.error(&format!("{place}.{k}"), "isn't a boolean")),
    }
}

/// The lobby's lift row.
fn lift_wall(at: &At<'_>, m: &Map) -> Result<LiftWall> {
    let p = key::LIFTS;
    let n = |k: &str| at.number_at(m, k, p);
    let v = |k: &str| at.vec3_at(m, k, p).map(Vec3::to_array);
    Ok(LiftWall {
        face_x: n(key::FACE_X)?,
        inward: n(key::INWARD)?,
        door1_y: n(key::DOOR1_Y)?,
        pitch: n(key::PITCH)?,
        depth: n(key::DEPTH)?,
        panel_d: n(key::PANEL_D)?,
        bay_width: n(key::BAY_WIDTH)?,
        doors: at.count_at(m, key::DOORS, p)?,
        framed: flag_at(at, m, key::FRAMED, p)?,
        call_panel: v(key::CALL_PANEL)?,
        directory: v(key::DIRECTORY)?,
        teleport: v(key::TELEPORT)?,
    })
}

/// A 1-based reference's index from 0.
fn local(r: &Ref) -> Option<usize> {
    match r {
        Ref::Local(i) => usize::try_from(*i).ok()?.checked_sub(1),
        _ => None,
    }
}

/// Model `m`'s names from the root down (`m` an index from 0).
fn path<'r>(rows: &'r ElementRows, at: &At<'_>, m: usize) -> Result<Vec<&'r str>> {
    let mut out = Vec::new();
    let mut next = Some(m);
    while let Some(k) = next {
        let model = rows
            .models
            .get(k)
            .ok_or_else(|| at.error("Models", &format!("no row {}", k + 1)))?;
        if out.len() > rows.models.len() {
            return Err(at.error("Models", "a parent cycle"));
        }
        out.push(model.name.as_str());
        next = local(&model.parent);
    }
    out.reverse();
    Ok(out)
}

/// The sub-model of a row under `<tower>.Lobby`, if it is in one.
fn sub_of(path: &[&str], tower: TowerKey) -> Option<Sub> {
    let [t, lobby, sub, ..] = path else {
        return None;
    };
    if *t != tower.key() || *lobby != M_LOBBY {
        return None;
    }
    [
        (M_CORE, Sub::Core),
        (M_LIFT, Sub::LiftLobby),
        (M_FITOUT, Sub::Fitout),
        (M_HEADS, Sub::Heads),
    ]
    .into_iter()
    .find_map(|(name, s)| (*sub == name).then_some(s))
}

/// A cell's text.
fn text(c: Option<&Cell>) -> Option<&str> {
    match c {
        Some(Cell::Str(s)) => Some(s),
        _ => None,
    }
}

/// A cell's number.
fn number(c: Option<&Cell>) -> Option<f64> {
    match c {
        Some(Cell::Num(n)) => Some(n.to_f64()),
        _ => None,
    }
}

/// A cell's boolean.
fn truth(c: Option<&Cell>) -> Option<bool> {
    match c {
        Some(Cell::Bool(b)) => Some(*b),
        _ => None,
    }
}

/// `key`'s rows by the part they name (each row's cells after its part).
fn by_part(rows: &ElementRows, k: RowKey) -> BTreeMap<usize, &[Cell]> {
    rows.rows(k)
        .iter()
        .filter_map(|r| {
            let (first, rest) = r.split_first()?;
            let Cell::Ref(part) = first else {
                return None;
            };
            Some((local(part)?, rest))
        })
        .collect()
}

/// A row's extra from the per-part tables: its light, sign or zone (a row carries at most one).
fn extra(i: usize, tables: &[BTreeMap<usize, &[Cell]>; 3], at: &At<'_>, part: &Part) -> Result<Extra> {
    let bad = |k: RowKey| at.error(k.name(), &format!("row of part {} has the wrong cells", i + 1));
    let [lights, signs, zones] = tables;
    let centre = part.centre.map(Milli::to_f64);
    if let Some(c) = lights.get(&i) {
        let s = |k: usize| text(c.get(k)).map(str::to_owned).ok_or_else(|| bad(RowKey::Lights));
        let n = |k: usize| number(c.get(k)).ok_or_else(|| bad(RowKey::Lights));
        let b = |k: usize| truth(c.get(k)).ok_or_else(|| bad(RowKey::Lights));
        return Ok(Extra::Light(GameLight {
            class: s(0)?,
            part: 0,
            face: s(1)?,
            range: n(2)?,
            angle: n(3)?,
            brightness: n(4)?,
            colour: s(5)?,
            shadows: b(6)?,
            enabled: b(7)?,
            at: Vec3::new(centre[0], centre[1], centre[2]),
        }));
    }
    if let Some(c) = signs.get(&i) {
        let s = |k: usize| text(c.get(k)).map(str::to_owned).ok_or_else(|| bad(RowKey::Signs));
        return Ok(Extra::Sign {
            face: s(0)?,
            text: s(1)?,
            font: s(2)?,
            colour: s(3)?,
            style: s(4)?,
        });
    }
    if let Some(c) = zones.get(&i) {
        let s = text(c.first()).ok_or_else(|| bad(RowKey::Interiors))?;
        return Ok(Extra::Interior(s.to_owned()));
    }
    Ok(Extra::None)
}

/// A row's flags.
fn row_flags(f: &Flags) -> RowFlags {
    RowFlags {
        collide: !f.has(FLAG_DECOR),
        seat: f.has(FLAG_SEAT),
        shadow: !f.has(FLAG_NO_SHADOW),
    }
}

/// The rows of `tower`'s `Lobby` Core, LiftLobby, Fitout and Heads, in page order.
fn rows(rows: &ElementRows, at: &At<'_>, tower: TowerKey) -> Result<Vec<TodayRow>> {
    let names = by_part(rows, RowKey::PartNames);
    let tables = [
        by_part(rows, RowKey::Lights),
        by_part(rows, RowKey::Signs),
        by_part(rows, RowKey::Interiors),
    ];
    let mut out = Vec::new();
    for (i, part) in rows.parts.iter().enumerate() {
        let Some(m) = local(&part.model) else {
            continue;
        };
        let Some(sub) = sub_of(&path(rows, at, m)?, tower) else {
            continue;
        };
        let name = match names.get(&i) {
            Some(c) => {
                let n = text(c.first()).ok_or_else(|| at.error(RowKey::PartNames.name(), "a name that isn't text"))?;
                Some(PartName::from_key(n).ok_or_else(|| {
                    at.error(
                        RowKey::PartNames.name(),
                        &format!("{n:?} on a lobby row: not in the ground level's PartName table"),
                    )
                })?)
            }
            None => None,
        };
        let finish = FinishKey::of(&part.finish).map_err(SeoulError::from)?;
        out.push(TodayRow {
            sub,
            centre: part.centre.map(Milli::to_f64),
            size: part.size.map(Milli::to_f64),
            angles: part.angles.map(Milli::to_f64),
            finish,
            flags: row_flags(&part.flags),
            name,
            extra: extra(i, &tables, at, part)?,
        });
    }
    Ok(out)
}
