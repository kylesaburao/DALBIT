//! `site.plaza.<course>` (layer 3, package S4): the ring plaza's courses (`plaza`, `plaza_bed`, `foot_course`,
//! `collars`): polar slabs and bands, the kerb ring, the joint bed, the drum's foot course with its brass line, the
//! columns' collars; each course cut against the foundations' convex parts (`tower_cut`) and the openings (`clip_fit`).
//!
//! - [`slab`]: what a course lays and the rules it lays by.
//! - [`ring`]: the ring's pieces, lines and cut; [`courses`]: one layout per course.

pub mod courses;
pub mod ring;
pub mod slab;

use graph::{BuildInputs, Node, NodeId, SourceId};

use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::fills::out::finish_keys;
use crate::names::ids;
use crate::names::kinds::{Layer, PLAZA};
use crate::names::rows::finish::{F_BAND, F_BED, F_BRASS, F_DARK, F_SLAB};
use crate::names::rows::role;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::SiteView;
use seoul_core::finishes::FinishSet;
use slab::{PLAZA_PLACEMENT, Rules, Slab, lay, start};

/// The finishes the courses lay.
pub const FINISHES: [&str; 5] = [F_SLAB, F_BAND, F_DARK, F_BED, F_BRASS];

/// `seoul.site.plaza.<key>` (`key` one of `names::ids::PLAZA_COURSES`).
pub fn id(key: &str) -> Result<NodeId, SiteError> {
    ids::site(PLAZA, key)
}

/// The course `key`'s Meta role and parts (`names::ids::PLAZA_COURSES`: paving, kerb, bed, foot, collar).
pub fn layout(key: &str, s: &SiteView, rules: &Rules) -> Result<(&'static str, Vec<Slab>), SiteError> {
    let [paving, kerb, bed, foot, collar] = ids::PLAZA_COURSES;
    Ok(match key {
        k if k == paving => (role::PLAZA_PAVING, courses::paving(s, rules)?),
        k if k == kerb => (role::PLAZA_KERB, courses::kerb(s, rules)?),
        k if k == bed => (role::PLAZA_BED, courses::bed(s, rules)),
        k if k == foot => (role::DRUM_FOOT, courses::foot(s, rules)?),
        k if k == collar => (role::COLUMN_COLLAR, courses::collars(s, rules)),
        other => return Err(SiteError::Name(format!("no plaza course {other:?}"))),
    })
}

/// The build of course `key`, reading `reads` (`fills::primaries`).
pub fn build(key: &str, reads: &[NodeId], inputs: &BuildInputs) -> BuildResult<FillFacts> {
    let (s, rules, mut out) = start(PLAZA, key, reads, inputs)?;
    let (role, slabs) = layout(key, &s, &rules)?;
    lay(&mut out, role, PLAZA_PLACEMENT, &slabs)?;
    let swatches = FinishSet::from_inputs(inputs, &finish_keys(&FINISHES)?)?;
    Ok(out.finish(FillFacts::default(), &swatches, &s.facts.district)?)
}

/// `seoul.site.plaza.<key>`: the primaries (`fills::primaries`), `extra`, then `consts`.
pub fn node(
    ctx: &NodeCtx,
    key: &str,
    reads: &[NodeId],
    extra: &[NodeId],
    consts: &[SourceId],
) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Fill)
        .nodes(reads)?
        .nodes(extra)?
        .sources(consts)
        .finishes(&finish_keys(&FINISHES)?)?;
    let (k, r) = (key.to_owned(), reads.to_vec());
    element_node(ctx, PLAZA, key, inputs, move |i: &BuildInputs| build(&k, &r, i))
}
