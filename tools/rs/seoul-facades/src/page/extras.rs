//! The Towers section's tables besides its rows, after them in today's order: `Show`, `Lifts`, `LobbyOpenings`,
//! `Terraces`, `BelowHeads`, `Facade` and `FacadeCount` (`seoul_towers.py`'s `section`).
//!
//! - **Show** `{ Venue, Runs = { { Model, Run } } }`: each run's Model by its global Models index (the run element's
//!   first Models row, its run Model), as `SeoulTowers.read` checks it.
//! - **Lifts** `{ [towerKey]: { [floorKey]: row } }`: every lift stop's row (`run::lifts::LiftFact`, the fields
//!   `LiftTowerRows` reads, a turned lobby's `turn` and `pivot` `{ x, y }` last), lowest first.
//! - **LobbyOpenings** `{ [towerKey]: { { kind, poly, z0, z1 } } }`: G3b's hall's openings (`run::openings`, the
//!   street entrance's cut), whose entrance `game::ground::places` reads back;
//! - **Terraces**: none per tower, G3b's hall having no terrace (brief 64 item 27: no data from today's towers);
//! - **BelowHeads**: kept as the committed Towers page holds it ([`kept`]): Below's landings, which G3's ground level
//!   reads back (`game::ground::places`).
//! - **Facade** `{ detail, towers }` with no facade rows (`FacadeCount` 0 per tower), as `seoul_towers.facade_view`
//!   writes a kit tower: each tower one ring pair, its grade footprint at the street and at `LOBBY_TOP`, its top
//!   there, so the rule builds nothing. Its `detail` holds the values `SeoulTowers.read` checks (the Meta group and the
//!   rule's limits and counts); the rule's finishes and sizes are read only for a section, and no tower has one.
//!
//! The ArchDomains go to the facts (`facts/towers.json`) and to the clients' plan's `Towers` table
//! (`SeoulShowPlan.luau`, [`crate::page::show_plan`]); the other tables of today's Python Towers (Frame, Arrivals,
//! SkyFloors, Galleries, Lowest) have no reader in the Luau.

use std::path::Path;

use luaupage::{Map, Number, Value, read_tree};
use seoul_core::assemble::headers::MODULE_EXT;
use seoul_core::assemble::section_module;
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::peers::key::{X, Y};
use seoul_core::rows::names::VENUE_ID;

use crate::game::ground::places::key;
use crate::game::seal::glyphs::hangul;
use crate::names::ElementId;
use crate::page::element::{META_GROUP, SECTION, rows_id};
use crate::run::error::{Result, RunError};
use crate::run::lifts::LiftFact;
use crate::run::{GRADE_Y, RunOut, TowerRun};

/// The Show table's key and fields (`SeoulTowers.luau`'s `NAMES`).
pub const KEY_SHOW: &str = "Show";
/// The Show table's venue.
pub const SHOW_VENUE: &str = "Venue";
/// The Show table's runs.
pub const SHOW_RUNS: &str = "Runs";
/// A run row's Model.
pub const RUN_MODEL: &str = "Model";
/// A run row's run id.
pub const RUN_ID: &str = "Run";
/// The lift stops' table (`LiftTowerRows`).
pub const KEY_LIFTS: &str = "Lifts";
/// The terraces' table.
pub const KEY_TERRACES: &str = "Terraces";
/// The lobby's openings by tower (the street entrance's among them).
pub const KEY_LOBBY_OPENINGS: &str = "LobbyOpenings";
/// The below-street heads by tower (Below's landings).
pub const KEY_BELOW_HEADS: &str = "BelowHeads";
/// The tables kept from the committed page, in the order they are written.
pub const KEPT: [&str; 1] = [KEY_BELOW_HEADS];
/// The facade's table and its fields (`SeoulTowersFacade`'s `Facade`, `Detail` and `RawTower`).
pub const KEY_FACADE: &str = "Facade";
/// Its facade rule's per-tower counts.
pub const KEY_FACADE_COUNT: &str = "FacadeCount";
/// The facade's detail.
pub const FACADE_DETAIL: &str = "detail";
/// The facade's towers.
pub const FACADE_TOWERS: &str = "towers";

/// `seoul_towers_rows.MIN_LEG` (`studio/context/seoul_towers_rows.py:37`): a wedge side shorter than this is
/// degenerate.
pub const MIN_LEG: f64 = 1e-2;
/// `seoul_towers_rows.UNIT_EPS` (`studio/context/seoul_towers_rows.py:38`): a vector shorter than this has no
/// direction.
pub const UNIT_EPS: f64 = 1e-3;
/// `seoul_towers_facade.BAY_TIE` (`studio/context/seoul_towers_facade.py:103`): bay widths this close are equal.
pub const BAY_TIE: f64 = 1e-3;
/// `seoul_towers_values.CHUNK_CAP` (`studio/context/seoul_towers_values.py:83`): parts a chunk model holds at most.
pub const CHUNK_CAP: i64 = 1000;
/// A facade rule's count for a tower with no section.
const NO_FACADE_ROWS: i64 = 0;

/// The section's extras (module doc), with each Models index from `assembly`'s numbering.
pub fn extras(run: &RunOut, assembly: &Assembly) -> Result<SectionExtras> {
    let model = |id: &ElementId| -> Result<Number> {
        let pos = assembly
            .numbering
            .position(&rows_id(id)?)
            .ok_or_else(|| RunError::Value(format!("{id}: no element in the section")))?;
        int(i64::from(assembly.numbering.first_model(pos)))
    };
    let mut runs = Vec::new();
    for tower in &run.towers {
        for r in &tower.index.runs {
            runs.push(Value::Map(map(vec![
                (RUN_MODEL, Value::Number(model(&r.element)?)),
                (RUN_ID, Value::str(r.id.clone())),
            ])?));
        }
    }
    let show = map(vec![(SHOW_VENUE, Value::str(VENUE_ID)), (SHOW_RUNS, Value::List(runs))])?;
    let mut towers = Vec::new();
    let mut counts = Vec::new();
    for tower in &run.towers {
        towers.push(Value::Map(facade_tower(
            run,
            tower,
            model(&ElementId::container(tower.tower))?,
        )?));
        counts.push((tower.tower.key(), Value::Number(int(NO_FACADE_ROWS)?)));
    }
    let facade = map(vec![
        (FACADE_DETAIL, Value::Map(detail()?)),
        (FACADE_TOWERS, Value::List(towers)),
    ])?;
    let mut after = vec![
        (KEY_SHOW.to_owned(), Value::Map(show)),
        (KEY_LIFTS.to_owned(), Value::Map(lifts(run)?)),
        (KEY_LOBBY_OPENINGS.to_owned(), Value::Map(openings(run)?)),
        (KEY_TERRACES.to_owned(), Value::Map(map::<String>(Vec::new())?)),
    ];
    for key in KEPT {
        let value = run
            .kept
            .iter()
            .find(|(k, _)| k == key)
            .map(|(_, v)| v.clone())
            .ok_or_else(|| RunError::Value(format!("the run kept no {key}")))?;
        after.push((key.to_owned(), value));
    }
    after.extend([
        (KEY_FACADE.to_owned(), Value::Map(facade)),
        (KEY_FACADE_COUNT.to_owned(), Value::Map(map(counts)?)),
    ]);
    Ok(SectionExtras {
        before: Vec::new(),
        after,
        typed: Vec::new(),
    })
}

/// The tables [`KEPT`] as the committed Towers page in `folder` (`studio/context`) holds them.
pub fn kept(folder: &Path) -> Result<Vec<(String, Value)>> {
    let tree = read_tree(&folder.join(format!("{}{MODULE_EXT}", section_module(SECTION))))?;
    let section = tree
        .as_map()
        .ok_or_else(|| RunError::Value(format!("the committed {SECTION} page is not a table")))?;
    KEPT.iter()
        .map(|key| {
            let value = section
                .get(key)
                .ok_or_else(|| RunError::Value(format!("the committed {SECTION} page has no {key}")))?;
            Ok(((*key).to_owned(), value.clone()))
        })
        .collect()
}

/// The `Lifts` table: each tower with stops, its rows by floor key, lowest first.
fn lifts(run: &RunOut) -> Result<Map> {
    let mut towers = Vec::new();
    for tower in &run.towers {
        if tower.index.lifts.is_empty() {
            continue;
        }
        let rows = tower
            .index
            .lifts
            .iter()
            .map(|l| Ok((l.floor.clone(), Value::Map(lift_row(l)?))))
            .collect::<Result<Vec<_>>>()?;
        towers.push((tower.tower.key().to_owned(), Value::Map(map(rows)?)));
    }
    map(towers)
}

/// The `LobbyOpenings` table: each tower's openings, in their order.
fn openings(run: &RunOut) -> Result<Map> {
    let num = |v: f64| lattice(v).map(Value::Number);
    let mut towers = Vec::new();
    for tower in &run.towers {
        let mut rows = Vec::new();
        for o in &tower.index.openings {
            let poly = o
                .poly
                .iter()
                .map(|p| Ok(Value::Map(map(vec![(X, num(p[0])?), (Y, num(p[1])?)])?)))
                .collect::<Result<Vec<_>>>()?;
            rows.push(Value::Map(map(vec![
                (key::KIND, Value::str(o.kind.clone())),
                (key::POLY, Value::List(poly)),
                (key::Z0, num(o.z[0])?),
                (key::Z1, num(o.z[1])?),
            ])?));
        }
        towers.push((tower.tower.key().to_owned(), Value::List(rows)));
    }
    map(towers)
}

/// One stop's row, in `seoul_towers_lift.lifts_row`'s order.
fn lift_row(l: &LiftFact) -> Result<Map> {
    let num = |v: f64| lattice(v).map(Value::Number);
    let point = |p: [f64; 3]| -> Result<Value> {
        Ok(Value::Map(map(vec![
            ("x", num(p[0])?),
            ("y", num(p[1])?),
            ("z", num(p[2])?),
        ])?))
    };
    let mut row = vec![("z", num(l.z)?)];
    if let Some(storey) = l.storey {
        row.push(("storey", Value::Number(int(i64::from(storey))?)));
    }
    row.push(("path", Value::str(l.path.clone())));
    if let Some(wall) = &l.wall {
        row.push(("wall", Value::str(wall.clone())));
    }
    row.extend([
        ("faceX", num(l.face_x)?),
        ("inward", num(l.inward)?),
        ("door1Y", num(l.door1_y)?),
        ("pitch", num(l.pitch)?),
        ("doors", Value::Number(int(i64::from(l.doors))?)),
        ("depth", num(l.depth)?),
        ("bayWidth", num(l.bay_width)?),
        ("panelD", num(l.panel_d)?),
        ("callPanel", point(l.call_panel)?),
        ("directory", point(l.directory)?),
        ("teleport", point(l.teleport)?),
    ]);
    if let Some(turn) = l.turn {
        row.push(("turn", num(turn)?));
    }
    if let Some([x, y]) = l.pivot {
        row.push(("pivot", Value::Map(map(vec![(X, num(x)?), (Y, num(y)?)])?)));
    }
    map(row)
}

/// The detail's values `SeoulTowers.read` checks, in `facade_detail`'s order.
fn detail() -> Result<Map> {
    map(vec![
        ("people", Value::Number(int(i64::from(datum::TIER.people))?)),
        ("chunkCap", Value::Number(int(CHUNK_CAP)?)),
        ("group", Value::str(META_GROUP)),
        ("minLeg", Value::Number(lattice(MIN_LEG)?)),
        ("unitEps", Value::Number(lattice(UNIT_EPS)?)),
        ("bayTie", Value::Number(lattice(BAY_TIE)?)),
    ])
}

/// One tower's Facade row: its names and its empty facade (module doc), its container's Models index `model`.
fn facade_tower(run: &RunOut, tower: &TowerRun, model: Number) -> Result<Map> {
    let key = tower.tower;
    let row = seoul_towers::towers::row(key);
    let flat: Vec<Value> = tower
        .footprint
        .iter()
        .flat_map(|p| p.iter().map(|c| lattice(*c).map(Value::Number)))
        .collect::<Result<_>>()?;
    let ring = |z: f64| -> Result<Value> {
        Ok(Value::Map(map(vec![
            ("z", Value::Number(lattice(z)?)),
            ("v", Value::List(flat.clone())),
        ])?))
    };
    let [cx, cy] = tower.placement.centre;
    map(vec![
        ("key", Value::str(key.key())),
        ("nameKo", Value::str(hangul(key))),
        ("nameEn", Value::str(row.name)),
        ("sourceId", Value::str(row.mass)),
        (
            "centre",
            Value::Map(map(vec![
                ("x", Value::Number(lattice(cx)?)),
                ("y", Value::Number(lattice(cy)?)),
            ])?),
        ),
        ("sides", Value::Number(int(len(tower.footprint.len())?)?)),
        ("rings", Value::List(vec![ring(GRADE_Y)?, ring(run.lobby_top)?])),
        ("floorStep", Value::Number(lattice(run.floor)?)),
        ("lobbyTop", Value::Number(lattice(run.lobby_top)?)),
        ("top", Value::Number(lattice(run.lobby_top)?)),
        ("seed", Value::Number(int(i64::from(tower.seed))?)),
        ("model", Value::Number(model)),
        ("clearBands", Value::List(Vec::new())),
        ("windows", Value::List(Vec::new())),
    ])
}

/// A map of `entries` in order.
fn map<K: Into<String>>(entries: Vec<(K, Value)>) -> Result<Map> {
    Ok(Map::from_entries(entries.into_iter().map(|(k, v)| (k.into(), v)))?)
}

/// An integer number.
fn int(v: i64) -> Result<Number> {
    Ok(Number::int(v)?)
}

/// A number on the lattice (the nearest lattice value).
fn lattice(v: f64) -> Result<Number> {
    Ok(Number::lattice(v)?)
}

/// A count as an integer.
fn len(n: usize) -> Result<i64> {
    i64::try_from(n).map_err(|_| RunError::Value(format!("{n} is past an i64")))
}
