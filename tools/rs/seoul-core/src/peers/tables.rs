//! The section tables a page's peers carry beside the rows: Towers' `Terraces` (`seoul_roof_fit.terrace_outline_of` and
//! `terrace_of`), Production's `Rig.Rings` (`seoul_production_rig._ring`'s fields), `Rig.Hangers` with their saddles
//! and `Rig.Trusses` (`seoul_production_rig`'s row shapes), its portal (`Rig.Footings`, `Rig.Columns` and `Rig.Beams`)
//! and its `Fixtures`. An absent table is empty, as the
//! Python's `.get(key, {})` reads it.

use luaupage::{Map, Value};

use crate::error::SeoulError;
use crate::facts::tower_key::TowerKey;
use crate::facts::{
    Fixture, Hanger, RigBar, RigBox, RigColumn, RigPortal, RigRing, RigTruss, Saddle, Terrace, TerraceEnd,
};
use crate::peers::key::{
    BEAM_A, BEAM_B, BEAM_H, BEAM_W, BOX_C, BOX_S, BOX_YAW, COLUMN_CAP, COLUMN_TOP, E_INNER, E_OUTER, FIXTURES, FX_POS,
    FX_SIZE, HANGER_SADDLE, ID, RIG, RIG_BEAMS, RIG_COLUMNS, RIG_FOOTINGS, RIG_HANGERS, RIG_RINGS, RIG_TRUSSES,
    RING_CENTRE, RING_IN, RING_MATERIAL, RING_OUT, RING_ROLE, RING_SEGMENTS, RING_TOP, RING_Z_MIN, SADDLE_ANGLES,
    SADDLE_C, SADDLE_SEAT, SADDLE_SIZE, TERRACE_ENDS, TERRACE_OUTLINE, TERRACES, TRUSS_CHORDS, TRUSS_DIAGONALS,
    TRUSS_VERTICALS, Z,
};
use crate::peers::value::At;

/// A terrace's end count.
const TERRACE_END_COUNT: usize = 2;

/// Production's rig tables.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Rig {
    /// `Rig.Rings`.
    pub rings: Vec<RigRing>,
    /// `Rig.Hangers`.
    pub hangers: Vec<Hanger>,
    /// `Rig.Trusses`.
    pub trusses: Vec<RigTruss>,
}

/// Towers' terraces, in the table's order.
pub fn terraces(at: At<'_>, table: &Map) -> Result<Vec<Terrace>, SeoulError> {
    let Some(v) = table.get(TERRACES) else {
        return Ok(Vec::new());
    };
    if v.is_empty_table() {
        return Ok(Vec::new());
    }
    let rows = at.map(v, TERRACES)?;
    rows.iter()
        .map(|(key, row)| terrace(at, key, row, &format!("{TERRACES}.{key}")))
        .collect()
}

fn terrace(at: At<'_>, key: &str, row: &Value, place: &str) -> Result<Terrace, SeoulError> {
    let m = at.map(row, place)?;
    let outline = at
        .list(at.get(m, TERRACE_OUTLINE, place)?, place)?
        .iter()
        .enumerate()
        .map(|(i, p)| at.vec2(p, &format!("{place}.{TERRACE_OUTLINE}[{}]", i + 1)))
        .collect::<Result<Vec<_>, _>>()?;
    let ends_place = format!("{place}.{TERRACE_ENDS}");
    let ends = at
        .list(at.get(m, TERRACE_ENDS, place)?, &ends_place)?
        .iter()
        .enumerate()
        .map(|(i, e)| {
            let p = format!("{ends_place}[{}]", i + 1);
            let e = at.map(e, &p)?;
            Ok(TerraceEnd {
                inner: at.vec2(at.get(e, E_INNER, &p)?, &format!("{p}.{E_INNER}"))?,
                outer: at.vec2(at.get(e, E_OUTER, &p)?, &format!("{p}.{E_OUTER}"))?,
            })
        })
        .collect::<Result<Vec<_>, SeoulError>>()?;
    let n = ends.len();
    let ends: [TerraceEnd; TERRACE_END_COUNT] = ends
        .try_into()
        .map_err(|_| at.error(&ends_place, &format!("{n} ends, not {TERRACE_END_COUNT}")))?;
    let key = TowerKey::from_key(key).ok_or_else(|| at.error(place, &format!("{key} is no tower's key")))?;
    Ok(Terrace {
        key,
        outline,
        ends,
        z: at.number_at(m, Z, place)?,
    })
}

/// Production's rig tables.
pub fn rig(at: At<'_>, table: &Map) -> Result<Rig, SeoulError> {
    let Some(v) = table.get(RIG) else {
        return Ok(Rig::default());
    };
    if v.is_empty_table() {
        return Ok(Rig::default());
    }
    let m = at.map(v, RIG)?;
    let place = |key: &str, i: usize| format!("{RIG}.{key}[{}]", i + 1);
    let rings = at
        .list_or_none(m, RIG_RINGS, RIG)?
        .iter()
        .enumerate()
        .map(|(i, r)| ring(at, r, &place(RIG_RINGS, i)))
        .collect::<Result<_, _>>()?;
    let hangers = at
        .list_or_none(m, RIG_HANGERS, RIG)?
        .iter()
        .enumerate()
        .map(|(i, h)| hanger(at, h, &place(RIG_HANGERS, i)))
        .collect::<Result<_, _>>()?;
    let trusses = at
        .list_or_none(m, RIG_TRUSSES, RIG)?
        .iter()
        .enumerate()
        .map(|(i, t)| truss(at, t, &place(RIG_TRUSSES, i)))
        .collect::<Result<_, _>>()?;
    Ok(Rig {
        rings,
        hangers,
        trusses,
    })
}

/// Production's portal: `Rig.Footings`, `Rig.Columns` and `Rig.Beams` (`seoul_production_rig.envelopes`' rows), each
/// absent table empty.
pub fn portal(at: At<'_>, table: &Map) -> Result<RigPortal, SeoulError> {
    let Some(v) = table.get(RIG) else {
        return Ok(RigPortal::default());
    };
    if v.is_empty_table() {
        return Ok(RigPortal::default());
    }
    let m = at.map(v, RIG)?;
    let place = |key: &str, i: usize| format!("{RIG}.{key}[{}]", i + 1);
    let footings = at
        .list_or_none(m, RIG_FOOTINGS, RIG)?
        .iter()
        .enumerate()
        .map(|(i, r)| rig_box(at, at.map(r, &place(RIG_FOOTINGS, i))?, &place(RIG_FOOTINGS, i)))
        .collect::<Result<_, _>>()?;
    let columns = at
        .list_or_none(m, RIG_COLUMNS, RIG)?
        .iter()
        .enumerate()
        .map(|(i, r)| {
            let p = place(RIG_COLUMNS, i);
            let c = at.map(r, &p)?;
            Ok(RigColumn {
                row: rig_box(at, c, &p)?,
                top: at.number_at(c, COLUMN_TOP, &p)?,
                cap: at.bool_at(c, COLUMN_CAP, &p)?,
            })
        })
        .collect::<Result<_, SeoulError>>()?;
    let beams = at
        .list_or_none(m, RIG_BEAMS, RIG)?
        .iter()
        .enumerate()
        .map(|(i, r)| bar(at, at.map(r, &place(RIG_BEAMS, i))?, &place(RIG_BEAMS, i)))
        .collect::<Result<_, _>>()?;
    Ok(RigPortal {
        footings,
        columns,
        beams,
    })
}

/// A box row (`seoul_production_rig._box`).
fn rig_box(at: At<'_>, m: &Map, place: &str) -> Result<RigBox, SeoulError> {
    Ok(RigBox {
        id: at.string_at(m, ID, place)?,
        c: at.vec3_at(m, BOX_C, place)?,
        s: at.vec3_at(m, BOX_S, place)?,
        yaw: at.number_at(m, BOX_YAW, place)?,
    })
}

fn ring(at: At<'_>, v: &Value, place: &str) -> Result<RigRing, SeoulError> {
    let m = at.map(v, place)?;
    Ok(RigRing {
        id: at.string_at(m, ID, place)?,
        role: string_or_empty(at, m, RING_ROLE, place)?,
        material: string_or_empty(at, m, RING_MATERIAL, place)?,
        centre: at.vec2(at.get(m, RING_CENTRE, place)?, &format!("{place}.{RING_CENTRE}"))?,
        inner_r: at.number_at(m, RING_IN, place)?,
        outer_r: at.number_at(m, RING_OUT, place)?,
        z_min: at.number_at(m, RING_Z_MIN, place)?,
        z_max: at.number_at(m, RING_TOP, place)?,
        segments: at.count_at(m, RING_SEGMENTS, place)?,
    })
}

/// The string at `key`, or an empty one when the row has no `key` (a hand-built table's ring).
fn string_or_empty(at: At<'_>, m: &Map, key: &str, place: &str) -> Result<String, SeoulError> {
    if m.get(key).is_some() {
        at.string_at(m, key, place)
    } else {
        Ok(String::new())
    }
}

/// A beam row (`seoul_production_rig._beam`).
fn bar(at: At<'_>, m: &Map, place: &str) -> Result<RigBar, SeoulError> {
    Ok(RigBar {
        id: at.string_at(m, ID, place)?,
        a: at.vec3_at(m, BEAM_A, place)?,
        b: at.vec3_at(m, BEAM_B, place)?,
        w: at.number_at(m, BEAM_W, place)?,
        h: at.number_at(m, BEAM_H, place)?,
    })
}

fn hanger(at: At<'_>, v: &Value, place: &str) -> Result<Hanger, SeoulError> {
    let m = at.map(v, place)?;
    let saddle = match m.get(HANGER_SADDLE) {
        None => None,
        Some(s) => {
            let p = format!("{place}.{HANGER_SADDLE}");
            let s = at.map(s, &p)?;
            Some(Saddle {
                id: at.string_at(s, ID, &p)?,
                seat: at.vec3_at(s, SADDLE_SEAT, &p)?,
                c: at.vec3_at(s, SADDLE_C, &p)?,
                size: at.vec3_at(s, SADDLE_SIZE, &p)?,
                angles: at.vec3_at(s, SADDLE_ANGLES, &p)?,
            })
        }
    };
    Ok(Hanger {
        bar: bar(at, m, place)?,
        saddle,
    })
}

fn truss(at: At<'_>, v: &Value, place: &str) -> Result<RigTruss, SeoulError> {
    let m = at.map(v, place)?;
    let bars = |key: &str| -> Result<Vec<RigBar>, SeoulError> {
        let p = format!("{place}.{key}");
        at.list(at.get(m, key, place)?, &p)?
            .iter()
            .enumerate()
            .map(|(i, b)| {
                let q = format!("{p}[{}]", i + 1);
                bar(at, at.map(b, &q)?, &q)
            })
            .collect()
    };
    Ok(RigTruss {
        chords: bars(TRUSS_CHORDS)?,
        verticals: bars(TRUSS_VERTICALS)?,
        diagonals: bars(TRUSS_DIAGONALS)?,
    })
}

/// Production's fixtures.
pub fn fixtures(at: At<'_>, table: &Map) -> Result<Vec<Fixture>, SeoulError> {
    at.list_or_none(table, FIXTURES, at.section)?
        .iter()
        .enumerate()
        .map(|(i, f)| {
            let place = format!("{FIXTURES}[{}]", i + 1);
            let m = at.map(f, &place)?;
            Ok(Fixture {
                id: at.string_at(m, ID, &place)?,
                position: at.vec3_at(m, FX_POS, &place)?,
                size: at.vec3_at(m, FX_SIZE, &place)?,
            })
        })
        .collect()
}
