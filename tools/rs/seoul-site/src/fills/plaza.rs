//! `site.plaza.<course>` (layer 3, package S4): the ring plaza's courses (`plaza`, `plaza_bed`, `foot_course`,
//! `collars`): polar slabs and bands, the kerb ring, the joint bed, the drum's foot course with its brass line, the
//! columns' collars; each course cut against the foundations' convex parts (`tower_cut`) and the openings (`clip_fit`).
//!
//! - [`view`]: S4's adapter for the decoded primaries; [`slab`]: what a course lays and the rules it lays by.
//! - [`ring`]: the ring's pieces, lines and cut; [`courses`]: one layout per course.

pub mod courses;
pub mod ring;
pub mod slab;
pub mod view;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::kinds::{Layer, PLAZA};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};
use slab::{Rules, Slab};
use view::SiteView;

/// `seoul.site.plaza.<key>` (`key` one of `names::ids::PLAZA_COURSES`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(PLAZA, key)
}

/// The course `key`'s parts (`names::ids::PLAZA_COURSES`: paving, kerb, bed, foot, collar).
pub fn layout(key: &str, s: &SiteView, rules: &Rules) -> Result<Vec<Slab>, SiteError> {
    let [paving, kerb, bed, foot, collar] = ids::PLAZA_COURSES;
    Ok(match key {
        k if k == paving => courses::paving(s, rules),
        k if k == kerb => courses::kerb(s, rules),
        k if k == bed => courses::bed(s, rules),
        k if k == foot => courses::foot(s, rules),
        k if k == collar => courses::collars(s, rules),
        other => return Err(SiteError::Name(format!("no plaza course {other:?}"))),
    })
}

/// The build of course `key`, reading `reads` (`fills::primaries`).
pub fn build(_key: &str, _reads: &[NodeId], _inputs: &BuildInputs) -> BuildResult<FillFacts> {
    unported(PLAZA)
}

/// `seoul.site.plaza.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill).nodes(reads)?.nodes(extra)?.sources(consts);
    let (k, r) = (key.to_owned(), reads.to_vec());
    element_node(ctx, PLAZA, key, inputs, move |i: &BuildInputs| build(&k, &r, i))
}
