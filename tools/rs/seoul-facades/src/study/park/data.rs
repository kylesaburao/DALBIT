//! The study's `PARK` data (html line 1156, cut verbatim to `data/park.json`), read into typed records.
//!
//! The data is the Sky Garden's plan as `SkyGardenPlan.luau` writes it, in garden-plan studs, read through serde_json
//! (the study's arrays as tuples); a file of the wrong shape is [`FacadeError::Data`]. `guardTop`, which `buildPark`
//! doesn't read, is skipped.

use serde::Deserialize;

use crate::{FacadeError, Result};

/// The data's file under `data/`.
const PARK_FILE: &str = "park.json";
/// The data, embedded.
const PARK_JSON: &str = include_str!("../../../data/park.json");

/// The pool (`G.pool`, read at html lines 1191 to 1196).
#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(from = "PoolRow")]
pub struct Pool {
    /// `pr`: the pool's rectangle, x0, y0, x1, y1.
    pub rect: [f64; 4],
    /// The water's rectangles.
    pub waters: Vec<[f64; 4]>,
    /// `pm`: the water's top, the rim's width and the rim's top.
    pub rim: [f64; 3],
    /// `ld`: the landing's rectangle.
    pub landing: [f64; 4],
}

/// The jeongja (`G.pav`, read at html lines 1199 to 1211).
#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(from = "PavRow")]
pub struct Pavilion {
    /// `pc`: its centre, x and y.
    pub centre: [f64; 2],
    /// The plinth's rectangle.
    pub plinth: [f64; 4],
    /// The floor's rectangle.
    pub floor: [f64; 4],
    /// The posts' centres.
    pub posts: Vec<[f64; 2]>,
    /// `pz`: the plinth's top, the floor's top and the posts' height.
    pub heights: [f64; 3],
}

/// One pine (`G.pines`, html lines 1221 to 1225).
#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(from = "PineRow")]
pub struct Pine {
    /// The trunk's foot, x, y, z.
    pub foot: [f64; 3],
    /// The trunk's head, x, y, z.
    pub head: [f64; 3],
    /// The trunk's half width.
    pub half: f64,
    /// The needle pads: x, y, z and radius.
    pub pads: Vec<[f64; 4]>,
}

/// One maple (`G.maples`, html lines 1226 to 1229).
#[derive(Clone, Debug, PartialEq, Deserialize)]
#[serde(from = "MapleRow")]
pub struct Maple {
    /// The trunk's foot, x, y, z, then its half width.
    pub foot: [f64; 4],
    /// The trunk's head, x, y, z.
    pub head: [f64; 3],
    /// Red when truthy (`m[5] ? 'maple' : 'green'`).
    pub red: f64,
    /// The leaf clumps: x, y, z and radius.
    pub leaves: Vec<[f64; 4]>,
}

/// The study's `PARK`, the fields `buildPark` reads (`guardTop` it doesn't).
#[derive(Clone, Debug, PartialEq, Deserialize)]
pub struct Park {
    /// The lawns: x0, y0, x1, y1, height.
    pub beds: Vec<[f64; 5]>,
    /// The stone terraces: x0, y0, x1, y1, bottom, top.
    pub bodies: Vec<[f64; 6]>,
    /// The paths: x0, y0, x1, y1, height, stone when truthy.
    pub paving: Vec<[f64; 6]>,
    /// The stairs: x0, y0, x1, y1, base, rise.
    pub stairs: Vec<[f64; 6]>,
    /// The oak deck: x0, y0, x1, y1, height.
    pub deck: [f64; 5],
    /// The garden's core: x0, y0, x1, y1.
    pub core: [f64; 4],
    /// The pool.
    pub pool: Pool,
    /// The stepping stones: x, y, width, depth.
    pub stones: Vec<[f64; 4]>,
    /// The jeongja.
    pub pav: Pavilion,
    /// The telescopes: x, y.
    pub scopes: Vec<[f64; 2]>,
    /// The benches: x0, y0, x1, y1, base.
    pub benches: Vec<[f64; 5]>,
    /// The bollards: x, y.
    pub bollards: Vec<[f64; 2]>,
    /// The uplights: x, y, z.
    pub uplights: Vec<[f64; 3]>,
    /// The pines.
    pub pines: Vec<Pine>,
    /// The maples.
    pub maples: Vec<Maple>,
    /// The bamboo culms: x, y, base, height, half width, crown radius.
    pub culms: Vec<[f64; 6]>,
    /// The azaleas: x, y, base, radius, height.
    pub azaleas: Vec<[f64; 5]>,
    /// The rocks: x, y, base, x size, y size, height.
    pub rocks: Vec<[f64; 6]>,
}

/// `G.pool` as the data writes it: `pr`, the waters, `pm` and `ld` (html lines 1191 and 1196).
type PoolRow = ([f64; 4], Vec<[f64; 4]>, [f64; 3], [f64; 4]);
/// `G.pav` as the data writes it: `pc`, the plinth, the floor, the posts and `pz` (html line 1199).
type PavRow = ([f64; 2], [f64; 4], [f64; 4], Vec<[f64; 2]>, [f64; 3]);
/// A pine as the data writes it: foot, head, half width and pads (html lines 1222 to 1224).
type PineRow = ([f64; 3], [f64; 3], f64, Vec<[f64; 4]>);
/// A maple as the data writes it: the foot's x, y, z and half width, the head, the colour and the leaves (html lines
/// 1227 and 1228).
type MapleRow = (f64, f64, f64, f64, [f64; 3], f64, Vec<[f64; 4]>);

impl From<PoolRow> for Pool {
    fn from((rect, waters, rim, landing): PoolRow) -> Self {
        Self {
            rect,
            waters,
            rim,
            landing,
        }
    }
}

impl From<PavRow> for Pavilion {
    fn from((centre, plinth, floor, posts, heights): PavRow) -> Self {
        Self {
            centre,
            plinth,
            floor,
            posts,
            heights,
        }
    }
}

impl From<PineRow> for Pine {
    fn from((foot, head, half, pads): PineRow) -> Self {
        Self { foot, head, half, pads }
    }
}

impl From<MapleRow> for Maple {
    fn from((x, y, z, half, head, red, leaves): MapleRow) -> Self {
        Self {
            foot: [x, y, z, half],
            head,
            red,
            leaves,
        }
    }
}

impl Park {
    /// The embedded data, read.
    pub fn load() -> Result<Self> {
        Self::parse(PARK_JSON)
    }

    /// `text` read as the study's `PARK`.
    pub fn parse(text: &str) -> Result<Self> {
        serde_json::from_str(text).map_err(|e| FacadeError::Data {
            file: PARK_FILE,
            detail: e.to_string(),
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_embedded_data_reads() {
        let park = Park::load();
        assert!(park.is_ok(), "{park:?}");
    }

    #[test]
    fn a_missing_field_or_a_short_record_is_a_data_error() {
        let bad = |text: &str| matches!(Park::parse(text), Err(FacadeError::Data { file: PARK_FILE, .. }));
        assert!(bad("{}"));
        assert!(bad("[]"));
        let short_pool = PARK_JSON.replacen("\"pool\":[", "\"pool\":[[0,0,0,0],", 1);
        assert!(bad(&short_pool));
    }
}
