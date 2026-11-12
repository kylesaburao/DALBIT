//! Running a check: [`RUNS`] maps each C, L and W row of `CHECKS` to its function over a [`Subject`]; [`build`] is a
//! check node's (its view from the primaries, Kit's `COPLANAR_SET`, the placers it reads); [`run_plan`] runs a plan's
//! checks over a built Site with no graph (the tests' and the diff's path).

use graph::{BuildInputs, NodeId};
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::kit_number_from;
use seoul_core::{ElementId, ElementRows};

use crate::ElementOut;
use crate::checks::outcome::SiteOutcome;
use crate::checks::subject::{Placed, Subject};
use crate::checks::{coverage, district, frames, main_id, owners, ramp, road, routes, walk, yard};
use crate::error::SiteError;
use crate::facts::FillFacts;
use crate::names::ids;
use crate::names::keepout::PLACERS;
use crate::names::kinds::{CHECK, Layer};
use crate::node::BuildResult;
use crate::primaries::view::SiteView;
use crate::register::CheckPlan;

/// A check's function.
pub type CheckFn = fn(&Subject) -> Result<Vec<SiteOutcome>, SiteError>;

/// Each C, L and W check's function, by id (after `site.`).
pub const RUNS: [(&str, CheckFn); 35] = [
    ("road_leg_setback", road::road_leg_setback),
    ("road_west_curb", road::road_west_curb),
    ("road_t_room", road::road_t_room),
    ("ramp_setback", ramp::ramp_setback),
    ("yard_clear_footings", yard::yard_clear_footings),
    ("yard_setback", yard::yard_setback),
    ("over_footings", owners::over_footings),
    ("piece_reach", owners::piece_reach),
    ("north_promenade", routes::north_promenade),
    ("underside_height", coverage::underside_height),
    ("ramp_fallback_warn", ramp::ramp_fallback_warn),
    ("yard_outside_disc", yard::yard_outside_disc),
    ("yard_clear_east_leg", yard::yard_clear_east_leg),
    ("yard_clear_development", yard::yard_clear_development),
    ("yard_beside_ramp", yard::yard_beside_ramp),
    ("no_overlap_owners", owners::no_overlap_owners),
    ("yard_on_plate", yard::yard_on_plate),
    ("boulevard_end", district::boulevard_end),
    ("plate_cuts_roads", district::plate_cuts_roads),
    ("within_bounds", owners::within_bounds),
    ("heads_on_site", routes::heads_on_site),
    ("heads_door_face", routes::heads_door_face),
    ("exit_route_plaza", routes::exit_route_plaza),
    ("exit_route_tower", routes::exit_route_tower),
    ("no_holes", coverage::no_holes),
    ("cut_closed_below", coverage::cut_closed_below),
    ("kerbs", frames::kerbs),
    ("yard_no_place", yard::yard_no_place),
    ("ramp_orientation", ramp::ramp_orientation),
    ("ramp_carriageway", ramp::ramp_carriageway),
    ("daero_centre", district::daero_centre),
    ("path_widths", routes::path_widths),
    ("links_built", routes::links_built),
    ("walk_reach", walk::walk_reach),
    ("goods_lift_door_approach", walk::goods_lift_door_approach),
];

/// Check `id`'s function.
pub fn run_of(id: &str) -> Result<CheckFn, SiteError> {
    RUNS.iter()
        .find(|(k, _)| *k == id)
        .map(|(_, f)| *f)
        .ok_or_else(|| SiteError::Name(format!("site.{id} has no check function")))
}

/// The towers among a check's reads (their footprints), in order.
#[must_use]
pub fn towers_of(reads: &[NodeId]) -> Vec<TowerKey> {
    crate::fills::walk::towers_of(reads)
}

/// A check node's build: check `check` on `element` (a W check's `element` is its own node), reading `reads`.
pub fn build(i: &BuildInputs, check: &str, element: &NodeId, reads: &[NodeId]) -> BuildResult<Vec<SiteOutcome>> {
    let view = SiteView::from_inputs(i, Layer::Check, &towers_of(reads))?;
    let set = kit_number_from(i, &COPLANAR_SET_PATH)?;
    let mut placed: Vec<Placed> = Vec::new();
    for id in std::iter::once(element).chain(reads) {
        if PLACERS.contains(&id.kind()) && id.section() == ids::SECTION {
            let out: ElementOut<FillFacts> = i.get(&ids::link(Layer::Check, id)?)?;
            placed.push((id.clone(), out));
        }
    }
    let s = Subject {
        view: &view,
        set,
        element,
        placed: &placed,
    };
    let outcomes = run_of(check)?(&s)?;
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::of(ids::SECTION, CHECK, &node_key(check, element)).map_err(SiteError::from)?),
        keep_outs: Vec::new(),
        facts: outcomes,
        layout: (),
    })
}

/// A check node's key (`ids::check_key` on an element, `ids::check_main_key` for its own node).
fn node_key(check: &str, element: &NodeId) -> String {
    if element.kind() == CHECK {
        ids::check_main_key(check)
    } else {
        ids::check_key(check, element)
    }
}

/// Runs `plan`'s checks over a built Site with no graph: `view` the layer 1 and 2 facts, `set` Kit's `COPLANAR_SET`,
/// `placed` every placer's output. The outcomes in the plan's order.
pub fn run_plan(plan: &CheckPlan, view: &SiteView, set: f64, placed: &[Placed]) -> Result<Vec<SiteOutcome>, SiteError> {
    let mut out = Vec::new();
    for c in &plan.element_checks {
        let mine: Vec<Placed> = placed
            .iter()
            .filter(|(id, _)| *id == c.element || c.reads.contains(id))
            .cloned()
            .collect();
        let s = Subject {
            view,
            set,
            element: &c.element,
            placed: &mine,
        };
        out.extend(run_of(&c.check)?(&s)?);
    }
    for c in &plan.main_checks {
        let me = main_id(&c.check)?;
        let s = Subject {
            view,
            set,
            element: &me,
            placed,
        };
        out.extend(run_of(&c.check)?(&s)?);
    }
    Ok(out)
}
