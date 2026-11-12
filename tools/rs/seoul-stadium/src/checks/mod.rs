//! The Stadium's checks (layer 6, package ST16; design section 7): `stadium.check.<id>.<element>` per element and
//! `stadium.check.<id>.main` per section, one `check_<id>` family per module: [`drum`], [`floor`], [`entrances`],
//! [`lobby`], [`stage`], [`walk`], [`heads`], [`wall`], [`joints`], [`forks`], [`tie`] and [`section`].

pub mod drum;
pub mod entrances;
pub mod floor;
pub mod forks;
pub mod heads;
pub mod joints;
pub mod lobby;
pub mod section;
pub mod stage;
pub mod tie;
pub mod walk;
pub mod wall;

use graph::{BuildInputs, Node, NodeId};

use crate::error::StadiumError;
use crate::names::ids;
use crate::names::kinds::{CHECK, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `stadium.check.<id>.<element kind>.<element key>`.
pub fn id(check: &str, element: &NodeId) -> Result<NodeId, StadiumError> {
    ids::stadium(CHECK, &ids::check_key(check, element))
}

/// `stadium.check.<id>.main`.
pub fn main_id(check: &str) -> Result<NodeId, StadiumError> {
    ids::stadium(CHECK, &ids::check_main_key(check))
}

/// A check's build: its outcome.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(CHECK)
}

/// `stadium.check.<id>.<element>`: the element, then what else it reads.
pub fn node(ctx: &NodeCtx, check: &str, element: &NodeId, reads: &[NodeId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Check).node(element)?.nodes(reads)?;
    element_node(ctx, CHECK, &ids::check_key(check, element), inputs, build)
}

/// `stadium.check.<id>.main`: what it reads.
pub fn main_node(ctx: &NodeCtx, check: &str, reads: &[NodeId]) -> Result<Node, StadiumError> {
    let inputs = Inputs::new(Layer::Check).nodes(reads)?;
    element_node(ctx, CHECK, &ids::check_main_key(check), inputs, build)
}
