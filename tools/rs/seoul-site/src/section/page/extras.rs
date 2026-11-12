//! The Site page's tables after its rows, in `seoul_landscape.generate`'s order (`seoul_landscape.py:1125`) and
//! `seoul_site.section`'s: `Pieces` (`{kind, x, y, z, yaw, seed}` rows in `FILL_ORDER`, a kind its place in
//! `PieceKinds` from 1), `PieceKinds`, `Lowest` (the least part corner's z, `lowest`) and the held `District` block as
//! the page writes it (`Boulevard`, `ServiceRoad`, `Yard`, `PlateCuts`).

use luaupage::{Map, Number, Value};
use seoul_core::ElementRows;
use seoul_core::rows::geometry::corners;

use crate::error::SiteError;
use crate::facts::{DistrictBlock, PieceRow, PlanRect};
use crate::names::rows::{PIECE_KINDS, key};

/// A number on the page's lattice.
fn lat(v: f64) -> Result<Value, SiteError> {
    Ok(Value::Number(Number::lattice(v)?))
}

/// A map of `entries`, in order.
fn map(entries: Vec<(&str, Value)>) -> Result<Value, SiteError> {
    Ok(Value::Map(Map::from_entries(
        entries.into_iter().map(|(k, v)| (k.to_owned(), v)),
    )?))
}

/// The `Pieces` rows, in order.
pub fn pieces(rows: &[PieceRow]) -> Result<Value, SiteError> {
    let mut out = Vec::with_capacity(rows.len());
    for p in rows {
        let kind = PIECE_KINDS
            .iter()
            .position(|k| *k == p.kind)
            .ok_or_else(|| SiteError::Name(format!("no piece kind {:?}", p.kind)))?;
        let as_int = |v: u64| i64::try_from(v).map_err(|_| SiteError::Name(format!("piece value {v} past an i64")));
        let [x, y, z] = p.at;
        out.push(vec![
            Number::int(as_int(kind as u64 + 1)?)?,
            Number::lattice(x)?,
            Number::lattice(y)?,
            Number::lattice(z)?,
            Number::lattice(p.yaw)?,
            Number::int(as_int(p.seed)?)?,
        ]);
    }
    Ok(Value::Rows(out))
}

/// `PieceKinds`.
#[must_use]
pub fn piece_kinds() -> Value {
    Value::List(PIECE_KINDS.iter().map(|k| Value::str(*k)).collect())
}

/// `Lowest`: the least corner z of every part of `elements` (`None` with no parts).
#[must_use]
pub fn lowest(elements: &[ElementRows]) -> Option<f64> {
    elements
        .iter()
        .flat_map(|e| e.parts.iter())
        .flat_map(corners)
        .map(|c| c.z)
        .reduce(f64::min)
}

/// A rect as `{x0, y0, x1, y1}`.
fn rect(r: &PlanRect) -> Result<Value, SiteError> {
    let mut entries = Vec::with_capacity(key::RECT.len());
    for (k, v) in key::RECT.iter().zip(r) {
        entries.push((*k, lat(*v)?));
    }
    map(entries)
}

/// The held `District` block as the page writes it.
pub fn district(b: &DistrictBlock) -> Result<Value, SiteError> {
    let legs = b
        .service_road
        .legs
        .iter()
        .map(|p| map(vec![(key::X, lat(p.x)?), (key::Y, lat(p.y)?)]))
        .collect::<Result<Vec<_>, _>>()?;
    let cuts = b.plate_cuts.iter().map(rect).collect::<Result<Vec<_>, _>>()?;
    map(vec![
        (
            key::BOULEVARD,
            map(vec![
                (key::Y, lat(b.boulevard_y)?),
                (key::END_X, lat(b.boulevard_end_x)?),
            ])?,
        ),
        (
            key::SERVICE_ROAD,
            map(vec![
                (key::LEGS, Value::List(legs)),
                (key::HALF, lat(b.service_road.half)?),
                (key::SIDEWALK, lat(b.service_road.sidewalk)?),
            ])?,
        ),
        (key::YARD, rect(&b.yard)?),
        (key::PLATE_CUTS, Value::List(cuts)),
    ])
}

/// The tables after the rows, in order (module doc).
pub fn after(
    pieces_rows: &[PieceRow],
    elements: &[ElementRows],
    block: &DistrictBlock,
) -> Result<Vec<(String, Value)>, SiteError> {
    let low = lowest(elements).ok_or_else(|| SiteError::Name("the Site writes no part".to_owned()))?;
    Ok(vec![
        (key::PIECES.to_owned(), pieces(pieces_rows)?),
        (key::PIECE_KINDS.to_owned(), piece_kinds()),
        (key::LOWEST.to_owned(), lat(low)?),
        (key::DISTRICT.to_owned(), district(block)?),
    ])
}
