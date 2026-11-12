//! context_plan.py's plain constants the generators read, each named as in `studio/context/context_plan.py`, and
//! the values derived from them alone (no Plan value). Measures are `f64` even where the Python writes an int
//! literal; counts and seeds are integers.

use std::sync::LazyLock;

use crate::pymath::degrees;

/// Metres per stud (context_plan.py `M_PER_STUD`): R15 is about 5.5 studs and 1.65 m.
pub const M_PER_STUD: f64 = 0.3;
/// The junction's height above the street in metres (context_plan.py `ALTITUDE_M`, README section 1).
pub const ALTITUDE_M: f64 = 600.0;
/// The street's plan z, where every tower starts (context_plan.py `GROUND_Z = -ALTITUDE_M / M_PER_STUD`).
pub const GROUND_Z: f64 = -ALTITUDE_M / M_PER_STUD;
/// Studs past the facade where the haze hides massing entirely (context_plan.py `FADE_GONE`).
pub const FADE_GONE: f64 = 1400.0;
/// The plan vector toward the sun (context_plan.py `SUN`), read from `Lighting:GetSunDirection()` at the frozen
/// clock.
pub const SUN: (f64, f64) = (-0.9662, -0.2420);
/// The sine of the sun's elevation that context_plan.py `SUN_ELEV` takes the arcsine of.
const SUN_ELEV_SINE: f64 = 0.0888;
/// The sun's elevation in degrees (context_plan.py `SUN_ELEV = math.degrees(math.asin(0.0888))`).
pub static SUN_ELEV: LazyLock<f64> = LazyLock::new(|| degrees(SUN_ELEV_SINE.asin()));
/// Studs between mullions on a plain curtain wall (context_plan.py `PLAIN_MULLION`).
pub const PLAIN_MULLION: f64 = 8.0;
/// The city's seed; per-tower seeds derive from it (context_plan.py `SEED`).
pub const SEED: u64 = 20261028;
/// The least plan distance from a taxi route to a tower's extents (context_plan.py `TAXI_TOWER_MARGIN`).
pub const TAXI_TOWER_MARGIN: f64 = 60.0;
/// Spline samples per taxi route segment, as TaxiMotion's `SAMPLES` (context_plan.py `TAXI_SAMPLES`).
pub const TAXI_SAMPLES: u32 = 24;
/// Studs under the street of the stadium's lower technical level (context_plan.py `STADIUM_LOW_DEPTH`).
pub const STADIUM_LOW_DEPTH: f64 = 45.0;
/// How many floor modules [`crate::PlanDerived::fall_margin`] adds under [`STADIUM_LOW_DEPTH`] (context_plan.py
/// `FALL_MARGIN = STADIUM_LOW_DEPTH + 2 * OWN_TOWER_FLOOR`).
pub const FALL_MARGIN_FLOORS: f64 = 2.0;
