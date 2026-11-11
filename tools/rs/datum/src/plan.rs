//! context_plan.py's `P` (`plan_scalars()`: Plan.luau's top-level number entries) read through [`kit::Kit`] by name,
//! each with kit's fingerprint of its text, and the values context_plan.py derives from them.
//!
//! The scalars are looked up one name at a time (`Kit.Plan.<NAME>`), not listed: kit can't give Plan whole, since
//! Kit's own loops pass some of Plan's tables to closures, which makes those tables (never a number) unknown to the
//! static reading. A name `plan_scalars()` holds is a number here with the same bits (the parity test checks every
//! one); a top-level number whose text isn't a plain literal (`2 * 3`) is one too, where the Python has none.

use std::sync::Arc;

use cache::Fingerprint;
use kit::{Kit, KitError};
use serde::{Deserialize, Serialize};

use crate::error::DatumError;
use crate::scalars::{FALL_MARGIN_FLOORS, GROUND_Z, STADIUM_LOW_DEPTH};

/// Kit's field holding the plan module (`Kit.Plan = Plan`).
pub const PLAN_FIELD: &str = "Plan";
/// The Plan entry that is the plate's side (context_plan.py `PLATE = P["PLATE"]`).
pub const PLATE_KEY: &str = "PLATE";
/// The Plan entry that is the main floor's z (`Z_MAIN`).
pub const Z_MAIN_KEY: &str = "Z_MAIN";
/// The Plan entry that is the lower floor's z (`Z_LOWER`).
pub const Z_LOWER_KEY: &str = "Z_LOWER";

/// Whether `name` is a key `plan_scalars()`'s pattern takes (`[A-Z_0-9]+`).
fn scalar_name(name: &str) -> bool {
    !name.is_empty()
        && name
            .bytes()
            .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b'_')
}

/// context_plan.py `P`: Plan.luau's top-level numbers by name, read from a shared [`Kit`].
#[derive(Debug, Clone)]
pub struct PlanScalars {
    kit: Arc<Kit>,
}

impl PlanScalars {
    /// The scalars of `kit`'s Plan.
    pub fn new(kit: Arc<Kit>) -> Self {
        Self { kit }
    }

    /// The Kit they are read from.
    pub fn kit(&self) -> &Kit {
        &self.kit
    }

    /// The Plan scalar `name` (context_plan.py `P[name]`). A name outside `[A-Z_0-9]+`, or one Plan has no number
    /// for, is [`DatumError::PlanMissing`]; one Kit only knows when it runs is [`DatumError::Kit`].
    pub fn value(&self, name: &str) -> Result<f64, DatumError> {
        let missing = || DatumError::PlanMissing { name: name.to_owned() };
        if !scalar_name(name) {
            return Err(missing());
        }
        match self.kit.number(&[PLAN_FIELD, name]) {
            Ok(n) => Ok(n),
            Err(KitError::NotFound { .. } | KitError::WrongType { .. }) => Err(missing()),
            Err(e) => Err(e.into()),
        }
    }

    /// kit's fingerprint of the text that decides `Kit.Plan.<name>`, for a name [`PlanScalars::value`] reads.
    pub fn fingerprint(&self, name: &str) -> Result<Fingerprint, DatumError> {
        self.value(name)?;
        Ok(self.kit.fingerprint(&[PLAN_FIELD, name])?)
    }
}

/// The values context_plan.py derives from `P`, named by their Python names in each field's doc.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct PlanDerived {
    /// `PLATE`: the plate's side.
    pub plate: f64,
    /// `Z_MAIN`: the main floor's z.
    pub z_main: f64,
    /// `Z_LOWER`: the lower floor's z.
    pub z_lower: f64,
    /// `OWN_TOWER_FLOOR = Z_MAIN - Z_LOWER`: the junction's floor-to-floor, the building floor module.
    pub own_tower_floor: f64,
    /// `FALL_MARGIN = STADIUM_LOW_DEPTH + 2 * OWN_TOWER_FLOOR`: how far under the ground `FALL_Z` stands.
    pub fall_margin: f64,
    /// `FALL_Z = GROUND_Z - FALL_MARGIN`: Workspace.FallenPartsDestroyHeight, under every built part.
    pub fall_z: f64,
    /// `CENTRE = (PLATE / 2, PLATE / 2)`: the plate's plan centre.
    pub centre: (f64, f64),
}

/// The divisor of `CENTRE = (PLATE / 2, PLATE / 2)`.
const HALF: f64 = 2.0;

impl PlanDerived {
    /// Computes every value from `plan`, in context_plan.py's order of operations.
    pub fn from_plan(plan: &PlanScalars) -> Result<Self, DatumError> {
        let plate = plan.value(PLATE_KEY)?;
        let z_main = plan.value(Z_MAIN_KEY)?;
        let z_lower = plan.value(Z_LOWER_KEY)?;
        let own_tower_floor = z_main - z_lower;
        let fall_margin = STADIUM_LOW_DEPTH + FALL_MARGIN_FLOORS * own_tower_floor;
        Ok(Self {
            plate,
            z_main,
            z_lower,
            own_tower_floor,
            fall_margin,
            fall_z: GROUND_Z - fall_margin,
            centre: (plate / HALF, plate / HALF),
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn scalar_names_are_upper_case_digits_and_underscores() {
        assert!(scalar_name("Z_MAIN"));
        assert!(scalar_name("A1_BENCH_A0"));
        assert!(!scalar_name("Lower"));
        assert!(!scalar_name(""));
    }
}
