//! `site.drum.main` (layer 2): the drum's disc about the root (`Site.drum`, scene.json's `stadium_outer_radius`),
//! reserving `drum` grown by `JOINT` over the plate's band (`view::keep`). Inputs: the archive's facts, the district's.

use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOut;

use crate::error::SiteError;
use crate::facts::{ArchiveFacts, District};
use crate::names::ids;
use crate::names::keepout::{DRUM as DRUM_CLASS, class};
use crate::names::kinds::{DRUM, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::fact;
use crate::primaries::view::keep::{disc_probe, element, joint_clearance};

/// `seoul.site.drum.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(DRUM)
}

/// The drum's keep-out: its disc over the plate's band, grown by `JOINT`.
pub fn keep_outs(owner: &NodeId, a: &ArchiveFacts, d: &District) -> Result<Vec<KeepOut>, SiteError> {
    let disc = disc_probe(a.root, a.drum_r, d)?;
    Ok(vec![KeepOut::inflated(
        owner.clone(),
        class(DRUM_CLASS)?,
        &disc,
        joint_clearance(d)?,
    )?])
}

/// The build: the keep-out alone.
pub fn build(inputs: &BuildInputs) -> BuildResult<()> {
    let a: ArchiveFacts = fact(inputs, Layer::Primary, &crate::inputs::archive::id()?)?;
    let d: District = fact(inputs, Layer::Primary, &crate::inputs::district::id()?)?;
    Ok(element(DRUM, ids::MAIN, keep_outs(&id()?, &a, &d)?, ())?)
}

/// `seoul.site.drum.main`: the archive's facts, the district's.
pub fn node(ctx: &NodeCtx) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::archive::id()?)?
        .node(&crate::inputs::district::id()?)?;
    element_node(ctx, DRUM, ids::MAIN, inputs, build)
}
