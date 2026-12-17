//! The places the ground level keeps from today's towers, as values (plan outlines and points; no rows): where Below's
//! lobby stair and service lift land in each tower's hall (the plan's section 8 item 7), so Below's landing doors find
//! the hall's `Lobby.Heads` model at its path, and the street entrance's side (item 2: the street face today's door is
//! on). [`read`] takes them from a Towers page (`SeoulPlanTowers.luau`: its `BelowHeads` table and the `LobbyOpenings`
//! table the run writes, `run::openings`). The run's heads come from their sources ([`read_run`]): [`below_heads`] is
//! the one source of the `BelowHeads` table the run builds from and writes, joining Below's heads fact (b5's
//! `tools/rs/seoul-below/facts/below_heads.json`, schema 1: each tower's floor, stair opening, service shaft with its
//! face, door side, wall thickness and lift door's width and middle, and landing) with the fields the Towers section
//! owns (`data/heads.json`: the stair's outline, turn, wall thickness and arrival edge). The shaft's door is the lift's
//! door on the shaft's face, its width about its middle as Below gives them.

use std::collections::BTreeMap;
use std::path::Path;

use geom::Vec2;
use luaupage::{Map, Number, Value, read_tree};
use seoul_core::assemble::headers::MODULE_EXT;
use seoul_core::assemble::section_module;
use seoul_core::error::{Result, SeoulError};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::peers::At;
use seoul_core::peers::key::{X, Y};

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

/// Below's heads fact, from the repo's root.
pub const BELOW_FACT: &str = "tools/rs/seoul-below/facts/below_heads.json";
/// The fact's schema this reads.
pub const BELOW_SCHEMA: u32 = 1;
/// The Towers section's own heads fields, embedded.
const OWN_JSON: &str = include_str!("../../../data/heads.json");
/// The own fields' file, named in an error.
const OWN_FILE: &str = "seoul-facades/data/heads.json";
/// The towers in the `BelowHeads` table's order.
const ORDER: [&str; 3] = ["Needle", "Gust", "SkyGate"];
/// The halving divisor.
const HALF: f64 = 2.0;

/// A plan point as the facts write it.
#[derive(Clone, Copy, Debug, PartialEq, serde::Deserialize)]
pub struct Xy {
    /// Plan x.
    pub x: f64,
    /// Plan y.
    pub y: f64,
}

/// Below's heads fact (schema 1).
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
pub struct BelowFact {
    /// The schema.
    pub schema: u32,
    /// Each tower's heads, by its key.
    pub towers: BTreeMap<String, BelowTower>,
}

/// One tower's heads as Below gives them.
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
pub struct BelowTower {
    /// The hall's floor.
    pub z: f64,
    /// The stair: its opening in the floor.
    pub stair: BelowStair,
    /// The service lift's shaft.
    pub shaft: BelowShaft,
    /// The service lift's landing.
    pub landing: BelowLanding,
}

/// The stair's opening.
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
pub struct BelowStair {
    /// The opening.
    pub open: Vec<Xy>,
}

/// The service lift's shaft.
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct BelowShaft {
    /// Its outline.
    pub poly: Vec<Xy>,
    /// Which way its door faces along x.
    pub door_x: f64,
    /// The face its door is on.
    pub face: Vec<Xy>,
    /// Its walls' thickness.
    pub wall_t: f64,
    /// The lift's door's width.
    pub door_w: f64,
    /// The door's middle along the face, in plan y.
    pub door_mid: f64,
}

/// The landing.
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
pub struct BelowLanding {
    /// Its outline.
    pub poly: Vec<Xy>,
}

/// The heads' fields the Towers section owns (`data/heads.json`).
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
struct Own {
    towers: BTreeMap<String, OwnTower>,
}

/// One tower's own fields.
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
struct OwnTower {
    stair: OwnStair,
}

/// The stair's own fields.
#[derive(Clone, Debug, PartialEq, serde::Deserialize)]
#[serde(rename_all = "camelCase")]
struct OwnStair {
    poly: Vec<Xy>,
    yaw: f64,
    wall_t: f64,
    arrival: Vec<Xy>,
}

/// Below's heads fact in `repo`.
pub fn below_fact(repo: &Path) -> Result<BelowFact> {
    let path = repo.join(BELOW_FACT);
    let text = std::fs::read_to_string(&path).map_err(|source| SeoulError::Io {
        path: path.clone(),
        source,
    })?;
    parse_fact(&text, &path.display().to_string())
}

/// `text` (from `place`) as Below's heads fact, refusing another schema.
pub fn parse_fact(text: &str, place: &str) -> Result<BelowFact> {
    let fact: BelowFact = serde_json::from_str(text).map_err(|source| SeoulError::Json {
        place: place.to_owned(),
        source,
    })?;
    if fact.schema != BELOW_SCHEMA {
        return Err(SeoulError::Archive {
            reason: format!("{place}: schema {}, not {BELOW_SCHEMA}", fact.schema),
        });
    }
    Ok(fact)
}

/// The lift door's span on the shaft's face: its middle where the face crosses `door_mid` in plan y, `door_w` wide
/// along the face, from the face's first point toward its second.
fn door_span(s: &BelowShaft) -> Result<[Xy; 2]> {
    let [a, b] = match s.face.as_slice() {
        [a, b] => [*a, *b],
        _ => {
            return Err(SeoulError::Archive {
                reason: format!("{BELOW_FACT}: a shaft face isn't two points"),
            });
        }
    };
    let (dx, dy) = (b.x - a.x, b.y - a.y);
    let len = dx.hypot(dy);
    if dy.abs() <= f64::EPSILON || len <= f64::EPSILON {
        return Err(SeoulError::Archive {
            reason: format!("{BELOW_FACT}: a shaft face doesn't run along plan y"),
        });
    }
    let t = (s.door_mid - a.y) / dy;
    let mid = Xy {
        x: a.x + dx * t,
        y: a.y + dy * t,
    };
    let (ex, ey) = (dx / len * s.door_w / HALF, dy / len * s.door_w / HALF);
    Ok([
        Xy {
            x: mid.x - ex,
            y: mid.y - ey,
        },
        Xy {
            x: mid.x + ex,
            y: mid.y + ey,
        },
    ])
}

/// A number on the page's lattice.
fn num(v: f64) -> Result<Value> {
    Ok(Value::Number(Number::lattice(v)?))
}

/// A list of plan points as the page writes them.
fn pts(points: &[Xy]) -> Result<Value> {
    let items = points
        .iter()
        .map(|p| {
            Ok(Value::Map(Map::from_entries([
                (X.to_owned(), num(p.x)?),
                (Y.to_owned(), num(p.y)?),
            ])?))
        })
        .collect::<Result<Vec<_>>>()?;
    Ok(Value::List(items))
}

/// A map of `entries` in their order.
fn map(entries: Vec<(&str, Value)>) -> Result<Value> {
    Ok(Value::Map(Map::from_entries(
        entries.into_iter().map(|(k, v)| (k.to_owned(), v)),
    )?))
}

/// The `BelowHeads` table the run builds from and writes (module doc): Below's fact in `repo` joined with the Towers
/// section's own fields, each tower as the table's rows are written.
pub fn below_heads(repo: &Path) -> Result<Value> {
    heads_table(&below_fact(repo)?)
}

/// The `BelowHeads` table of `fact` and the Towers section's own fields.
pub fn heads_table(fact: &BelowFact) -> Result<Value> {
    let own: Own = serde_json::from_str(OWN_JSON).map_err(|source| SeoulError::Json {
        place: OWN_FILE.to_owned(),
        source,
    })?;
    let mut towers = Vec::new();
    for tower in ORDER {
        let missing = |what: &str| SeoulError::Archive {
            reason: format!("{what} has no {tower}"),
        };
        let b = fact.towers.get(tower).ok_or_else(|| missing(BELOW_FACT))?;
        let o = &own.towers.get(tower).ok_or_else(|| missing(OWN_FILE))?.stair;
        let stair = map(vec![
            (POLY_KEY, pts(&o.poly)?),
            (key::OPEN, pts(&b.stair.open)?),
            (YAW_KEY, num(o.yaw)?),
            (key::WALL_T, num(o.wall_t)?),
            (key::ARRIVAL, pts(&o.arrival)?),
        ])?;
        let shaft = map(vec![
            (key::POLY, pts(&b.shaft.poly)?),
            (DOOR_X_KEY, num(b.shaft.door_x)?),
            (FACE_KEY, pts(&b.shaft.face)?),
            (key::DOOR, pts(&door_span(&b.shaft)?)?),
            (key::WALL_T, num(b.shaft.wall_t)?),
        ])?;
        let landing = map(vec![(key::POLY, pts(&b.landing.poly)?)])?;
        towers.push((
            tower,
            map(vec![
                (Z_KEY, num(b.z)?),
                (key::STAIR, stair),
                (key::SHAFT, shaft),
                (LANDING_KEY, landing),
            ])?,
        ));
    }
    map(towers)
}

/// The keys of the table's rows besides those [`read`] reads.
const POLY_KEY: &str = key::POLY;
const YAW_KEY: &str = "yaw";
const DOOR_X_KEY: &str = "doorX";
const FACE_KEY: &str = "face";
const LANDING_KEY: &str = "landing";
const Z_KEY: &str = "z";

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

/// Each tower's places from the Towers page in `folder`: its `BelowHeads` and `LobbyOpenings` tables.
pub fn read(folder: &Path) -> Result<BTreeMap<TowerKey, Places>> {
    let at = At::new(TOWERS_SECTION);
    let tree = read_tree(&folder.join(format!("{}{MODULE_EXT}", section_module(TOWERS_SECTION))))?;
    let section = at.map(&tree, TOWERS_SECTION)?;
    let all = at.map(at.get(section, key::BELOW_HEADS, TOWERS_SECTION)?, key::BELOW_HEADS)?;
    places(&at, all, section)
}

/// Each tower's places for the run: the heads from their sources ([`below_heads`] on `repo`), the street entrance from
/// the committed Towers page in `folder` (`studio/context`).
pub fn read_run(repo: &Path, folder: &Path) -> Result<BTreeMap<TowerKey, Places>> {
    let at = At::new(TOWERS_SECTION);
    // LobbyOpenings is literal on the section root. Parts and their page joins are not run inputs.
    let page = luaupage::read_page_file(&folder.join(format!("{}{MODULE_EXT}", section_module(TOWERS_SECTION))))?;
    let section = at.map(&page.ret, TOWERS_SECTION)?;
    let heads = below_heads(repo)?;
    places(&at, at.map(&heads, key::BELOW_HEADS)?, section)
}

/// Each tower's places from the heads table `all` and the Towers page's `section`'s `LobbyOpenings`.
fn places(at: &At<'_>, all: &Map, section: &Map) -> Result<BTreeMap<TowerKey, Places>> {
    let at = *at;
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
