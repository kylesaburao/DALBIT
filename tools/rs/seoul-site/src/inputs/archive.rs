//! `site.archive.main` (layer 1, package S1): the archive's outlines the Site reads: the root and the drum's radius,
//! the portal columns and
//! footings, the exits, the ground objects' outline points.

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::ArchiveFacts;
use crate::names::ids;
use crate::names::kinds::{ARCHIVE, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

/// `seoul.site.archive.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(ARCHIVE)
}

/// The build.
pub fn build(_inputs: &BuildInputs) -> BuildResult<ArchiveFacts> {
    unported(ARCHIVE)
}

/// `seoul.site.archive.main`: the frames' datum items and the archive objects it reads, as `sources`.
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    element_node(
        ctx,
        ARCHIVE,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        build,
    )
}
