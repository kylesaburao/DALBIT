//! Layer 5: the checks (package S8; design section 6). [`CHECKS`] maps each `site.*` row of
//! `tools/rs/checks/tables/seoul.tiers` to its form ([`Form`]) and the node kind it runs on; the tier itself is the
//! table's, never copied here. `site.check.<id>.<element>` runs one check on one element against what it names;
//! `site.check.<id>.main` runs a whole-section check. A C-form check runs on its producing node's output (a node per
//! producer, design section 6), an L-form one on one element; a P-form one runs at page assembly ([`page`]) and has no
//! node. A check node's output is its outcomes ([`SiteOutcome`]); their
//! tiers come from the table at report time ([`outcome::report`]).
//!
//! - [`plan`]: the layer 5 plan; [`run`]: each check's function ([`run::RUNS`]) and the node's build; [`subject`]:
//!   what a check sees; [`index`]: the grid of tops; [`geo`]: the measures `seoul_site.py`'s checks share.
//! - The checks, by Python function: [`road`], [`yard`], [`ramp`], [`district`] (`seoul_site.py`); [`owners`],
//!   [`routes`], [`coverage`], [`walk`], [`frames`], [`page`] (`seoul_landscape_checks.py`).

pub mod coverage;
pub mod district;
pub mod frames;
pub mod geo;
pub mod index;
pub mod outcome;
pub mod owners;
pub mod page;
pub mod plan;
pub mod ramp;
pub mod road;
pub mod routes;
pub mod run;
pub mod subject;
pub mod walk;
pub mod yard;

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::names::ids;
use crate::names::keepout::PLACERS;
use crate::names::kinds::{self, CHECK, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node};
pub use outcome::SiteOutcome;
pub use plan::plan;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::sources::kit_path;

/// Where a check runs.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Form {
    /// In the producing node, on its own output.
    C,
    /// One element against its neighbours or the keep-outs it must clear (a check node per element).
    L,
    /// The whole section (one `.main` check node).
    W,
    /// At page assembly.
    P,
    /// Retired in the tier table: not ported.
    Retired,
}

/// One `site.*` check: its id (after `site.`), its form and the kind of the node it runs in or on.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct SiteCheck {
    /// The id after `site.`.
    pub id: &'static str,
    /// The form.
    pub form: Form,
    /// The node kinds it runs in (C) or on (L); the section's for W and P; none for a retired row.
    pub kinds: &'static [&'static str],
}

const fn check(id: &'static str, form: Form, kinds: &'static [&'static str]) -> SiteCheck {
    SiteCheck { id, form, kinds }
}

/// A W or P check's kind: the section's own.
const SECTION: &[&str] = &[ids::SECTION];
/// A retired row's kind: none.
const NONE: &[&str] = &[];

/// Every `site.*` row of the tier table, in its order.
pub const CHECKS: [SiteCheck; 42] = [
    check("road_leg_setback", Form::L, &[kinds::FRAME]),
    check("road_west_curb", Form::L, &[kinds::FRAME]),
    check("road_t_room", Form::C, &[kinds::FRAME]),
    check("ramp_setback", Form::L, &[kinds::OPENING]),
    check("yard_clear_footings", Form::L, &[kinds::YARD]),
    check("yard_setback", Form::L, &[kinds::YARD]),
    check("over_footings", Form::W, SECTION),
    check("piece_reach", Form::L, &PLACERS),
    check("north_promenade", Form::C, &[kinds::FRAME]),
    check("underside_height", Form::W, SECTION),
    check("ramp_fallback_warn", Form::C, &[kinds::OPENING]),
    check("yard_outside_disc", Form::L, &[kinds::YARD]),
    check("yard_clear_east_leg", Form::C, &[kinds::DISTRICT_BLOCK]),
    check("yard_clear_development", Form::L, &[kinds::YARD]),
    check("yard_beside_ramp", Form::L, &[kinds::YARD]),
    check("no_overlap_owners", Form::L, &PLACERS),
    check("yard_on_plate", Form::C, &[kinds::DISTRICT_BLOCK]),
    check("boulevard_end", Form::C, &[kinds::DISTRICT_BLOCK]),
    check("plate_cuts_roads", Form::C, &[kinds::PLATE]),
    check("within_bounds", Form::L, &PLACERS),
    check("heads_on_site", Form::C, &[kinds::HEAD]),
    check("heads_door_face", Form::C, &[kinds::FRAME]),
    check("exit_route_plaza", Form::C, &[kinds::EXIT]),
    check("exit_route_tower", Form::C, &[kinds::EXIT]),
    check("no_holes", Form::W, SECTION),
    check("cut_closed_below", Form::W, SECTION),
    check("kerbs", Form::C, &[kinds::FRAMES]),
    check("yard_no_place", Form::C, &[kinds::DISTRICT_BLOCK]),
    check("ramp_orientation", Form::C, &[kinds::OPENING]),
    check("ramp_last_leg", Form::Retired, NONE),
    check("ramp_carriageway", Form::C, &[kinds::OPENING]),
    check("ramp_axis_leg", Form::Retired, NONE),
    check("daero_centre", Form::C, &[kinds::DISTRICT_BLOCK]),
    check("extension_reach", Form::Retired, NONE),
    check("chunk_parts", Form::P, SECTION),
    check("part_count", Form::P, SECTION),
    check(
        "path_widths",
        Form::C,
        &[
            kinds::FORECOURT,
            kinds::WALK,
            kinds::FOOTPATH,
            kinds::ENTRANCE_COURT,
            kinds::SERVICE_HEAD,
            kinds::APPROACH,
        ],
    ),
    check("links_built", Form::C, &[kinds::FOOTPATH]),
    check("walk_reach", Form::W, SECTION),
    check("goods_lift_door_approach", Form::C, &[kinds::APPROACH]),
    check("tables_fresh", Form::P, SECTION),
    check("no_galleries_note", Form::Retired, NONE),
];

/// The check named `id` (after `site.`).
#[must_use]
pub fn check_of(id: &str) -> Option<&'static SiteCheck> {
    CHECKS.iter().find(|c| c.id == id)
}

/// `seoul.site.check.<check>.<element kind>.<element key>`.
pub fn id(check: &str, element: &NodeId) -> Result<NodeId, SiteError> {
    ids::site(CHECK, &ids::check_key(check, element))
}

/// `seoul.site.check.<check>.main`.
pub fn main_id(check: &str) -> Result<NodeId, SiteError> {
    ids::site(CHECK, &ids::check_main_key(check))
}

/// A check's build: its outcomes ([`run::build`]).
pub fn build(i: &BuildInputs, check: &str, element: &NodeId, reads: &[NodeId]) -> BuildResult<Vec<SiteOutcome>> {
    run::build(i, check, element, reads)
}

/// A check node's inputs: `first` (its element, if any), `reads`, then Kit's `COPLANAR_SET`.
fn inputs(first: Option<&NodeId>, reads: &[NodeId]) -> Result<Inputs, SiteError> {
    let mut i = Inputs::new(Layer::Check);
    if let Some(e) = first {
        i = i.node(e)?;
    }
    Ok(i.nodes(reads)?.sources(&[kit_path(&COPLANAR_SET_PATH)?]))
}

/// `seoul.site.check.<check>.<element>`: the element, then what else it reads, then Kit's `COPLANAR_SET`.
pub fn node(ctx: &NodeCtx, check: &str, element: &NodeId, reads: &[NodeId]) -> Result<Node, SiteError> {
    let (c, e, r) = (check.to_owned(), element.clone(), reads.to_vec());
    element_node(
        ctx,
        CHECK,
        &ids::check_key(check, element),
        inputs(Some(element), reads)?,
        move |i| build(i, &c, &e, &r),
    )
}

/// `seoul.site.check.<check>.main`: what it reads, then Kit's `COPLANAR_SET`.
pub fn main_node(ctx: &NodeCtx, check: &str, reads: &[NodeId]) -> Result<Node, SiteError> {
    let (c, me, r) = (check.to_owned(), main_id(check)?, reads.to_vec());
    element_node(
        ctx,
        CHECK,
        &ids::check_main_key(check),
        inputs(None, reads)?,
        move |i| build(i, &c, &me, &r),
    )
}
