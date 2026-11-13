//! `site.district_block.main` (layer 1, package S1): the District block (Boulevard, ServiceRoad, Yard, PlateCuts), read
//! from the held Python Site page (`oracle::STAGE_A_PAGE`, the `page.Site` item) and held: DistrictPlan is built from
//! it and stays as it is (the director's answer (a)). [`read`] gives it from the page's table, as written (page
//! precision).

use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::peers::{At, PageTree};

use crate::error::SiteError;
use crate::facts::{DistrictBlock, ServiceRoad};
use crate::inputs::read::{facts_out, page_tree, rect_map};
use crate::names::ids::{self, PAGE_SITE};
use crate::names::kinds::{DISTRICT_BLOCK, Layer};
use crate::names::rows::key;
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};

/// `seoul.site.district_block.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(DISTRICT_BLOCK)
}

/// The build: [`read`] on the held Python Site page. It places no part and reserves no keep-out.
pub fn build(inputs: &BuildInputs) -> BuildResult<DistrictBlock> {
    let tree = page_tree(inputs, PAGE_SITE)?;
    facts_out(DISTRICT_BLOCK, read(&tree)?)
}

/// `seoul.site.district_block.main`: the held Python Site page (`page.Site`).
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    element_node(
        ctx,
        DISTRICT_BLOCK,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        build,
    )
}

/// The District block from the repo's held Python Site page ([`read`], as the build).
pub fn from_repo(repo: &std::path::Path) -> Result<DistrictBlock, SiteError> {
    read(&crate::oracle::stage_a_texts(repo)?.tree()?)
}

/// The District block from the Site page's table (`District`).
pub fn read(tree: &PageTree) -> Result<DistrictBlock, SiteError> {
    let a = At::new(PAGE_SITE);
    let d = a.map(a.get(&tree.table, key::DISTRICT, key::DISTRICT)?, key::DISTRICT)?;
    let place = |k: &str| format!("{}.{k}", key::DISTRICT);
    let bv_place = place(key::BOULEVARD);
    let bv = a.map(a.get(d, key::BOULEVARD, &bv_place)?, &bv_place)?;
    let road_place = place(key::SERVICE_ROAD);
    let road = a.map(a.get(d, key::SERVICE_ROAD, &road_place)?, &road_place)?;
    let legs_place = format!("{road_place}.{}", key::LEGS);
    let legs = a
        .list(a.get(road, key::LEGS, &legs_place)?, &legs_place)?
        .iter()
        .enumerate()
        .map(|(n, v)| Ok(a.vec2(v, &format!("{legs_place}[{}]", n + 1))?))
        .collect::<Result<Vec<_>, SiteError>>()?;
    let yard_place = place(key::YARD);
    let cuts_place = place(key::PLATE_CUTS);
    let plate_cuts = a
        .list(a.get(d, key::PLATE_CUTS, &cuts_place)?, &cuts_place)?
        .iter()
        .enumerate()
        .map(|(n, v)| {
            let p = format!("{cuts_place}[{}]", n + 1);
            rect_map(a, a.map(v, &p)?, &p)
        })
        .collect::<Result<Vec<_>, SiteError>>()?;
    Ok(DistrictBlock {
        boulevard_y: a.number_at(bv, key::Y, &bv_place)?,
        boulevard_end_x: a.number_at(bv, key::END_X, &bv_place)?,
        service_road: ServiceRoad {
            legs,
            half: a.number_at(road, key::HALF, &road_place)?,
            sidewalk: a.number_at(road, key::SIDEWALK, &road_place)?,
        },
        yard: rect_map(a, a.map(a.get(d, key::YARD, &yard_place)?, &yard_place)?, &yard_place)?,
        plate_cuts,
    })
}
