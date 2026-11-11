//! Keep-out tiles' inputs ([`tile_inputs`]): the producers whose bounds touch a tile, over a small [`Bounds`] trait so
//! this crate needs no geometry crate.

use crate::id::NodeId;

/// The axes of a box.
pub const AXES: usize = 3;

/// An axis-aligned box: its lower and upper corners.
pub trait Bounds {
    /// The lower corner.
    fn lower(&self) -> [f64; AXES];
    /// The upper corner.
    fn upper(&self) -> [f64; AXES];
}

/// The ids of the producers whose bounds touch `tile` (closed boxes, so sharing a face or a corner counts), sorted
/// and without repeats, since input order enters the tile node's fingerprint and must not depend on the producers'
/// order. A coordinate that is NaN never proves two boxes apart, so such a producer is an input of every tile: an
/// extra input costs a rebuild, a missing one would leave a stale tile.
pub fn tile_inputs<B: Bounds, T: Bounds>(producers: &[(NodeId, B)], tile: &T) -> Vec<NodeId> {
    let (tile_lower, tile_upper) = (tile.lower(), tile.upper());
    let mut ids: Vec<NodeId> = producers
        .iter()
        .filter(|(_, bounds)| {
            let (lower, upper) = (bounds.lower(), bounds.upper());
            !(0..AXES).any(|axis| upper[axis] < tile_lower[axis] || tile_upper[axis] < lower[axis])
        })
        .map(|(id, _)| id.clone())
        .collect();
    ids.sort();
    ids.dedup();
    ids
}
