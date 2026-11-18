//! Python's numbers: [`Num`] is an `int` or a `float` that keeps its type through arithmetic as Python's does, so a
//! value ported from `render_plan.py` prints as Python prints it (`240` for an int, `68.0` for a float).
//!
//! # Semantics (each as CPython's)
//!
//! - `+`, `-`, `*`: int with int stays int; anything with a float is a float (the int converted first, exactly for the
//!   plan's magnitudes). Rust literals mix in directly: `CORE[0] + 2`, `x * 0.5`, `2 * x`.
//! - `/` is always a float (true division of the two values as doubles: exact ints, so correctly rounded).
//! - [`Num::floordiv`] is `//` and `%` is Python's modulo: int with int stays int, floored (the result takes the
//!   divisor's sign); with a float they are CPython's `float_divmod` and `float_rem` ([`geom::pymath::py_divmod`],
//!   [`geom::pymath::py_mod`]).
//! - `/`, `//` and `%` by zero (an int or a float, `-0.0` too) panic with `ZeroDivisionError`, where Python raises.
//! - `==` and `<` compare values, int against float exactly (`2 == 2.0`), so `-0.0 == 0.0`.
//! - The builtins in [`crate::py`] (`round`, `min`, `max`, `sum`, `math.ceil`, ...) keep Python's result types.
//!
//! Python's ints are unbounded; the plan's are small, so an `i64` holds every one.

use std::cmp::Ordering;
use std::fmt;
use std::ops::{Add, Div, Mul, Neg, Rem, Sub};

use geom::pymath::{py_divmod, py_mod};

/// A Python `int` or `float`.
#[derive(Clone, Copy, Debug)]
pub enum Num {
    /// An `int`.
    Int(i64),
    /// A `float`.
    Float(f64),
}

pub use Num::{Float, Int};

impl Num {
    /// The value as a double (`float(x)`'s value).
    #[must_use]
    #[allow(clippy::cast_precision_loss)] // the plan's ints are far inside f64's exact range
    pub const fn f(self) -> f64 {
        match self {
            Int(i) => i as f64,
            Float(v) => v,
        }
    }

    /// Whether it is an `int`.
    #[must_use]
    pub const fn is_int(self) -> bool {
        matches!(self, Int(_))
    }

    /// The int, when it is one.
    #[must_use]
    pub const fn as_int(self) -> Option<i64> {
        match self {
            Int(i) => Some(i),
            Float(_) => None,
        }
    }

    /// Python's `self // rhs`.
    ///
    /// # Panics
    /// When `rhs` is zero, as Python raises `ZeroDivisionError`.
    #[must_use]
    pub fn floordiv(self, rhs: impl Into<Num>) -> Num {
        let rhs = rhs.into();
        nonzero(rhs, "integer division or modulo by zero");
        match (self, rhs) {
            (Int(a), Int(b)) => Int(a.div_euclid(b) - i64::from(b < 0 && a.rem_euclid(b) != 0)),
            (a, b) => Float(py_divmod(a.f(), b.f()).0),
        }
    }

    /// Python's `abs(self)`.
    #[must_use]
    pub fn abs(self) -> Num {
        match self {
            Int(i) => Int(i.abs()),
            Float(v) => Float(v.abs()),
        }
    }

    /// The two operands' arithmetic: the int rule when both are ints, else the float rule on their values.
    fn arith(self, rhs: Num, int: fn(i64, i64) -> i64, float: fn(f64, f64) -> f64) -> Num {
        match (self, rhs) {
            (Int(a), Int(b)) => Int(int(a, b)),
            (a, b) => Float(float(a.f(), b.f())),
        }
    }
}

impl Default for Num {
    /// `int()`: 0.
    fn default() -> Self {
        Int(0)
    }
}

impl From<i64> for Num {
    fn from(i: i64) -> Self {
        Int(i)
    }
}

impl From<f64> for Num {
    fn from(v: f64) -> Self {
        Float(v)
    }
}

impl From<&Num> for Num {
    fn from(n: &Num) -> Self {
        *n
    }
}

impl From<i32> for Num {
    fn from(i: i32) -> Self {
        Int(i64::from(i))
    }
}

impl PartialEq for Num {
    fn eq(&self, other: &Self) -> bool {
        match (*self, *other) {
            (Int(a), Int(b)) => a == b,
            (a, b) => a.f() == b.f(),
        }
    }
}

impl PartialOrd for Num {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        match (*self, *other) {
            (Int(a), Int(b)) => Some(a.cmp(&b)),
            (a, b) => a.f().partial_cmp(&b.f()),
        }
    }
}

impl PartialEq<i64> for Num {
    fn eq(&self, other: &i64) -> bool {
        *self == Int(*other)
    }
}

impl PartialOrd<i64> for Num {
    fn partial_cmp(&self, other: &i64) -> Option<Ordering> {
        self.partial_cmp(&Int(*other))
    }
}

impl PartialEq<f64> for Num {
    fn eq(&self, other: &f64) -> bool {
        *self == Float(*other)
    }
}

impl PartialOrd<f64> for Num {
    fn partial_cmp(&self, other: &f64) -> Option<Ordering> {
        self.partial_cmp(&Float(*other))
    }
}

impl PartialEq<Num> for i64 {
    fn eq(&self, other: &Num) -> bool {
        Int(*self) == *other
    }
}

impl PartialOrd<Num> for i64 {
    fn partial_cmp(&self, other: &Num) -> Option<Ordering> {
        Int(*self).partial_cmp(other)
    }
}

impl PartialEq<Num> for f64 {
    fn eq(&self, other: &Num) -> bool {
        Float(*self) == *other
    }
}

impl PartialOrd<Num> for f64 {
    fn partial_cmp(&self, other: &Num) -> Option<Ordering> {
        Float(*self).partial_cmp(other)
    }
}

impl Neg for Num {
    type Output = Num;
    fn neg(self) -> Num {
        match self {
            Int(i) => Int(-i),
            Float(v) => Float(-v),
        }
    }
}

/// Python's `ZeroDivisionError` for a zero divisor.
///
/// # Panics
/// When `divisor` is zero (`-0.0` too).
fn nonzero(divisor: Num, what: &str) {
    assert!(divisor != Int(0), "ZeroDivisionError: {what}");
}

/// Python's int `%`: the remainder takes the divisor's sign.
fn int_mod(a: i64, b: i64) -> i64 {
    let r = a % b;
    if r != 0 && ((r < 0) != (b < 0)) { r + b } else { r }
}

/// Implements one operator for `Num op Num` and every mix with `i64` and `f64` on either side.
macro_rules! operator {
    ($trait:ident, $method:ident, |$a:ident, $b:ident| $body:expr) => {
        impl $trait for Num {
            type Output = Num;
            fn $method(self, rhs: Num) -> Num {
                let ($a, $b) = (self, rhs);
                $body
            }
        }
        impl $trait<i64> for Num {
            type Output = Num;
            fn $method(self, rhs: i64) -> Num {
                $trait::$method(self, Int(rhs))
            }
        }
        impl $trait<f64> for Num {
            type Output = Num;
            fn $method(self, rhs: f64) -> Num {
                $trait::$method(self, Float(rhs))
            }
        }
        impl $trait<Num> for i64 {
            type Output = Num;
            fn $method(self, rhs: Num) -> Num {
                $trait::$method(Int(self), rhs)
            }
        }
        impl $trait<Num> for f64 {
            type Output = Num;
            fn $method(self, rhs: Num) -> Num {
                $trait::$method(Float(self), rhs)
            }
        }
    };
}

operator!(Add, add, |a, b| a.arith(b, |x, y| x + y, |x, y| x + y));
operator!(Sub, sub, |a, b| a.arith(b, |x, y| x - y, |x, y| x - y));
operator!(Mul, mul, |a, b| a.arith(b, |x, y| x * y, |x, y| x * y));
operator!(Div, div, |a, b| {
    nonzero(b, "division by zero");
    Float(a.f() / b.f())
});
operator!(Rem, rem, |a, b| {
    nonzero(b, "integer modulo by zero");
    a.arith(b, int_mod, py_mod)
});

impl fmt::Display for Num {
    /// Python's `str(x)` (the same text as `repr` for a number): [`crate::pyfmt::repr`].
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&crate::pyfmt::repr(*self))
    }
}

/// An array of Python ints (a tuple literal of ints).
#[must_use]
pub const fn ints<const N: usize>(v: [i64; N]) -> [Num; N] {
    let mut out = [Int(0); N];
    let mut k = 0;
    while k < N {
        out[k] = Int(v[k]);
        k += 1;
    }
    out
}

/// An array of Python floats (a tuple literal of floats).
#[must_use]
pub const fn floats<const N: usize>(v: [f64; N]) -> [Num; N] {
    let mut out = [Float(0.0); N];
    let mut k = 0;
    while k < N {
        out[k] = Float(v[k]);
        k += 1;
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn int_stays_int_and_division_is_float() {
        assert!((Int(3) + 4).is_int());
        assert!(!(Int(3) + 0.5).is_int());
        assert!(!(Int(4) / 2).is_int());
        assert_eq!((Int(4) / 2).f(), 2.0);
        assert!((2 * Int(3)).is_int());
    }

    #[test]
    fn floor_division_and_modulo_follow_the_divisor() {
        assert_eq!(Int(7).floordiv(2), Int(3));
        assert_eq!(Int(-7).floordiv(2), Int(-4));
        assert_eq!(Int(7).floordiv(-2), Int(-4));
        assert_eq!(Int(-7).floordiv(-2), Int(3));
        assert_eq!(Int(-7) % 360, Int(353));
        assert_eq!(Int(7) % -360, Int(-353));
        assert!(Int(7).floordiv(2.0).f() == 3.0 && !Int(7).floordiv(2.0).is_int());
        assert_eq!((Float(-30.0) % 360).f(), 330.0);
    }

    #[test]
    #[should_panic(expected = "ZeroDivisionError")]
    fn true_division_by_zero_panics() {
        let _ = Int(3) / 0;
    }

    #[test]
    #[should_panic(expected = "ZeroDivisionError")]
    fn float_division_by_negative_zero_panics() {
        let _ = Float(3.0) / -0.0;
    }

    #[test]
    #[should_panic(expected = "ZeroDivisionError")]
    fn floor_division_by_zero_panics() {
        let _ = Int(3).floordiv(0);
    }

    #[test]
    #[should_panic(expected = "ZeroDivisionError")]
    fn float_floor_division_by_zero_panics() {
        let _ = Float(3.0).floordiv(0.0);
    }

    #[test]
    #[should_panic(expected = "ZeroDivisionError")]
    fn modulo_by_zero_panics() {
        let _ = Int(3) % 0;
    }

    #[test]
    #[should_panic(expected = "ZeroDivisionError")]
    fn float_modulo_by_zero_panics() {
        let _ = Float(3.0) % 0.0;
    }

    #[test]
    fn comparisons_are_by_value() {
        assert_eq!(Int(2), Float(2.0));
        assert!(Int(2) < Float(2.5));
        assert_eq!(Float(-0.0), Int(0));
    }
}
