//! `site.footprint.<T>` (layer 2): a tower's footprint and its convex parts, reserving `foundation` (each part as a
//! prism over the owners' band, the plate's underside to the Site's ceiling, grown by `JOINT`). One fact, two producers: Stage A (package S2, [`footprint`]) rebuilds the
//! Python's (`seoul_towers.footprints`' kit branch, `seoul_towers.py:296`: the hull of the raft's corners and the
//! collar's outline, cut outside the drum's outer line), Stage B (package S7) takes seoul-facades' footprint and applies
//! the same cut. Every reader is unchanged.
//!
//! - [`raft`]: the kit raft (`kit_foundation_box`) and its corners.
//! - [`hull`]: the hull of the rounded points (`seoul_towers_layout.hull`).
//! - [`cut`]: the cut outside the drum's outer line (`seoul_towers_drum_line.cut_outside`).
//! - [`facades`]: the Stage B footprint from b6's Towers facts, with the same cut.
//!
//! [`FootprintSource`] is the one switch between them. Stage A's inputs, in order: the tower's placed form
//! (`seoul.towers.form.<T>`), the archive's facts, the district's facts (`JOINT`, the plate's top and depth), then
//! `consts`, of which the build reads the frames' datum items, the tower's own archive loft and raft (`archive.<id>`) and
//! Kit's `Detail.SEAM_W` (`SET`). Stage B's: the district's facts, then `consts`, of which the build reads the frames'
//! datum items and b6's Towers facts (`facts.towers`).

pub mod cut;
pub mod facades;
pub mod hull;
pub mod raft;

use geom::Vec2;
use geom::solid::{Prism, Solid};
use graph::{BuildInputs, Node, NodeId, SourceId};
use keepout::{Clearance, KeepOut};
use seoul_core::consts::drum::outer_line;
use seoul_core::consts::kit_refs::SEAM_W_PATH;
use seoul_core::consts::seat::set;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::frames::Frames;
use seoul_core::sources::{frames_from, kit_number_from, object_from};
use seoul_core::{Archive, ElementId, ElementOut, ElementRows, SeoulError};
use seoul_towers::form_query::Form;
use seoul_towers::kit_form::GRADE_Z;
use seoul_towers::towers::row;

use crate::error::SiteError;
use crate::facts::{District, Footprint};
use crate::inputs::towers_facts;
use crate::names::ids;
use crate::names::keepout::{FOUNDATION, JOINT, class};
use crate::names::kinds::{FOOTPRINT, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
use crate::primaries::view::owner_band;
use raft::RaftSources;

/// Where the footprints come from: the one switch between the stages (module doc).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum FootprintSource {
    /// Stage A: the Python's footprints rebuilt from the Towers' placed forms ([`footprint`]), for its oracle tests.
    Towers,
    /// Stage B: b6's Towers facts ([`facades::footprint_of`]).
    #[default]
    Facades,
}

/// A footprint step's failure (a geometry helper's, or the Python's raise) as the crate's error.
pub(crate) fn outline_error(reason: impl std::fmt::Display) -> SiteError {
    SiteError::Core(SeoulError::Outline {
        reason: reason.to_string(),
    })
}

/// `seoul_towers_kit._one`: the one outline of `outlines`, or the Python's error.
fn one<'a>(outlines: &'a [Vec<Vec2>], what: &str, t: TowerKey) -> Result<&'a [Vec2], SiteError> {
    match outlines {
        [o] => Ok(o),
        _ => Err(outline_error(format!(
            "seoul_towers_kit: {} has {} {what} outlines at grade, not one",
            t.key(),
            outlines.len()
        ))),
    }
}

/// The Stage A footprint of tower `t` from its placed form and its own archive loft and raft (`sources`); `set` is
/// `seoul_towers_values.SET` (`seoul_core::consts::seat::set` of Kit's `Detail.SEAM_W`).
pub fn footprint_from(
    t: TowerKey,
    form: &PlacedForm,
    sources: &RaftSources,
    ctx: &Frames,
    set: f64,
) -> Result<Footprint, SiteError> {
    let grade = Form {
        blocks: form.blocks.clone(),
    }
    .outlines_at(GRADE_Z);
    let collar = one(&form.collar_outline, "collar", t)?;
    let r = raft::kit_raft(ctx, sources, (one(&grade, "form", t)?, collar), set)?;
    let mut points = raft::corners(&r);
    points.extend_from_slice(collar);
    let tower = poly::polygon::ccw(&hull::hull(&points)?);
    let drum_line = outer_line(ctx);
    let points = poly::polygon::ccw(&cut::cut_outside(ctx, &tower, &drum_line)?);
    let parts = poly::triangulate::convex_parts(&points).map_err(outline_error)?;
    Ok(Footprint {
        tower: t,
        points,
        hull_parts: parts.clone(),
        parts,
        bound: tower,
        drum_line,
    })
}

/// The interface: [`footprint_from`] with the tower's objects read from the whole archive.
pub fn footprint(
    t: TowerKey,
    form: &PlacedForm,
    archive: &Archive,
    ctx: &Frames,
    set: f64,
) -> Result<Footprint, SiteError> {
    footprint_from(t, form, &RaftSources::from_archive(archive, t)?, ctx, set)
}

impl Footprint {
    /// The area centroid of the footprint (`seoul_plan.tower_centre`, `seoul_plan.py:479`, over the one polygon): the
    /// tower's landmark the entry reads. poly's centroid sums about the first corner, so it agrees with the Python's
    /// at page precision, not to the last bit.
    pub fn centroid(&self) -> Result<Vec2, SiteError> {
        poly::polygon::centroid(&[self.points.as_slice()]).map_err(outline_error)
    }
}

/// The `foundation` keep-outs of `owner`: each convex part as a prism over `z` (the owners' band), grown by `joint`
/// (`JOINT`, the district's `joint_w`).
pub fn keep_outs(owner: &NodeId, fp: &Footprint, z: [f64; 2], joint: f64) -> Result<Vec<KeepOut>, SiteError> {
    let clearance = Clearance::new(JOINT, joint)?;
    let [z0, z1] = z;
    fp.parts
        .iter()
        .map(|p| {
            let solid = Solid::Prism(Prism::new(p, z0, z1).map_err(SeoulError::Geom)?);
            Ok(KeepOut::inflated(
                owner.clone(),
                class(FOUNDATION)?,
                &solid,
                clearance.clone(),
            )?)
        })
        .collect()
}

/// `seoul.site.footprint.<T>`.
pub fn id(t: TowerKey) -> Result<NodeId, SiteError> {
    ids::site(FOOTPRINT, ids::tower_key(t))
}

/// The element of tower `fp.tower` from its footprint: the footprint, its keep-outs and no rows.
fn element(fp: Footprint, district: &District) -> Result<ElementOut<Footprint>, SiteError> {
    let t = fp.tower;
    let (z0, z1) = owner_band(district);
    let keep_outs = keep_outs(&id(t)?, &fp, [z0, z1], district.joint)?;
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::of(ids::SECTION, FOOTPRINT, ids::tower_key(t))?),
        keep_outs,
        facts: fp,
        layout: (),
    })
}

/// The build of tower `t` from `source` (module doc).
pub fn build(t: TowerKey, source: FootprintSource, inputs: &BuildInputs) -> BuildResult<Footprint> {
    let district: ElementOut<District> = inputs.get(&ids::link(Layer::Primary, &crate::inputs::district::id()?)?)?;
    let ctx = frames_from(inputs)?;
    let fp = match source {
        FootprintSource::Towers => {
            let form: PlacedForm = inputs.get(&ids::link(Layer::Primary, &ids::towers_form(t)?)?)?;
            let sources = RaftSources {
                mass: object_from(inputs, row(t).mass)?,
                raft: object_from(inputs, raft::foundation_id(t))?,
            };
            let seam_w = kit_number_from(inputs, &SEAM_W_PATH)?;
            footprint_from(t, &form, &sources, &ctx, set(seam_w))?
        }
        FootprintSource::Facades => facades::footprint_of(towers_facts::from_inputs(inputs)?.tower(t)?, &ctx)?,
    };
    Ok(element(fp, &district.facts)?)
}

/// `seoul.site.footprint.<T>` from `source`: Stage A's reads the tower's placed form (`seoul.towers.form.<T>`) and the
/// archive's facts, each stage the district's facts, then `consts` (the frames, and Stage A's tower's archive loft and
/// raft and Kit's `SEAM_W`, or Stage B's `facts.towers`).
pub fn node(ctx: &NodeCtx, t: TowerKey, source: FootprintSource, consts: &[SourceId]) -> Result<Node, SiteError> {
    let mut inputs = Inputs::new(Layer::Primary);
    if source == FootprintSource::Towers {
        inputs = inputs
            .node(&ids::towers_form(t)?)?
            .node(&crate::inputs::archive::id()?)?;
    }
    let inputs = inputs.node(&crate::inputs::district::id()?)?.sources(consts);
    element_node(ctx, FOOTPRINT, ids::tower_key(t), inputs, move |i| build(t, source, i))
}
