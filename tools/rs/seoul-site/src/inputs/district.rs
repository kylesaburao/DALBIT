//! `site.district.main` (layer 1, package S1): DistrictPlan's values the Site reads (`DistrictPlan.luau`'s GROUND.D,
//! GROUND.plates, GROUND.street, PLACES.D, STREETS and the Site's walk BLOCKS, read with luaupage), with `SETBACK` from
//! `consts::district`.
//!
//! - [`read`]: the [`District`] fact from the page's table.
//! - [`streets`]: the street sections, where the boulevard's walks end ([`District::walk_ends`]), the roadways
//!   ([`District::roadways`]) and the Site's walks ([`District::site_walks`]).
//! - [`plates`]: the district's bounds from the ground's plates ([`District::bounds`]) and the span of its run east
//!   ([`District::plates_east`]).
//! - [`keys`]: the page's keys.

pub mod keys;
pub mod plates;
pub mod streets;

use graph::{BuildInputs, Node, NodeId, SourceId};
use luaupage::Map;
use seoul_core::peers::{At, PageTree};

use crate::consts::district::SETBACK;
use crate::error::SiteError;
use crate::facts::{District, StreetDims};
use crate::inputs::read::{facts_out, page_tree, repo_tree};
use crate::names::ids::{self, PAGE_DISTRICT};
use crate::names::kinds::{DISTRICT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};

/// `seoul.site.district.main`.
pub fn id() -> Result<NodeId, SiteError> {
    ids::main(DISTRICT)
}

/// The build: [`read`] on the DistrictPlan page. It places no part and reserves no keep-out.
pub fn build(inputs: &BuildInputs) -> BuildResult<District> {
    let tree = page_tree(inputs, PAGE_DISTRICT)?;
    facts_out(DISTRICT, read(&tree)?)
}

/// `seoul.site.district.main`: the DistrictPlan page (`page.DistrictPlan`).
pub fn node(ctx: &NodeCtx, sources: &[SourceId]) -> Result<Node, SiteError> {
    element_node(
        ctx,
        DISTRICT,
        ids::MAIN,
        Inputs::new(Layer::Interface).sources(sources),
        build,
    )
}

/// The district's values from the repo's committed DistrictPlan page ([`read`], as the build).
pub fn from_repo(repo: &std::path::Path) -> Result<District, SiteError> {
    read(&repo_tree(repo, PAGE_DISTRICT)?)
}

/// The page's reader.
#[must_use]
pub fn at() -> At<'static> {
    At::new(PAGE_DISTRICT)
}

/// `m[k1][k2]..` as a map, each step named in an error.
pub fn map_at<'m>(m: &'m Map, path: &[&str]) -> Result<&'m Map, SiteError> {
    let a = at();
    let mut cur = m;
    let mut place = String::new();
    for k in path {
        place = if place.is_empty() {
            (*k).to_owned()
        } else {
            format!("{place}.{k}")
        };
        cur = a.map(a.get(cur, k, &place)?, &place)?;
    }
    Ok(cur)
}

/// The district's values from the DistrictPlan page's table.
pub fn read(tree: &PageTree) -> Result<District, SiteError> {
    let a = at();
    let t = &tree.table;
    let g = map_at(t, &[keys::GROUND, keys::D])?;
    let pl = map_at(t, &[keys::PLACES, keys::D])?;
    let gn = |k: &str| a.number_at(g, k, "GROUND.D");
    let pn = |k: &str| a.number_at(pl, k, "PLACES.D");
    let reach = gn(keys::REACH)?;
    let boulevard = streets::section(t, keys::BOULEVARD)?;
    Ok(District {
        road_z: gn(keys::ROAD_Z)?,
        ground_t: gn(keys::GROUND_T)?,
        reach,
        east_lawn: gn(keys::EAST_LAWN)?,
        max_part: gn(keys::MAX_PART)?,
        joint: pn(keys::JOINT_W)?,
        grid: pn(keys::JOINT_STEP)?,
        band: pn(keys::BAND_W)?,
        band_every: a.count_at(pl, keys::BAND_EVERY, "PLACES.D")?,
        setback: SETBACK,
        walk_ends: streets::walk_ends(t, &boulevard)?,
        boulevard,
        saebyeok: streets::section(t, keys::SAEBYEOK)?,
        bounds: plates::district_bounds(t, reach)?,
        plates_east: plates::plates_east(t)?,
        street: street_dims(t)?,
        roadways: streets::roadways(t)?,
        site_walks: streets::site_walks(t)?,
    })
}

/// The StreetKit dimensions (`GROUND.street.D`).
fn street_dims(t: &Map) -> Result<StreetDims, SiteError> {
    use keys::street as s;
    let a = at();
    let d = map_at(t, &[keys::GROUND, keys::STREET, keys::D])?;
    let piece = |name: &str, field: &str| -> Result<f64, SiteError> {
        let m = map_at(d, &[name])?;
        Ok(a.number_at(m, field, &format!("GROUND.street.D.{name}"))?)
    };
    Ok(StreetDims {
        tree_crown: piece(s::TREE, s::CROWN)?,
        grate_w: piece(s::GRATE, s::W)?,
        lamp_head_l: piece(s::LAMP, s::HEAD_L)?,
        lamp_foot_r: piece(s::LAMP, s::FOOT_R)?,
        bench_l: piece(s::BENCH, s::L)?,
        bin_r: piece(s::BIN, s::R)?,
        bollard_r: piece(s::BOLLARD, s::R)?,
        planter_l: piece(s::PLANTER, s::L)?,
        planter_w: piece(s::PLANTER, s::W)?,
    })
}
