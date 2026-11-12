//! The form's queries (`seoul_towerkit_form.Form` and `Block`): its top, the blocks covering a height and a block's
//! shape at a height.

use geom::Vec2;
use seoul_core::facts::form::{Block, PlacedForm, Shape};

use crate::plan::clamp01;

/// `Form.top`: the highest block top; `None` for a form with no blocks.
#[must_use]
pub fn top(form: &PlacedForm) -> Option<f64> {
    form.blocks
        .iter()
        .map(|b| b.z1)
        .reduce(|a, b| if b > a { b } else { a })
}

/// `Form.blocks_at(z)`: the indices of the blocks covering `z` (`z0 <= z < z1`; the form's top belongs to the blocks
/// ending there), in block order.
#[must_use]
pub fn blocks_at(form: &PlacedForm, z: f64) -> Vec<usize> {
    let top = top(form);
    form.blocks
        .iter()
        .enumerate()
        .filter(|(_, b)| (b.z0 <= z && z < b.z1) || (z == b.z1 && Some(b.z1) == top))
        .map(|(i, _)| i)
        .collect()
}

/// `Block.shape_at(z)`: each vertex linear in z between bottom and top, z clamped to the block.
#[must_use]
pub fn shape_at(block: &Block, z: f64) -> Shape {
    Shape {
        points: outline_at(block, z),
        kinds: block.bottom.kinds.clone(),
    }
}

/// `Block.outline_at(z)`: [`shape_at`]'s points.
#[must_use]
pub fn outline_at(block: &Block, z: f64) -> Vec<Vec2> {
    let t = if block.z1 <= block.z0 {
        0.0
    } else {
        clamp01((z - block.z0) / (block.z1 - block.z0))
    };
    block
        .bottom
        .points
        .iter()
        .zip(&block.top.points)
        .map(|(a, b)| Vec2::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t))
        .collect()
}
