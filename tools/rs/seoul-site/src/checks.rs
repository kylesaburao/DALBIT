//! Layer 5: the checks (package S8; design section 6). [`CHECKS`] maps each `site.*` row of
//! `tools/rs/checks/tables/seoul.tiers` to its form ([`Form`]) and the node kind it runs on; the tier itself is the
//! table's, never copied here. `site.check.<id>.<element>` runs one check on one element against what it names;
//! `site.check.<id>.main` runs a whole-section check. C-form checks run inside their producing node, P-form ones at
//! page assembly, so neither has a check node.

use graph::{BuildInputs, Node, NodeId};

use crate::error::SiteError;
use crate::names::ids;
use crate::names::keepout::PLACERS;
use crate::names::kinds::{self, CHECK, Layer};
use crate::node::{BuildResult, Inputs, NodeCtx, element_node, unported};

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

/// A check's build: its outcome.
pub fn build(_inputs: &BuildInputs) -> BuildResult<()> {
    unported(CHECK)
}

/// `seoul.site.check.<check>.<element>`: the element, then what else it reads.
pub fn node(ctx: &NodeCtx, check: &str, element: &NodeId, reads: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Check).node(element)?.nodes(reads)?;
    element_node(ctx, CHECK, &ids::check_key(check, element), inputs, build)
}

/// `seoul.site.check.<check>.main`: what it reads.
pub fn main_node(ctx: &NodeCtx, check: &str, reads: &[NodeId]) -> Result<Node, SiteError> {
    let inputs = Inputs::new(Layer::Check).nodes(reads)?;
    element_node(ctx, CHECK, &ids::check_main_key(check), inputs, build)
}
