//! `seoul_roof_geom.py`'s module constants, under their Python names.

/// `EPS` (`seoul_roof_geom.py:95`): the plane helpers' and the outline test's slack.
pub const EPS: f64 = 1e-9;
/// `BLEND_STEPS` (`seoul_roof_geom.py:96`): K(theta, r) eases from K(theta) into the mean over this many grid steps of
/// the window.
pub const BLEND_STEPS: f64 = 2.0;
/// `SMOOTH_POWER` (`seoul_roof_geom.py:97`): the smoothing window closes as (1 - r / r_in) to this power.
pub const SMOOTH_POWER: f64 = 2.0;
/// `NEAR_TOL` (`seoul_roof_geom.py:98`): studs; outline points closer than this are one.
pub const NEAR_TOL: f64 = 1e-6;
/// `TANGENT_STEP` (`seoul_roof_geom.py:99`): radians; a mouth's end tangent and the window's differences.
pub const TANGENT_STEP: f64 = 1e-5;
/// `FAN_MARGIN` (`seoul_roof_geom.py:100`): radians a chord (or, in the bearing indexes, an arc) is tried past its
/// ends' bearings, over the bearings' rounding.
pub const FAN_MARGIN: f64 = 1e-6;
/// `FAN_MIN_R` (`seoul_roof_geom.py:101`): studs; a chain with a point nearer the root is scanned whole.
pub const FAN_MIN_R: f64 = 1.0;
/// `FAN_MAX_REACH` (`seoul_roof_geom.py:103`): a chord longer than this many times its nearer end's radius sends its
/// chain to a whole scan.
pub const FAN_MAX_REACH: f64 = 100.0;
/// `ARRIVAL_TOL` (`seoul_roof_geom.py:105`): radians; the arrival mouth's middle lies this close to the axis.
pub const ARRIVAL_TOL: f64 = 1e-6;
/// `SEAT_STEPS` (`seoul_roof_geom.py:106`): passes of the return's skew placing J.
pub const SEAT_STEPS: usize = 8;
/// `LANDING_TOL` (`seoul_roof_geom.py:108`): studs; a chain point this close to the gap off a member's corner rounds it.
pub const LANDING_TOL: f64 = 1e-3;
