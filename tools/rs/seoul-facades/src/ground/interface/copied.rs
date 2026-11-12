//! The landing rows copied verbatim from today's Towers page (brief 64 item 27, "Copy landing pieces"): the rows the
//! Python Roof and Stadium land on, which the band keeps as they are rather than rebuilding them. They live in
//! [`DATA_FILE`], cut from the committed pages by the `interface_copied` test's ignored extractor, which records each
//! page set's sha256 it read; this module embeds the file and turns its rows back into game rows.
//!
//! A row keeps its shape, centre, size, angles and finish exactly as the page has them; its page flags give its
//! [`RowFlags`] (`d` no collide, `n` no shadow, `S` a Seat; locking is not a flag here).

use geom::{Milli, Solid, Vec3};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::geometry::solid_of;
use seoul_core::rows::names::{FLAG_DECOR, FLAG_NO_SHADOW, FLAG_SEAT};
use seoul_core::rows::{Finish, Flags, Part, Ref, Shape};
use serde::{Deserialize, Serialize};

use super::error::{InterfaceError, Result};
use crate::game::RowFlags;
use crate::lower::row::PartRow;
use crate::study::PieceTag;

/// The data file, relative to the crate's folder.
pub const DATA_FILE: &str = "data/interface_rows.json";
/// Its text, embedded (`build.rs` hashes it into the code fingerprint).
const DATA: &str = include_str!("../../../data/interface_rows.json");
/// The table name in errors.
const WHAT: &str = "the copied interface rows";

/// One section's pages as the extractor read them.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PageSha {
    /// The section's key.
    pub section: String,
    /// The sha256 of its page files' bytes, in page order, as hex.
    pub sha256: String,
}

/// One copied row: its tower, class and source, and the page row's values.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CopiedRow {
    /// The tower's key.
    pub tower: String,
    /// Its class's name ([`super::Class`]).
    pub class: String,
    /// The page row's Meta sourceId.
    pub source: String,
    /// The page row's Meta component.
    pub component: String,
    /// The shape's name.
    pub shape: String,
    /// The centre, plan studs, z above the street.
    pub centre: [f64; 3],
    /// The size in the part's own axes.
    pub size: [f64; 3],
    /// Yaw, pitch and roll, degrees.
    pub angles: [f64; 3],
    /// The finish key.
    pub finish: String,
    /// The page flags.
    pub flags: String,
}

/// The data file: the pages read and the rows, in page order.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct CopiedRows {
    /// Each section's pages the extractor read (the Towers page and its landing peers).
    pub pages: Vec<PageSha>,
    /// The rows.
    pub rows: Vec<CopiedRow>,
}

/// The embedded data file.
pub fn copied() -> Result<CopiedRows> {
    serde_json::from_str(DATA).map_err(|e| InterfaceError::input("all", WHAT, e.to_string()))
}

impl CopiedRow {
    /// Its shape.
    pub fn shape(&self) -> Result<Shape> {
        Shape::parse(&self.shape).ok_or_else(|| InterfaceError::input("all", WHAT, format!("shape {}", self.shape)))
    }

    /// Its flags as a row's role in play.
    #[must_use]
    pub fn row_flags(&self) -> RowFlags {
        RowFlags {
            collide: !self.flags.contains(FLAG_DECOR),
            seat: self.flags.contains(FLAG_SEAT),
            shadow: !self.flags.contains(FLAG_NO_SHADOW),
        }
    }

    /// Its row, standing for `tag`.
    pub fn row(&self, tag: PieceTag) -> Result<PartRow> {
        let [cx, cy, cz] = self.centre;
        let [sx, sy, sz] = self.size;
        Ok(PartRow {
            shape: self.shape()?,
            centre: Vec3::new(cx, cy, cz),
            size: Vec3::new(sx, sy, sz),
            angles: self.angles,
            finish: FinishKey::parse(&self.finish)?,
            tag,
        })
    }

    /// Its volume, as a page row's (`seoul_core::rows::geometry::solid_of`).
    pub fn solid(&self) -> Result<Solid> {
        let bad = |what: &str| InterfaceError::input("all", WHAT, format!("{what} of {}", self.source));
        let milli = |v: [f64; 3]| -> Result<[Milli; 3]> {
            let [a, b, c] = v.map(Milli::from_f64);
            Ok([a?, b?, c?])
        };
        let part = Part {
            shape: self.shape()?,
            centre: milli(self.centre)?,
            size: milli(self.size)?,
            angles: milli(self.angles)?,
            finish: Finish::parse(&self.finish).ok_or_else(|| bad("finish"))?,
            meta: 0,
            flags: Flags::parse(&self.flags).ok_or_else(|| bad("flags"))?,
            model: Ref::None,
        };
        solid_of(&part).map_err(|e| InterfaceError::input("all", WHAT, e.to_string()))
    }
}
