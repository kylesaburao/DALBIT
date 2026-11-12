//! The `studio/context/district_plan.py` values the Site reads that no page holds ([`DISTRICT_PY`]). Everything else
//! the Site reads from the district comes from `DistrictPlan.luau` (`inputs::district`).

use crate::consts::{PyNumber, py};

/// The file.
pub const DISTRICT_PY: &str = "studio/context/district_plan.py";

/// `SETBACK` (`district_plan.py:69`): a tower's least distance from any curb.
pub const SETBACK: f64 = 30.0;

/// The numeric values, for the drift test.
pub const NUMBERS: [PyNumber; 1] = [py("SETBACK", 69, SETBACK)];
