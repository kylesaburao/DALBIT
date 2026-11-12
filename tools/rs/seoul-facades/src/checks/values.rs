//! The Kit and Plan values the Towers checks read, by path through the kit crate (never copied).

use kit::Kit;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::tolerance::COPLANAR_TOL_PATH;

use crate::keep::Result;

/// Kit's Plan table (`Kit.Plan = Plan`).
pub const PLAN: &str = "Plan";
/// A stair's riser (`Plan.STAIR_RISER`; the Sky Garden's `RISER`, `skygarden_plan.py:58`).
pub const STAIR_RISER_PATH: [&str; 2] = [PLAN, "STAIR_RISER"];
/// The house's guard height over the floor it protects (`Plan.BALUSTRADE_H`; the Sky Garden's `GUARD_H`,
/// `skygarden_plan.py:60`).
pub const BALUSTRADE_H_PATH: [&str; 2] = [PLAN, "BALUSTRADE_H"];

/// The values, studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Values {
    /// `Kit.Detail.COPLANAR_SET`: the most a tower row may reach into the stadium.
    pub coplanar_set: f64,
    /// `Kit.Detail.COPLANAR_TOL`: two faces this near one plane z-fight.
    pub coplanar_tol: f64,
    /// `Kit.Detail.JOINT_TOL`: two faces this close touch.
    pub joint_tol: f64,
    /// `Plan.STAIR_RISER`.
    pub riser: f64,
    /// `Plan.BALUSTRADE_H`.
    pub guard_h: f64,
}

impl Values {
    /// Reads them from `kit`.
    pub fn load(kit: &Kit) -> Result<Self> {
        Ok(Self {
            coplanar_set: kit.number(&COPLANAR_SET_PATH)?,
            coplanar_tol: kit.number(&COPLANAR_TOL_PATH)?,
            joint_tol: kit.number(&JOINT_TOL_PATH)?,
            riser: kit.number(&STAIR_RISER_PATH)?,
            guard_h: kit.number(&BALUSTRADE_H_PATH)?,
        })
    }
}
