//! The hall inputs the service lift stands back from, as b6 publishes them per tower in `facts/towers.json` (SCHEMA
//! 3): the doors (kind, centre, clear width, frame on each side, head, and the glass line's inner face as a plan
//! segment over the clear width), the hall (its floor outline, counter-clockwise, and its floor and ceiling z), the
//! core (an outline), and the columns and jambs (outlines with z ranges), all in plan studs. Their one reader is
//! [`read`], which takes the fact's path: until b6's turn lands the fact, the crate reads its copy at [`FIXTURE`].
//! A tower's fields this crate doesn't read are ignored; the records it reads deny unknown fields.

use std::collections::BTreeMap;
use std::path::Path;

use serde::Deserialize;

use crate::error::{BelowError, Result, page};

/// The fact's schema this reader takes.
pub const SCHEMA: u32 = 3;
/// The crate's copy of b6's fact (b6-64-item30 at 4e30e1ddd, `tools/rs/seoul-facades/facts/towers.json`), under the
/// crate.
pub const FIXTURE: &str = "tests/fixtures/towers.json";

/// A plan point.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Point {
    /// x.
    pub x: f64,
    /// y.
    pub y: f64,
}

/// A plan segment.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Segment {
    /// The start.
    pub a: Point,
    /// The end.
    pub b: Point,
}

/// A door's kind.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum DoorKind {
    /// A door from the Stadium's passage into the tower's hall.
    Stadium,
    /// A door from the street.
    Street,
}

/// One tower door.
#[derive(Clone, Copy, Debug, PartialEq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct TowerDoor {
    /// The kind.
    pub kind: DoorKind,
    /// The opening's centre.
    pub centre: Point,
    /// The clear width.
    pub clear: f64,
    /// The frame on each side.
    pub frame: f64,
    /// The door's head.
    pub head: f64,
    /// The glass line's inner face over the clear width, as a plan segment.
    pub glass: Segment,
}

/// The hall's floor.
#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct Hall {
    /// The floor's outline, counter-clockwise, as x, y pairs.
    pub outline: Vec<[f64; 2]>,
    /// The floor's z.
    pub floor_z: f64,
    /// The ceiling's z.
    pub ceiling_z: f64,
}

/// An outline with its z range (a column's casing or a jamb).
#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Upright {
    /// The plan outline, as x, y pairs.
    pub outline: Vec<[f64; 2]>,
    /// Its bottom and top z.
    pub z: [f64; 2],
}

/// One tower's hall inputs (module doc).
#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct HallInputs {
    /// The tower's key (`Needle`, `Gust`, `SkyGate`), the Towers' landing path segment.
    pub key: String,
    /// Its doors.
    pub doors: Vec<TowerDoor>,
    /// Its hall.
    pub hall: Hall,
    /// The ground lift core's outline, as x, y pairs.
    pub core: Vec<[f64; 2]>,
    /// The columns' casings.
    pub columns: Vec<Upright>,
    /// The passage jambs.
    pub jambs: Vec<Upright>,
}

/// The fact's shape, as far as this reader goes.
#[derive(Deserialize)]
struct Fact {
    /// The schema.
    schema: u32,
    /// Each tower.
    towers: Vec<HallInputs>,
}

/// Every tower's hall inputs from the fact at `path`, by key.
pub fn read(path: &Path) -> Result<BTreeMap<String, HallInputs>> {
    let text = std::fs::read_to_string(path).map_err(|e| BelowError::Io(format!("{}: {e}", path.display())))?;
    let fact: Fact = serde_json::from_str(&text).map_err(|e| page(format!("{}: {e}", path.display())))?;
    if fact.schema != SCHEMA {
        return Err(page(format!(
            "{}: schema {}, not {SCHEMA}",
            path.display(),
            fact.schema
        )));
    }
    Ok(fact.towers.into_iter().map(|t| (t.key.clone(), t)).collect())
}
