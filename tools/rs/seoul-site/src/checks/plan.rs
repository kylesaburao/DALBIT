//! The checks' layer 5 plan ([`plan`]): one node per C or L check and the element it runs on, and one per W check,
//! each reading the primaries (`fills::primaries`) and, where the Python reads every fill's tops, paths or rows, every
//! placer ([`reads_placers`]). P checks run at page assembly ([`super::page`]) and have no node.

use graph::NodeId;
use seoul_core::facts::tower_key::TowerKey;

use crate::checks::{CHECKS, Form, SiteCheck};
use crate::error::SiteError;
use crate::names::ids::{HEADS, RAMP};
use crate::names::kinds::{DISTRICT_BLOCK, FRAME, HEAD, OPENING, PLATE};
use crate::register::{CheckPlan, ElementCheck, MainCheck};
use crate::{fills, inputs, primaries};

/// The C and L checks that read every placer's output besides their element's: the exits' and the doors' paving
/// (`check_routes` and `check_walk` read `Out.surfaces` whole).
pub const READ_PLACERS: [&str; 3] = ["exit_route_plaza", "exit_route_tower", "goods_lift_door_approach"];

/// Whether check `c` reads every placer.
#[must_use]
pub fn reads_placers(c: &SiteCheck) -> bool {
    c.form == Form::W || READ_PLACERS.contains(&c.id)
}

/// The elements of `kind` a C or L check runs on: the singleton primaries, the ramp's opening (the opening checks
/// are the ramp's), each head, and each placer of that kind among `placers`.
fn elements_of(kind: &str, placers: &[NodeId]) -> Result<Vec<NodeId>, SiteError> {
    Ok(match kind {
        k if k == FRAME => vec![primaries::frame::id()?],
        k if k == DISTRICT_BLOCK => vec![inputs::district_block::id()?],
        k if k == PLATE => vec![primaries::plate::id()?],
        k if k == OPENING => vec![primaries::opening::id(RAMP)?],
        k if k == HEAD => HEADS.into_iter().map(primaries::head::id).collect::<Result<_, _>>()?,
        k => placers.iter().filter(|id| id.kind() == k).cloned().collect(),
    })
}

/// The checks' plan: `towers` in `TOWER_NAMES` order, `placers` every fill and piece node the run registered (in
/// `FILL_ORDER`). Each C and L row of [`CHECKS`] gets a node per element it runs on, each W row one node.
pub fn plan(towers: &[TowerKey], placers: &[NodeId]) -> Result<CheckPlan, SiteError> {
    let prim = fills::primaries(towers)?;
    let mut out = CheckPlan::default();
    for c in &CHECKS {
        let mut reads = prim.clone();
        if reads_placers(c) {
            reads.extend(placers.iter().cloned());
        }
        match c.form {
            Form::C | Form::L => {
                for kind in c.kinds {
                    for element in elements_of(kind, placers)? {
                        let reads = reads.iter().filter(|r| **r != element).cloned().collect();
                        out.element_checks.push(ElementCheck {
                            check: c.id.to_owned(),
                            element,
                            reads,
                        });
                    }
                }
            }
            Form::W => out.main_checks.push(MainCheck {
                check: c.id.to_owned(),
                reads,
            }),
            Form::P | Form::Retired => {}
        }
    }
    Ok(out)
}
