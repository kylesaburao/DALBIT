//! CPython 3.9's `math` functions and float operators whose results the ported values depend on, computed the way
//! CPython computes them so a value derived here has the Python value's bits: `radians` and `degrees` multiply by
//! CPython's constants; `hypot` and `dist` are CPython 3.9's `vector_norm` (a compensated sum, not the C library's
//! `hypot`, whose bits differ from it on about 38% of random pairs); `%`, `divmod` and `math.remainder` on floats are
//! `float_rem`, `float_divmod` and `m_remainder` ([`py_mod`], [`py_divmod`], [`py_remainder`]); `math.isclose` keeps its
//! order of tests; `round(x, ndigits)` on a float is [`pyround`] (exact half-even on the decimal value, [`round`]). The rest (`sqrt`, `sin`, `cos`, `asin`, `atan2`, `pow`, `fmod`) are the C library's on both sides, so
//! Rust's `f64` methods give the same bits; `x ** n` is `f64::powf`, never `powi`.
//!
//! Code ported from a Python function calls these where the Python calls them ([`crate::Vec2::length`] is `hypot`);
//! the `datum` crate re-exports this module.

pub mod round;

use std::f64::consts::PI;

use crate::Vec2;

pub use round::pyround;

/// CPython's `degToRad` (`Py_MATH_PI / 180.0`).
const DEG_TO_RAD: f64 = PI / 180.0;
/// CPython's `radToDeg` (`180.0 / Py_MATH_PI`).
const RAD_TO_DEG: f64 = 180.0 / PI;
/// `math.isclose`'s default `rel_tol`.
pub const ISCLOSE_REL_TOL: f64 = 1e-9;
/// Half: CPython's `float_divmod` quotient snap and `math.remainder`'s tie.
const HALF: f64 = 0.5;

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

/// `math.dist(p, q)` for plan points (3.9: `vector_norm` of the coordinate differences).
#[must_use]
pub fn dist(p: Vec2, q: Vec2) -> f64 {
    hypot(p.x - q.x, p.y - q.y)
}

/// Python's `a % b` on floats (`float_rem`): `fmod`, then moved into `b`'s sign; a zero takes `b`'s sign.
#[must_use]
pub fn py_mod(a: f64, b: f64) -> f64 {
    let m = a % b;
    if m == 0.0 {
        return 0.0f64.copysign(b);
    }
    if (b < 0.0) != (m < 0.0) { m + b } else { m }
}

/// `divmod(x, y)` on floats (`float_divmod`): (the floored quotient, the remainder with the divisor's sign).
#[must_use]
pub fn py_divmod(x: f64, y: f64) -> (f64, f64) {
    let mut m = x % y;
    let mut div = (x - m) / y;
    if m == 0.0 {
        m = 0.0_f64.copysign(y);
    } else if (y < 0.0) != (m < 0.0) {
        m += y;
        div -= 1.0;
    }
    let floordiv = if div == 0.0 {
        0.0_f64.copysign(x / y)
    } else {
        let f = div.floor();
        if div - f > HALF { f + 1.0 } else { f }
    };
    (floordiv, m)
}

/// `math.remainder(x, y)`: x less the nearest multiple of y, ties to the even multiple (finite arguments; NaN for a
/// zero y, as Python raises).
#[must_use]
pub fn py_remainder(x: f64, y: f64) -> f64 {
    if y == 0.0 || !x.is_finite() || !y.is_finite() {
        return f64::NAN;
    }
    let (absx, absy) = (x.abs(), y.abs());
    let m = absx % absy;
    let c = absy - m;
    let r = if m < c {
        m
    } else if m > c {
        -c
    } else {
        m - 2.0 * ((HALF * (absx - m)) % absy)
    };
    1.0_f64.copysign(x) * r
}

/// `math.isclose(a, b, rel_tol=ISCLOSE_REL_TOL, abs_tol=abs_tol)` (CPython's order of tests).
#[must_use]
pub fn isclose(a: f64, b: f64, abs_tol: f64) -> bool {
    if a == b {
        return true;
    }
    if a.is_infinite() || b.is_infinite() {
        return false;
    }
    let diff = (b - a).abs();
    diff <= (ISCLOSE_REL_TOL * b).abs() || diff <= (ISCLOSE_REL_TOL * a).abs() || diff <= abs_tol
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

    #[test]
    fn python_values() {
        // python3 -I -c 'import math; print(repr(math.hypot(3e-3, 4.1)), repr(-7.5 % 360), repr(7.5 % -360))'
        assert_eq!(hypot(3e-3, 4.1), 4.100_001_097_560_828_5);
        assert_eq!(py_mod(-7.5, 360.0), 352.5);
        assert_eq!(py_mod(7.5, -360.0), -352.5);
        assert_eq!(py_mod(-360.0, 360.0).to_bits(), 0.0f64.to_bits());
        assert_eq!(hypot(0.0, -0.0), 0.0);
        assert!(hypot(f64::NAN, f64::INFINITY).is_infinite());
        assert!(isclose(1.0, 1.0 + 1e-10, 0.0));
        assert!(!isclose(1.0, 1.0 + 1e-8, 0.0));
        assert!(isclose(0.0, 1e-6, 1e-5));
        assert_eq!(degrees(radians(90.0)), 90.0);
        assert_eq!(dist(Vec2::new(1.0, 1.0), Vec2::new(4.0, 5.0)), 5.0);
    }

    /// A whole turn, `2 * math.pi` (the cases below divide by it).
    const TURN: f64 = std::f64::consts::TAU;

    #[test]
    fn mod_matches_python() {
        // python3 -c "import math; print(repr(-1e-20 % (2*math.pi)), repr(-3.5 % (2*math.pi)), repr(7.0 % (2*math.pi)))"
        assert_eq!(py_mod(-1e-20, TURN), TURN);
        assert_eq!(py_mod(-3.5, TURN), 2.7831853071795862);
        assert_eq!(py_mod(7.0, TURN), 0.7168146928204138);
        assert!(py_mod(-0.0, TURN).is_sign_positive());
    }

    #[test]
    fn divmod_matches_python() {
        // python3 -c "import math; T=2*math.pi; print(divmod(-0.25, T), divmod(13.0, T), divmod(-13.0, T))"
        assert_eq!(py_divmod(-0.25, TURN), (-1.0, 6.033185307179586));
        assert_eq!(py_divmod(13.0, TURN), (2.0, 0.43362938564082754));
        assert_eq!(py_divmod(-13.0, TURN), (-3.0, 5.849555921538759));
    }

    #[test]
    fn remainder_matches_python() {
        // python3 -c "import math; T=2*math.pi; print(math.remainder(4.0, T), math.remainder(-4.0, T),
        //   math.remainder(2.5, 1.0), math.remainder(3.5, 1.0), math.remainder(-2.5, 1.0))"
        assert_eq!(py_remainder(4.0, TURN), -2.2831853071795862);
        assert_eq!(py_remainder(-4.0, TURN), 2.2831853071795862);
        assert_eq!(py_remainder(2.5, 1.0), 0.5);
        assert_eq!(py_remainder(3.5, 1.0), -0.5);
        assert_eq!(py_remainder(-2.5, 1.0), -0.5);
    }
}
