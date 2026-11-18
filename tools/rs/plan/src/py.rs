//! Python's builtins and `math` functions on [`Num`], with Python's result types:
//!
//! - [`round`] (`round(x)`) gives an int, ties to even; [`round_to`] (`round(x, n)`) leaves an int an int and rounds a
//!   float through [`geom::pymath::pyround`] (exact half-even on the decimal value).
//! - [`ceil`], [`floor`] (`math.ceil`, `math.floor`) and [`int`] (`int(x)`, toward zero) give ints; [`float`] a float.
//! - [`max`] and [`min`] give the winning operand with its own type, the first of equals (`max(0, 0.0)` is the int
//!   `0`); [`max_from`] and [`min_from`] fold a sequence the same way from its first item.
//! - [`sum`] is CPython 3.12 and later's: ints add as ints until the first float, then every item goes through
//!   Neumaier's compensated sum (3.9's plain float sum can differ in the last bit; the oracle is this machine's 3.15).
//! - [`radians`], [`sin`], [`cos`], [`sqrt`], [`atan2`], [`degrees`], [`hypot`] and [`dist`] are `math`'s:
//!   `hypot` and `dist` are CPython 3.12 and later's ([`geom::pymath::hypot_312`]), the version that wrote the
//!   committed outputs.
//! - [`sorted`] is a stable sort by value (`partial_cmp`, so `-0.0` and `0.0` keep their order).
//! - [`range`] and [`upto`] give ints and, as Python raises, panic on a float bound or a zero step; [`item`] is a
//!   list index (negative from the end, out of range a panic) and [`enumerate`] pairs items with int indices;
//!   [`copysign`] is `math.copysign` (a float).

use std::cmp::Ordering;

use geom::Vec2;
use geom::pymath;

use crate::num::{Float, Int, Num};

/// `round(x)`.
#[must_use]
#[allow(clippy::cast_possible_truncation)] // the plan's values are far inside i64's range
pub fn round(x: Num) -> Num {
    match x {
        Int(_) => x,
        Float(v) => Int(v.round_ties_even() as i64),
    }
}

/// `round(x, nd)`.
#[must_use]
pub fn round_to(x: Num, nd: i32) -> Num {
    match x {
        Int(_) => x,
        Float(v) => Float(pymath::pyround(v, nd)),
    }
}

/// `math.ceil(x)`.
#[must_use]
#[allow(clippy::cast_possible_truncation)] // as round
pub fn ceil(x: Num) -> Num {
    match x {
        Int(_) => x,
        Float(v) => Int(v.ceil() as i64),
    }
}

/// `math.floor(x)`.
#[must_use]
#[allow(clippy::cast_possible_truncation)] // as round
pub fn floor(x: Num) -> Num {
    match x {
        Int(_) => x,
        Float(v) => Int(v.floor() as i64),
    }
}

/// `int(x)`: toward zero.
#[must_use]
#[allow(clippy::cast_possible_truncation)] // as round
pub fn int(x: Num) -> Num {
    match x {
        Int(_) => x,
        Float(v) => Int(v.trunc() as i64),
    }
}

/// `float(x)`.
#[must_use]
pub fn float(x: Num) -> Num {
    Float(x.f())
}

/// `max(a, b)`: `b` only when it is greater.
#[must_use]
pub fn max(a: impl Into<Num>, b: impl Into<Num>) -> Num {
    let (a, b) = (a.into(), b.into());
    if b > a { b } else { a }
}

/// `min(a, b)`: `b` only when it is less.
#[must_use]
pub fn min(a: impl Into<Num>, b: impl Into<Num>) -> Num {
    let (a, b) = (a.into(), b.into());
    if b < a { b } else { a }
}

/// `max(first, *rest)`.
#[must_use]
pub fn max_from(first: Num, rest: impl IntoIterator<Item = Num>) -> Num {
    rest.into_iter().fold(first, max)
}

/// `min(first, *rest)`.
#[must_use]
pub fn min_from(first: Num, rest: impl IntoIterator<Item = Num>) -> Num {
    rest.into_iter().fold(first, min)
}

/// `sum(items)` (module doc).
#[must_use]
pub fn sum(items: impl IntoIterator<Item = Num>) -> Num {
    let mut items = items.into_iter();
    let mut total = 0i64;
    let first_float = loop {
        match items.next() {
            None => return Int(total),
            Some(Int(i)) => total += i,
            Some(Float(v)) => break v,
        }
    };
    let mut f = Int(total).f();
    let mut c = 0.0;
    for x in std::iter::once(first_float).chain(items.map(Num::f)) {
        let t = f + x;
        if f.abs() >= x.abs() {
            c += (f - t) + x;
        } else {
            c += (x - t) + f;
        }
        f = t;
    }
    if c != 0.0 && c.is_finite() {
        f += c;
    }
    Float(f)
}

/// `math.radians(x)`.
#[must_use]
pub fn radians(x: Num) -> f64 {
    pymath::radians(x.f())
}

/// `math.degrees(x)`.
#[must_use]
pub fn degrees(x: f64) -> f64 {
    pymath::degrees(x)
}

/// `math.sin(x)`.
#[must_use]
pub fn sin(x: f64) -> f64 {
    x.sin()
}

/// `math.cos(x)`.
#[must_use]
pub fn cos(x: f64) -> f64 {
    x.cos()
}

/// `x ** y`: an int to a non-negative int power stays an int; otherwise the C library's `pow` on the values
/// (`f64::powf`, never `powi`, whose bits differ).
#[must_use]
pub fn pow(x: Num, y: Num) -> Num {
    match (x, y) {
        (Int(a), Int(b)) if b >= 0 => u32::try_from(b)
            .ok()
            .and_then(|b| a.checked_pow(b))
            .map_or_else(|| Float(x.f().powf(y.f())), Int),
        _ => Float(x.f().powf(y.f())),
    }
}

/// `math.sqrt(x)`.
#[must_use]
pub fn sqrt(x: Num) -> f64 {
    x.f().sqrt()
}

/// `math.atan2(y, x)`.
#[must_use]
pub fn atan2(y: Num, x: Num) -> f64 {
    y.f().atan2(x.f())
}

/// `math.hypot(x, y)` (CPython 3.12 and later).
#[must_use]
pub fn hypot(x: Num, y: Num) -> f64 {
    pymath::hypot_312(x.f(), y.f())
}

/// `math.dist(p, q)` for plan points (CPython 3.12 and later).
#[must_use]
pub fn dist(p: (Num, Num), q: (Num, Num)) -> f64 {
    pymath::dist_312(Vec2::new(p.0.f(), p.1.f()), Vec2::new(q.0.f(), q.1.f()))
}

/// `enumerate(items)`: each item with its index as an int.
#[allow(clippy::cast_possible_wrap)] // the plan's sequences are far shorter than i64's range
pub fn enumerate<T>(items: impl IntoIterator<Item = T>) -> impl Iterator<Item = (Num, T)> {
    items.into_iter().enumerate().map(|(i, t)| (Int(i as i64), t))
}

/// `items[i]` with Python's index rules: a negative index counts from the end.
///
/// # Panics
/// On a float or out-of-range index (`TypeError`, `IndexError` in Python).
#[must_use]
pub fn item<T>(items: &[T], i: Num) -> &T {
    let Some(k) = i.as_int() else {
        panic!("TypeError: list indices must be integers or slices, not float");
    };
    let len = i64::try_from(items.len()).unwrap_or(i64::MAX);
    let at = if k < 0 { k + len } else { k };
    usize::try_from(at)
        .ok()
        .and_then(|a| items.get(a))
        .unwrap_or_else(|| panic!("IndexError: list index out of range: {k} of {len}"))
}

/// `math.copysign(x, y)`: a float with `y`'s sign.
#[must_use]
pub fn copysign(x: Num, y: Num) -> f64 {
    x.f().copysign(y.f())
}

/// `math.remainder(x, y)`.
#[must_use]
pub fn remainder(x: Num, y: Num) -> f64 {
    pymath::py_remainder(x.f(), y.f())
}

/// `range(start, stop, step)` of ints.
///
/// # Panics
/// On a float argument (`TypeError` in Python) or a zero step (`ValueError`), as Python raises.
#[must_use]
pub fn range(start: Num, stop: Num, step: Num) -> Vec<Num> {
    let (Some(a), Some(b), Some(s)) = (start.as_int(), stop.as_int(), step.as_int()) else {
        panic!("TypeError: 'float' object cannot be interpreted as an integer: range({start}, {stop}, {step})");
    };
    assert!(s != 0, "ValueError: range() arg 3 must not be zero");
    let mut out = Vec::new();
    let mut k = a;
    while (s > 0 && k < b) || (s < 0 && k > b) {
        out.push(Int(k));
        k += s;
    }
    out
}

/// `range(n)`.
#[must_use]
pub fn upto(n: Num) -> Vec<Num> {
    range(Int(0), n, Int(1))
}

/// Python's order of two numbers for a sort (incomparable NaNs as equal: the plan has none).
#[must_use]
pub fn order(a: &Num, b: &Num) -> Ordering {
    a.partial_cmp(b).unwrap_or(Ordering::Equal)
}

/// `sorted(items)` of numbers.
#[must_use]
pub fn sorted(mut items: Vec<Num>) -> Vec<Num> {
    items.sort_by(order);
    items
}

/// Python's lexicographic order of two equal-length-or-not sequences of numbers (tuples compare item by item, then
/// by length).
#[must_use]
pub fn order_seq(a: &[Num], b: &[Num]) -> Ordering {
    for (x, y) in a.iter().zip(b) {
        match order(x, y) {
            Ordering::Equal => {}
            o => return o,
        }
    }
    a.len().cmp(&b.len())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn round_and_friends_keep_python_types() {
        assert_eq!(round(Float(2.5)), Int(2));
        assert!(round(Float(2.5)).is_int());
        assert!(round_to(Int(5), 2).is_int());
        assert!(!round_to(Float(5.0), 2).is_int());
        assert!(ceil(Float(1.2)).is_int() && ceil(Float(1.2)) == 2);
        assert!(floor(Float(-1.2)) == -2);
        assert!(int(Float(-1.7)) == -1);
    }

    #[test]
    fn max_and_min_keep_the_first_of_equals() {
        assert!(max(0i64, 0.0).is_int());
        assert!(!max(0.0, 0i64).is_int());
        assert!(min(Float(-0.0), 0i64).f().is_sign_negative());
    }

    #[test]
    fn sum_is_compensated_once_a_float_appears() {
        let items = [Float(0.1), Float(1e16), Int(1), Float(-1e16)];
        assert_eq!(sum(items).f(), 1.1);
        assert!(sum([Int(1), Int(2)]).is_int());
    }
}
