//! `site.plate.main` (layer 2): what the ground plate leaves open on the site (`district_plan.site_plate_cuts`): the
//! held District block's PlateCuts, then each of Below's openings not wholly inside one, reserved as `plate-cut` cover
//! regions over the plate's band (contact): the Site's closing courses lie over them, and `site.cut_closed_below`
//! asserts it. Inputs: the district's facts, the District block, Below's openings.

use graph::{BuildInputs, Node, NodeId};
use keepout::{Clearance, KeepOut};

use crate::error::SiteError;
use crate::facts::{District, DistrictBlock, PlanRect, PlateOpening};
use crate::names::ids;
use crate::names::keepout::{CONTACT, PLATE_CUT};
use crate::names::kinds::{Layer, PLATE};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::keep::{element, prism_keep_outs};
use crate::primaries::view::{fact, rect_poly};

/// A contact keep-out's clearance.
const NO_CLEARANCE: f64 = 0.0;

/// `seoul.site.plate.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(PLATE)
}

/// `contains`' slack (`district_plan.py:650`, its `eps` default).
const CONTAINS_EPS: f64 = 1e-6;

/// Whether rect `a` lies wholly inside `b`, edges included within [`CONTAINS_EPS`] (`district_plan.rect_within`).
fn within(a: &PlanRect, b: &PlanRect) -> bool {
    let inside = |x: f64, y: f64| {
        b[0] - CONTAINS_EPS <= x && x <= b[2] + CONTAINS_EPS && b[1] - CONTAINS_EPS <= y && y <= b[3] + CONTAINS_EPS
    };
    inside(a[0], a[1]) && inside(a[2], a[3])
}

/// The plate's cuts: PlateCuts, then the openings not wholly inside a cut.
#[must_use]
pub fn cuts(block: &DistrictBlock, openings: &[PlateOpening]) -> Vec<PlanRect> {
    let mut out = block.plate_cuts.clone();
    out.extend(
        openings
            .iter()
            .map(|o| o.rect)
            .filter(|o| !block.plate_cuts.iter().any(|c| within(o, c))),
    );
    out
}

/// The cuts' cover keep-outs.
pub fn keep_outs(owner: &NodeId, cuts: &[PlanRect], d: &District) -> Result<Vec<KeepOut>, SiteError> {
    let polys: Vec<_> = cuts.iter().map(rect_poly).collect();
    prism_keep_outs(owner, PLATE_CUT, &polys, d, &Clearance::new(CONTACT, NO_CLEARANCE)?)
}

/// The build.
pub fn build(inputs: &BuildInputs) -> BuildResult<Vec<PlanRect>> {
    let at = Layer::Primary;
    let district: District = fact(inputs, at, &crate::inputs::district::id()?)?;
    let block: DistrictBlock = fact(inputs, at, &crate::inputs::district_block::id()?)?;
    let openings: Vec<PlateOpening> = fact(inputs, at, &crate::inputs::openings::id()?)?;
    let got = cuts(&block, &openings);
    let keep = keep_outs(&id()?, &got, &district)?;
    Ok(element(PLATE, ids::MAIN, keep, got)?)
}

/// `seoul.site.plate.main`: the district, the District block, Below's openings.
pub fn node(ctx: &NodeCtx) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::district::id()?)?
        .node(&crate::inputs::district_block::id()?)?
        .node(&crate::inputs::openings::id()?)?;
    element_node(ctx, PLATE, ids::MAIN, inputs, build)
}
