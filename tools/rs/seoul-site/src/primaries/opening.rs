//! `site.opening.<opening>` (layer 2): the truck ramp's trench or one of Below's shafts on the site (`Site.ramp`,
//! `Site.shafts`), reserving `opening` grown by `JOINT` over the plate's band. A shaft whose centre isn't on the site
//! ([`on_site`] against the district boxes before the heads) isn't the site's: its fact is `None` and it reserves
//! nothing. The ramp is always the site's. Inputs: Below's openings, the archive's facts, the district's, the District
//! block, the footprints.

use graph::{BuildInputs, Node, NodeId};
use keepout::KeepOut;

use crate::error::SiteError;
use crate::facts::{ArchiveFacts, District, DistrictBlock, Footprint, PlateOpening};
use crate::names::ids::{self, OpeningName, RAMP};
use crate::names::keepout::OPENING as OPENING_CLASS;
use crate::names::kinds::{Layer, OPENING};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::frame::roads::district_boxes;
use crate::primaries::view::keep::{element, joint_clearance, prism_keep_outs};
use crate::primaries::view::{fact, on_site, rect_centre, rect_poly};

/// `seoul.site.opening.<opening>`.
pub fn id(o: OpeningName) -> Result<NodeId, SiteError> {
    ids::site(OPENING, o.key)
}

/// Opening `o` as the site has it: Below's, when it is the ramp or its centre is on the site; `None` otherwise.
pub fn opening(
    o: OpeningName,
    openings: &[PlateOpening],
    archive: &ArchiveFacts,
    district: &District,
    block: &DistrictBlock,
    footprints: &[Footprint],
) -> Result<Option<PlateOpening>, SiteError> {
    let found = openings
        .iter()
        .find(|p| p.key == o.key)
        .ok_or_else(|| SiteError::Name(format!("Below gives no {}", o.name)))?;
    if o == RAMP {
        return Ok(Some(found.clone()));
    }
    let foundations: Vec<_> = footprints.iter().map(|f| f.points.clone()).collect();
    let boxes = district_boxes(district, block, archive);
    Ok(on_site(rect_centre(&found.rect), archive, &foundations, &boxes).then(|| found.clone()))
}

/// The opening's keep-out: its rect grown by `JOINT` (none for an opening off the site).
pub fn keep_outs(owner: &NodeId, o: Option<&PlateOpening>, d: &District) -> Result<Vec<KeepOut>, SiteError> {
    let polys: Vec<_> = o.iter().map(|p| rect_poly(&p.rect)).collect();
    prism_keep_outs(owner, OPENING_CLASS, &polys, d, &joint_clearance(d)?)
}

/// The build of opening `o` over the footprints `fps`.
pub fn build(o: OpeningName, fps: &[NodeId], inputs: &BuildInputs) -> BuildResult<Option<PlateOpening>> {
    let at = Layer::Primary;
    let openings: Vec<PlateOpening> = fact(inputs, at, &crate::inputs::openings::id()?)?;
    let archive: ArchiveFacts = fact(inputs, at, &crate::inputs::archive::id()?)?;
    let district: District = fact(inputs, at, &crate::inputs::district::id()?)?;
    let block: DistrictBlock = fact(inputs, at, &crate::inputs::district_block::id()?)?;
    let footprints = fps
        .iter()
        .map(|f| fact(inputs, at, f))
        .collect::<Result<Vec<Footprint>, _>>()?;
    let got = opening(o, &openings, &archive, &district, &block, &footprints)?;
    let keep = keep_outs(&id(o)?, got.as_ref(), &district)?;
    Ok(element(OPENING, o.key, keep, got)?)
}

/// `seoul.site.opening.<opening>`: Below's openings, the archive's facts, the footprints, the district's facts, the
/// District block.
pub fn node(ctx: &NodeCtx, o: OpeningName, footprints: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Primary)
        .node(&crate::inputs::openings::id()?)?
        .node(&crate::inputs::archive::id()?)?
        .nodes(footprints)?
        .node(&crate::inputs::district::id()?)?
        .node(&crate::inputs::district_block::id()?)?;
    let fps = footprints.to_vec();
    element_node(ctx, OPENING, o.key, inputs, move |i| build(o, &fps, i))
}
