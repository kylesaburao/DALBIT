//! `production.laser_post.<n>` (layer 4, package PR5): a live laser set's post (`post_rows`,
//! `seoul_production_rig.py`), chunked under `LaserPosts`.

use graph::{BuildInputs, Node, NodeId};

use crate::error::ProductionError;
use crate::names::ids;
use crate::names::kinds::{LASER_POST, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::show::laserrows::laser_sets_id;

/// `production.laser_post.<n>`.
pub fn laser_post_id(n: u32) -> Result<NodeId, ProductionError> {
    ids::production(LASER_POST, &ids::number_key(n))
}

/// A post's rows.
pub fn build_laser_post(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(LASER_POST)
}

/// `production.laser_post.<n>`: the laser sets.
pub fn laser_post_node(ctx: &NodeCtx, n: u32) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Fill).node(&laser_sets_id()?)?;
    element_node(ctx, LASER_POST, &ids::number_key(n), inputs, build_laser_post)
}
