//! `stadium.stage.main` (layer 2, package ST6; `seoul_stadium_stage`): the stage's base, parapet ([`wall`]), deck with
//! the spiral stair's opening cut ([`deck`]) and the stair's guard ([`guard`]), reserving `deck-opening` and
//! `stair-guard`. ST6's kernel here: `stage(&Openings) -> ElementOut<StageFacts>`.

pub mod deck;
pub mod guard;
pub mod wall;

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::facts::stadium::StageFacts;

use crate::error::StadiumError;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{Layer, STAGE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use crate::plan::openings;

/// `stadium.stage.main`.
pub fn id() -> Result<NodeId, StadiumError> {
    ids::main(STAGE)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<StageFacts> {
    unported(STAGE)
}

/// `stadium.stage.main`: the openings (the deck's pieces and step-off), then `consts` (the archive's stage objects).
pub fn node(ctx: &NodeCtx, consts: &[SourceId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Primary).node(&openings::id()?)?.sources(consts);
    element_node(ctx, STAGE, MAIN, inputs, build)
}
