//! `production.spots.main`, `production.detail.main` and `production.sound.main` (layer 3, package PR4,
//! `seoul_production_spots.py`): the crowd's and DJs' spots, the `Detail` table and the sound points.

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::production::{Detail, SoundPoint, Spots};

use crate::compound_index::compound_index_id;
use crate::error::ProductionError;
use crate::names::ids::{self, MAIN, stadium};
use crate::names::kinds::{DETAIL, Layer, SOUND, SPOTS};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::rig::pa::pa_ids;
use crate::risers::risers_id;
use crate::show::monitors::monitors_id;

/// `production.spots.main`.
pub fn spots_id() -> Result<NodeId, ProductionError> {
    ids::production(SPOTS, MAIN)
}

/// `production.detail.main`.
pub fn detail_id() -> Result<NodeId, ProductionError> {
    ids::production(DETAIL, MAIN)
}

/// `production.sound.main`.
pub fn sound_id() -> Result<NodeId, ProductionError> {
    ids::production(SOUND, MAIN)
}

/// The spots' build (`spots`, `seoul_production_spots.py:84`).
pub fn build_spots(_inputs: &BuildInputs) -> BuildResult<Spots> {
    unported(SPOTS)
}

/// The Detail table's build (`detail`, `seoul_production_spots.py:108`).
pub fn build_detail(_inputs: &BuildInputs) -> BuildResult<Detail> {
    unported(DETAIL)
}

/// The sound points' build (`sound_points`, `seoul_production_spots.py:48`).
pub fn build_sound(_inputs: &BuildInputs) -> BuildResult<Vec<SoundPoint>> {
    unported(SOUND)
}

/// `production.spots.main`: the Stadium's interfaces and entrances, the compound index (the fences), the monitors
/// (the masts' exclusions), then the source items it reads.
pub fn spots_node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&ids::stadium_main(stadium::INTERFACES)?)?
        .node(&ids::stadium_main(stadium::ENTRANCE_SPECS)?)?
        .node(&compound_index_id()?)?
        .node(&monitors_id()?)?
        .sources(sources);
    element_node(ctx, SPOTS, MAIN, inputs, build_spots)
}

/// `production.detail.main`: the source items it reads (the counters, the rings, the fixture roles, Kit and Plan).
pub fn detail_node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables).sources(sources);
    element_node(ctx, DETAIL, MAIN, inputs, build_detail)
}

/// `production.sound.main`: the compound index and risers (the pylons' arrays), every PA hang, then the sources.
pub fn sound_node(ctx: &NodeCtx, hangs: &[u32], sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Tables)
        .node(&compound_index_id()?)?
        .node(&risers_id()?)?
        .nodes(&pa_ids(hangs)?)?
        .sources(sources);
    element_node(ctx, SOUND, MAIN, inputs, build_sound)
}
