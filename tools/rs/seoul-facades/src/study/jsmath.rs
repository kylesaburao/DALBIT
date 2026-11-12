//! The JS `Math` functions the study calls whose Rust counterparts aren't the same function, as the port uses them.
//!
//! - [`js_round`]: JS `Math.round` rounds halves toward +infinity (`Math.round(-2.5)` is -2), where Rust's `round`
//!   rounds them away from zero. Ported as V8 computes it (the ceiling, less one when it lies more than a half above),
//!   so it is exact, including on 0.49999999999999994 and past 2^52 where `floor(x + 0.5)` is wrong. The study's
//!   counts come from it (`stack`, line 412, and the per-edge counts), so it must be exact.
//! - [`js_hypot`]: `Math.hypot` takes any number of values. V8 scales by the largest and sums the squares with a
//!   compensation; this takes Rust's `hypot` pairwise, which agrees with it to about an ulp, far below the port's
//!   tolerance (`docs/ops/rules.md` "Don't overdo accuracy").
//! - [`js_pow`]: `Math.pow` (`litCells`, lines 1067 and 1071) is Rust's `powf`, which may differ from V8's in the last
//!   bit; the lit-room grids' cell-for-cell test proves no draw's branch moves.
//!
//! The rest the kernel calls equal Rust's on the study's (finite) inputs: `Math.floor`, `Math.abs`, `Math.sqrt`, and
//! `Math.min` and `Math.max` (which differ from Rust's only on NaN and on the sign of a zero). Rust's `sin` and
//! `cos` come from the platform's libm and may differ from V8's `Math.sin` and `Math.cos` by an ulp.

/// The half that JS `Math.round` compares against.
const HALF: f64 = 0.5;

/// JS `Math.round(x)`: the nearest integer, halves toward +infinity, `-0` for x in [-0.5, -0], NaN for NaN.
pub fn js_round(x: f64) -> f64 {
    let up = x.ceil();
    if up - HALF <= x { up } else { up - 1.0 }
}

/// JS `Math.hypot(...values)`: the square root of the sum of the squares, without overflow (0 for no values; NaN
/// for a NaN unless a value is infinite).
pub fn js_hypot(values: &[f64]) -> f64 {
    values.iter().fold(0.0, |acc, v| acc.hypot(*v))
}

/// JS `Math.pow(base, exponent)` for the study's finite arguments.
pub fn js_pow(base: f64, exponent: f64) -> f64 {
    base.powf(exponent)
}
