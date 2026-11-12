//! CPython 3.9's `math` functions whose results the ported values depend on, computed the way CPython computes them
//! so a value derived here has the Python value's bits: `radians` and `degrees` multiply by CPython's constants, and
//! `hypot` is CPython 3.9's `vector_norm` (a compensated sum, not the C library's `hypot`, whose bits differ from it on
//! about 38% of random pairs). The rest (`sqrt`, `sin`, `cos`, `asin`, `atan2`, `pow`) are the C library's on
//! both sides, so Rust's `f64` methods give the same bits; `x ** n` is `f64::powf`, never `powi`.
//!
//! Code ported from a Python function calls these where the Python calls `math.hypot`, `math.radians` or
//! `math.degrees` ([`crate::Vec2::length`] is `hypot`); the `datum` crate re-exports this module.

use std::f64::consts::PI;

/// CPython's `degToRad` (`Py_MATH_PI / 180.0`).
const DEG_TO_RAD: f64 = PI / 180.0;
/// CPython's `radToDeg` (`180.0 / Py_MATH_PI`).
const RAD_TO_DEG: f64 = 180.0 / PI;

/// `math.radians(x)`.
pub fn radians(x: f64) -> f64 {
    x * DEG_TO_RAD
}

/// `math.degrees(x)`.
pub fn degrees(x: f64) -> f64 {
    x * RAD_TO_DEG
}

/// `math.hypot(x, y)` as CPython 3.9 computes it (`math_hypot` then `vector_norm`): an infinite side gives infinity,
/// then a NaN gives NaN; otherwise each side over the larger, squared and summed with a running compensation from 1.
pub fn hypot(x: f64, y: f64) -> f64 {
    let sides = [x.abs(), y.abs()];
    let mut max = 0.0;
    let mut found_nan = false;
    for side in sides {
        found_nan |= side.is_nan();
        if side > max {
            max = side;
        }
    }
    if max.is_infinite() {
        return max;
    }
    if found_nan {
        return f64::NAN;
    }
    if max == 0.0 {
        return max;
    }
    let mut csum = 1.0;
    let mut frac = 0.0;
    for side in sides {
        let ratio = side / max;
        let square = ratio * ratio;
        let old = csum;
        csum += square;
        frac += (old - csum) + square;
    }
    max * (csum - 1.0 + frac).sqrt()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hypot_edges() {
        assert_eq!(hypot(0.0, 0.0), 0.0);
        assert_eq!(hypot(-3.0, 0.0), 3.0);
        assert_eq!(hypot(3.0, 4.0), 5.0);
        assert_eq!(hypot(f64::INFINITY, f64::NAN), f64::INFINITY);
        assert!(hypot(1.0, f64::NAN).is_nan());
    }

    #[test]
    fn angles_round_trip_the_right_angle() {
        assert_eq!(radians(180.0), PI);
        assert_eq!(degrees(PI), 180.0);
    }
}
