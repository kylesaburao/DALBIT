//! The Towers section's tables besides its rows, after them in today's order: `Show`, `Lifts`, `Terraces`, `Facade`
//! and `FacadeCount` (`seoul_towers.py`'s `section`).
//!
//! - **Show** `{ Venue, Runs = { { Model, Run } } }`: each run's Model by its global Models index (the run element's
//!   first Models row, its run Model), as `SeoulTowers.read` checks it.
//! - **Lifts** and **Terraces**: the ground level's and the lift stops' tables (G3 and G5), empty until those packages
//!   land; with no `Lifts` row a tower's bank is off, as `LiftTowerRows` reads it.
//! - **Facade** `{ detail, towers }` with no facade rows (`FacadeCount` 0 per tower), as `seoul_towers.facade_view`
//!   writes a kit tower: each tower one ring pair, its grade footprint at the street and at `LOBBY_TOP`, its top
//!   there, so the rule builds nothing. Its `detail` holds the values `SeoulTowers.read` checks (the Meta group and the
//!   rule's limits and counts); the rule's finishes and sizes are read only for a section, and no tower has one.
//!
//! The ArchDomains go to the facts (`facts/towers.json`), which `SeoulShowPlan` reads; the other tables of today's
//! Python Towers (Frame, LobbyOpenings, Arrivals, BelowHeads, SkyFloors, Galleries, Lowest) have no reader in the
//! Luau, and their ground-level successors are G3's.

use luaupage::{Map, Number, Value};
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::rows::names::VENUE_ID;

use crate::game::seal::glyphs::hangul;
use crate::names::ElementId;
use crate::page::element::{META_GROUP, rows_id};
use crate::run::error::{Result, RunError};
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
    let after = vec![
        (KEY_SHOW.to_owned(), Value::Map(show)),
        // TODO(G3, G5): the lift stops' rows, `{ [towerKey]: { [floorKey]: row } }`.
        (KEY_LIFTS.to_owned(), Value::Map(Map::new())),
        // TODO(G3): the terraces, `{ [towerKey]: { z, outline } }`.
        (KEY_TERRACES.to_owned(), Value::Map(Map::new())),
        (KEY_FACADE.to_owned(), Value::Map(facade)),
        (KEY_FACADE_COUNT.to_owned(), Value::Map(map(counts)?)),
    ];
    Ok(SectionExtras {
        before: Vec::new(),
        after,
        typed: Vec::new(),
    })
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
