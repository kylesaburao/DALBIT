//! What the trims read of the rows that stand: the box rows a study call lowered to, and a row's frame.

use geom::Vec3;
use geom::frame::{Frame, RowAngles};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::names::Site;
use crate::game::DetailInputs;
use crate::lower::limits::EPS;
use crate::lower::row::PartRow;
use crate::study::PieceTag;

/// The axes' count.
pub const AXES: usize = 3;

/// A row's local axes `u`, `v`, `w`.
pub fn axes(row: &PartRow) -> [Vec3; AXES] {
    let [yaw, pitch, roll] = row.angles;
    Frame::from_row(row.centre, RowAngles { yaw, pitch, roll }).axes()
}

/// A row's sizes along its axes.
pub fn sizes(row: &PartRow) -> [f64; AXES] {
    [row.size.x, row.size.y, row.size.z]
}

/// The box rows among the inputs' fixed rows that `site` drew, in the rows' order.
pub fn boxes_of<'a>(inputs: &DetailInputs<'a>, site: Site) -> Vec<&'a PartRow> {
    inputs
        .fixed
        .iter()
        .copied()
        .filter(|r| r.shape == Shape::Box && site.drew(&r.tag))
        .collect()
}

/// The axis of `axes` that stands upright (along plan z, either way), or `None` when none does.
pub fn upright(axes: &[Vec3; AXES]) -> Option<usize> {
    axes.iter().position(|a| a.z.abs() >= 1.0 - EPS)
}

/// The finish of the rows `tag`'s piece lowered to, or `None` when it lowered to none.
pub fn finish_of(inputs: &DetailInputs<'_>, tag: &PieceTag) -> Option<FinishKey> {
    inputs.fixed.iter().find(|r| r.tag == *tag).map(|r| r.finish.clone())
}
