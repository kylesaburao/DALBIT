//! The checks' shared geometry and text helpers: Python's `rect_gap`, `min` and `max` over a sequence, the sort order
//! of a gap list, tuple reprs and the `ok`/`LOW` verdict word.

use std::cmp::Ordering;

use crate::num::{Int, Num};
use crate::py;
use crate::registry::Local;

/// render_plan.py:3778 `rect_gap`: the plan distance between two rects (x0, y0, x1, y1): 0 when they overlap or
/// touch.
#[must_use]
pub fn rect_gap(a: &[Num; 4], b: &[Num; 4]) -> f64 {
    let dx = py::max_from(Int(0), [b[0] - a[2], a[0] - b[2]]);
    let dy = py::max_from(Int(0), [b[1] - a[3], a[1] - b[3]]);
    py::hypot(dx, dy)
}

/// Python's `min(items)` over floats (the first of equals, as `min` keeps).
///
/// # Panics
/// On an empty sequence, as Python raises `ValueError`.
#[must_use]
pub fn min_f(items: impl IntoIterator<Item = f64>) -> f64 {
    items
        .into_iter()
        .reduce(|a, b| if b < a { b } else { a })
        .unwrap_or_else(|| panic!("ValueError: min() arg is an empty sequence"))
}

/// Python's `min(items)` over numbers (the first of equals, with its own type).
///
/// # Panics
/// On an empty sequence, as Python raises `ValueError`.
#[must_use]
pub fn min_num(items: impl IntoIterator<Item = Num>) -> Num {
    items
        .into_iter()
        .reduce(py::min)
        .unwrap_or_else(|| panic!("ValueError: min() arg is an empty sequence"))
}

/// Python's `max(items)` over numbers (the first of equals, with its own type).
///
/// # Panics
/// On an empty sequence, as Python raises `ValueError`.
#[must_use]
pub fn max_num(items: impl IntoIterator<Item = Num>) -> Num {
    items
        .into_iter()
        .reduce(py::max)
        .unwrap_or_else(|| panic!("ValueError: max() arg is an empty sequence"))
}

/// Python's order of two floats in a sorted tuple (by value, so `-0.0` and `0.0` tie and the next item decides).
#[must_use]
pub fn cmp_f(a: f64, b: f64) -> Ordering {
    a.partial_cmp(&b).unwrap_or(Ordering::Equal)
}

/// `repr` of a tuple of numbers, as an f-string shows `{pt}`.
#[must_use]
pub fn tuple_repr(items: &[Num]) -> String {
    Local::Tuple(items.to_vec()).repr()
}

/// `'ok ' if good else 'LOW'`.
#[must_use]
pub const fn verdict(good: bool) -> &'static str {
    if good { "ok " } else { "LOW" }
}
