//! A section's Parts rows as [`PeerRow`]s, in page order (a row's position is its Python row index less 1), every row
//! kept: a reader's region, seat and housed filters are its own.
//!
//! - The solid is [`solid_of`]'s: a wedge row a wedge, any other row the oriented box of `seoul_rows.corners`.
//! - The class is the caller's: [`peer_rows`] hands each row's names ([`RowNames`]) to its classifier, which may walk
//!   the row's model and its parents with [`model_at`] and [`RowPlace::error`]. A row with no Meta has empty names.

use std::fmt;

use luaupage::Map;

use crate::decode::decode_section;
use crate::element::ElementRows;
use crate::error::SeoulError;
use crate::facts::{PeerRow, PeerSection};
use crate::rows::geometry::solid_of;
use crate::rows::{Meta, Model, Ref};

/// One Parts row's names, as a classifier sees them.
#[derive(Clone, Copy, Debug)]
pub struct RowNames<'r> {
    /// Where the row is, for errors.
    pub place: RowPlace<'r>,
    /// The section's decoded rows (its models, for a walk up a row's parents).
    pub rows: &'r ElementRows,
    /// Its Meta row, when it has one.
    pub meta: Option<&'r Meta>,
    /// Its local model: the Models row number (from 1) and the row.
    pub model: Option<(u32, &'r Model)>,
    /// Its Meta sourceId ("" with no Meta).
    pub source: &'r str,
    /// Its Meta component ("" with no Meta).
    pub component: &'r str,
}

/// A section's rows, each classed by `classify`.
pub fn peer_rows<F, C>(table: &Map, section: PeerSection, mut classify: F) -> Result<Vec<PeerRow>, SeoulError>
where
    F: FnMut(&RowNames<'_>) -> Result<C, SeoulError>,
    C: Into<String>,
{
    let decoded = decode_section(section.key(), table)?;
    let rows = &decoded.rows;
    let mut out = Vec::with_capacity(rows.parts.len());
    for (i, part) in rows.parts.iter().enumerate() {
        let place = RowPlace {
            section: section.key(),
            row: i + 1,
        };
        let meta = meta_of(rows, part.meta, &place)?;
        let model = match part.model {
            Ref::Local(m) => Some((m, model_at(rows, m, &place)?)),
            _ => None,
        };
        let (source, component) = meta.map_or(("", ""), |m| (m.source_id.as_str(), m.component.as_str()));
        let names = RowNames {
            place,
            rows,
            meta,
            model,
            source,
            component,
        };
        let class = classify(&names)?.into();
        out.push(PeerRow {
            section,
            solid: solid_of(part)?,
            source_id: source.to_owned(),
            component: component.to_owned(),
            model: model.map_or_else(String::new, |(_, m)| m.name.clone()),
            class,
        });
    }
    Ok(out)
}

/// Meta row `i` (1-based; 0 is none).
fn meta_of<'r>(rows: &'r ElementRows, i: u32, place: &RowPlace<'_>) -> Result<Option<&'r Meta>, SeoulError> {
    if i == 0 {
        return Ok(None);
    }
    index(i)
        .and_then(|k| rows.meta.get(k))
        .map(Some)
        .ok_or_else(|| place.error(&format!("names no Meta row ({i})")))
}

/// Models row `i` (1-based), an error at `place` when there is none.
pub fn model_at<'r>(rows: &'r ElementRows, i: u32, place: &RowPlace<'_>) -> Result<&'r Model, SeoulError> {
    index(i)
        .and_then(|k| rows.models.get(k))
        .ok_or_else(|| place.error(&format!("names no Models row ({i})")))
}

/// A 1-based row number's position.
fn index(i: u32) -> Option<usize> {
    usize::try_from(i).ok()?.checked_sub(1)
}

/// Where a row is, for its errors.
#[derive(Clone, Copy, Debug)]
pub struct RowPlace<'s> {
    /// The section's key.
    pub section: &'s str,
    /// The Parts row, from 1.
    pub row: usize,
}

impl RowPlace<'_> {
    /// The row's error.
    #[must_use]
    pub fn error(&self, reason: &str) -> SeoulError {
        SeoulError::Row {
            place: self.to_string(),
            reason: reason.to_owned(),
        }
    }
}

impl fmt::Display for RowPlace<'_> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{} Parts row {}", self.section, self.row)
    }
}
