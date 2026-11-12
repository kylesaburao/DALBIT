//! The section's `PartEstimate` (`seoul_below_layout.part_estimate`, `seoul_below_layout.py:359`): a rough part count
//! per kind from each element's size. [`refresh`] recomputes the two kinds the Below nodes change, rooms (from every
//! room record's w and d) and corridors (from the `Corridors` records' ends), by the Python's formula and
//! densities, and the total as the sum of every kind; the other kinds stay as committed.

use geom::Milli;
use geom::Vec2;
use geom::pymath::dist;
use luaupage::{Map, Number, Value};

use crate::error::{Result, page};
use crate::names::keys;
use crate::tables::field;

/// The section's estimate table.
pub const PART_ESTIMATE: &str = "PartEstimate";
/// The Corridor records.
const CORRIDORS: &str = "Corridors";
/// The estimate's rooms entry.
const ROOMS_KIND: &str = "rooms";
/// Its corridors entry.
const CORRIDORS_KIND: &str = "corridors";
/// Its total, the sum of every other entry.
const TOTAL: &str = "total";
/// The riser records.
const RISERS: &str = "Risers";
/// A riser's vestibule Room.
const VESTIBULE: &str = "vestibule";
/// The dock record.
const DOCK: &str = "Dock";
/// Its hall Room.
const DOCK_HALL: &str = "hall";
/// Its passage Room (`DOCK_PASSAGE`, `seoul_below_kit.py:83`).
const DOCK_PASSAGE: &str = "passage";
/// A corridor's start.
const A: &str = "a";
/// Its end.
const B: &str = "b";

/// `EST["room_base"]` (`seoul_below_base.py:178`).
const ROOM_BASE: f64 = 60.0;
/// `EST["room_per100"]`: parts per 100 square studs of a room's clear area.
const ROOM_PER100: f64 = 14.0;
/// The area `ROOM_PER100` counts per.
const ROOM_AREA: f64 = 100.0;
/// `EST["corridor_base"]`.
const CORRIDOR_BASE: f64 = 12.0;
/// `EST["corridor_per8"]`: parts per 8 studs of a corridor's run.
const CORRIDOR_PER8: f64 = 9.0;
/// The run `CORRIDOR_PER8` counts per.
const CORRIDOR_RUN: f64 = 8.0;

/// The two recomputed kinds.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Estimate {
    /// Rooms.
    pub rooms: i64,
    /// Corridors.
    pub corridors: i64,
}

/// A number's value.
fn value(v: Option<&Value>, what: &str) -> Result<f64> {
    match v {
        Some(Value::Number(n)) => Ok(n.value()),
        _ => Err(page(format!("{what} isn't a number"))),
    }
}

/// A list value's records.
fn records<'v>(section: &'v Map, key: &str) -> Result<impl Iterator<Item = &'v Map>> {
    match section.get(key) {
        Some(Value::List(items)) => Ok(items.iter().filter_map(Value::as_map)),
        _ => Err(page(format!("{key} isn't a list of records"))),
    }
}

/// A plan point's value (an x, y list).
fn point(v: Option<&Value>, what: &str) -> Result<Vec2> {
    match v {
        Some(Value::List(xy)) => match xy.as_slice() {
            [x, y] => Ok(Vec2::new(value(Some(x), what)?, value(Some(y), what)?)),
            _ => Err(page(format!("{what} isn't x, y"))),
        },
        _ => Err(page(format!("{what} isn't a point"))),
    }
}

/// The layout's rooms (`L.rooms`): the `Rooms` records, each riser's vestibule and the dock's hall and passage, which
/// the section exports in their own tables (`seoul_below.py:347`).
fn all_rooms(section: &Map) -> Result<Vec<&Map>> {
    let mut out: Vec<&Map> = records(section, keys::ROOMS)?.collect();
    for r in records(section, RISERS)? {
        out.push(
            r.get(VESTIBULE)
                .and_then(Value::as_map)
                .ok_or_else(|| page("a riser with no vestibule"))?,
        );
    }
    let dock = section
        .get(DOCK)
        .and_then(Value::as_map)
        .ok_or_else(|| page("no Dock table"))?;
    for key in [DOCK_HALL, DOCK_PASSAGE] {
        out.push(
            dock.get(key)
                .and_then(Value::as_map)
                .ok_or_else(|| page(format!("the Dock has no {key}")))?,
        );
    }
    Ok(out)
}

/// `int(round(v))`: Python's round, ties to even.
fn py_round(v: f64) -> i64 {
    // as: a rounded estimate, far inside i64.
    v.round_ties_even() as i64
}

/// The rooms' and corridors' estimates from the section's records (module doc).
pub fn of(section: &Map) -> Result<Estimate> {
    let mut rooms = 0.0;
    for r in all_rooms(section)? {
        let (w, d) = (
            value(r.get(field::W), "a room's w")?,
            value(r.get(field::D), "a room's d")?,
        );
        rooms += ROOM_BASE + ROOM_PER100 * w * d / ROOM_AREA;
    }
    let mut corridors = 0.0;
    for c in records(section, CORRIDORS)? {
        let (a, b) = (point(c.get(A), "a corridor's a")?, point(c.get(B), "a corridor's b")?);
        corridors += CORRIDOR_BASE + CORRIDOR_PER8 * dist(a, b) / CORRIDOR_RUN;
    }
    Ok(Estimate {
        rooms: py_round(rooms),
        corridors: py_round(corridors),
    })
}

/// Recomputes the section's `PartEstimate` rooms, corridors and total (module doc); gives the new estimate.
pub fn refresh(section: &mut Map) -> Result<Estimate> {
    let est = of(section)?;
    let table = match section.get_mut(PART_ESTIMATE) {
        Some(Value::Map(m)) => m,
        _ => return Err(page("no PartEstimate table")),
    };
    for (kind, n) in [(ROOMS_KIND, est.rooms), (CORRIDORS_KIND, est.corridors)] {
        *table
            .get_mut(kind)
            .ok_or_else(|| page(format!("PartEstimate has no {kind}")))? = whole(n)?;
    }
    let mut total = 0.0;
    for (kind, v) in table.iter() {
        if kind != TOTAL {
            total += value(Some(v), "a PartEstimate entry")?;
        }
    }
    *table.get_mut(TOTAL).ok_or_else(|| page("PartEstimate has no total"))? = whole(py_round(total))?;
    Ok(est)
}

/// A whole number as a page value.
fn whole(n: i64) -> Result<Value> {
    // as: a part estimate, exact in f64.
    let m = Milli::from_f64(n as f64).map_err(|e| page(format!("{n}: {e}")))?;
    Ok(Value::Number(Number::Lattice(m)))
}
