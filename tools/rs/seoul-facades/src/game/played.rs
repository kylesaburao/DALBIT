//! The show's keep-out for the detail pass: the fixed rows the show plays (the lip rings and chamfer lines, by their
//! tags: [`play_of_box`], [`play_of_ring`]) and whether a new part comes within [`SHOW_CLEAR`] of one. A played row
//! must stay whole and uncovered, so [`super::detail_rows`] makes no part that does; a package that counts what it
//! leaves out asks [`Played::meets`] first.

use geom::frame::{Frame, RowAngles};
use geom::sat::overlap;
use geom::solid::{Block, Polyhedron, Wedge};
use geom::{Aabb3, Mat3, Vec3};
use seoul_core::rows::Shape;

use super::DetailInputs;
use super::show::{play_of_box, play_of_ring};
use crate::lower::solid::Solid;

/// The least distance between a detail part and a row the show plays, studs.
pub const SHOW_CLEAR: f64 = 0.5;
/// The overlap that counts as meeting a show row: any depth.
const ANY_DEPTH: f64 = 0.0;
/// Both sides: a size grows by the clearance at each end.
const SIDES: f64 = 2.0;

/// The rows the show plays among a tower's fixed rows: each one's bounds and solid.
#[derive(Clone, Debug, Default)]
pub struct Played {
    rows: Vec<(Aabb3, Polyhedron)>,
}

impl Played {
    /// The played rows among `inputs`' fixed rows.
    pub fn of(inputs: &DetailInputs<'_>) -> Self {
        let rows = inputs
            .fixed
            .iter()
            .filter(|row| {
                inputs
                    .map
                    .placed(&row.tag)
                    .is_some_and(|p| play_of_box(p.mat, &row.tag).is_some() || play_of_ring(p.mat, &row.tag).is_some())
            })
            .filter_map(|row| {
                let [yaw, pitch, roll] = row.angles;
                let frame = Frame::from_row(row.centre, RowAngles { yaw, pitch, roll });
                let solid = match row.shape {
                    Shape::Wedge => Wedge::new(frame, row.size).and_then(|w| w.polyhedron()),
                    _ => Block::new(frame, row.size).and_then(|b| b.polyhedron()),
                }
                .ok()?;
                Some((solid.aabb().ok()?, solid))
            })
            .collect();
        Self { rows }
    }

    /// How many rows the show plays.
    pub fn len(&self) -> usize {
        self.rows.len()
    }

    /// Whether the show plays no row.
    pub fn is_empty(&self) -> bool {
        self.rows.is_empty()
    }

    /// Whether `solid`, grown by [`SHOW_CLEAR`] every way, enters a played row.
    pub fn meets(&self, solid: &Solid) -> bool {
        let [u, v, w] = solid.axes;
        let frame = Frame {
            position: solid.centre,
            rotation: Mat3::from_columns(u, v, w),
        };
        let [su, sv, sw] = solid.size.map(|s| s + SHOW_CLEAR * SIDES);
        let Ok(grown) = Block::new(frame, Vec3::new(su, sv, sw)).and_then(|b| b.polyhedron()) else {
            return false;
        };
        let Ok(bounds) = grown.aabb() else {
            return false;
        };
        self.rows
            .iter()
            .any(|(b, row)| b.intersects(&bounds) && overlap(row, &grown, ANY_DEPTH).is_ok_and(|o| o.is_some()))
    }
}
