//! Python's text for numbers, as `render_plan.py` writes them: `repr`/`str` and the f-string format specs it uses.
//!
//! | Python | here |
//! |---|---|
//! | `repr(x)`, `str(x)`, `f"{x}"` | [`repr`] (also `Num`'s `Display`) |
//! | `f"{x:.Nf}"` | [`fixed`] |
//! | `f"{x:W.Nf}"` | [`fixed_width`] |
//! | `f"{x:g}"` | [`general`] |
//! | `f"{x:W}"`, `f"{x:Wd}"` | [`width`] |
//! | `f"{s:W}"`, `f"{s:Ws}"` | [`pad`] |
//! | `html.escape(s)` | [`escape`] |
//!
//! A float's `repr` is the shortest text that reads back to it, fixed with at least one fraction digit (`68.0`) from
//! 1e-4 up to 1e16 and `d.ddde+XX` outside ([`luaupage::number::FloatRule::PythonRepr`]); `inf`, `-inf` and `nan`
//! are Python's. `.Nf` rounds the exact binary value, half to even on an exact tie (Rust's `{:.N}` does the same; the
//! committed corpus `tests/fixtures/pyfmt_corpus.txt`, written by CPython 3.15, holds both to it). An int formatted
//! with `f` or `g` is converted to a float first, as Python does. Numbers pad on the left, strings on the right, by
//! characters.

use luaupage::number::{FloatRule, Number};

use crate::num::{Float, Int, Num};

/// `%g`'s precision when the spec gives none.
const GENERAL_PRECISION: i32 = 6;
/// `%g` switches to exponent form below this decimal exponent.
const GENERAL_MIN_EXP: i32 = -4;
/// Python writes an exponent with at least this many digits.
const EXP_DIGITS: usize = 2;

/// `repr(x)` (and `str(x)`).
#[must_use]
pub fn repr(x: Num) -> String {
    match x {
        Int(i) => i.to_string(),
        Float(v) => repr_float(v),
    }
}

/// `repr(v)` of a float.
#[must_use]
pub fn repr_float(v: f64) -> String {
    if v.is_nan() {
        return "nan".to_owned();
    }
    if v.is_infinite() {
        return if v > 0.0 { "inf" } else { "-inf" }.to_owned();
    }
    let mut out = String::new();
    Number::Float(v, FloatRule::PythonRepr).write(&mut out);
    out
}

/// `f"{x:.{precision}f}"`.
#[must_use]
pub fn fixed(x: impl Into<Num>, precision: usize) -> String {
    let v = x.into().f();
    if !v.is_finite() {
        return repr_float(v);
    }
    format!("{v:.precision$}")
}

/// `f"{x:{width}.{precision}f}"`.
#[must_use]
pub fn fixed_width(x: impl Into<Num>, width: usize, precision: usize) -> String {
    left_pad(&fixed(x, precision), width)
}

/// `f"{x:g}"`: six significant digits, trailing zeros dropped, exponent form below 1e-4 or from 1e6.
#[must_use]
pub fn general(x: impl Into<Num>) -> String {
    let v = x.into().f();
    if !v.is_finite() {
        return repr_float(v);
    }
    if v == 0.0 {
        return if v.is_sign_negative() { "-0" } else { "0" }.to_owned();
    }
    let digits = (GENERAL_PRECISION - 1).unsigned_abs() as usize;
    let sci = format!("{v:.digits$e}");
    let (mantissa, exp) = sci.split_once('e').unwrap_or((&sci, "0"));
    let exp: i32 = exp.parse().unwrap_or(0);
    if (GENERAL_MIN_EXP..GENERAL_PRECISION).contains(&exp) {
        let places = (GENERAL_PRECISION - 1 - exp).unsigned_abs() as usize;
        strip_zeros(&format!("{v:.places$}")).to_owned()
    } else {
        let sign = if exp < 0 { '-' } else { '+' };
        let e = exp.unsigned_abs();
        format!("{}e{sign}{e:0EXP_DIGITS$}", strip_zeros(mantissa))
    }
}

/// `f"{x:{width}}"` (and `d` for an int): `str(x)` padded on the left.
#[must_use]
pub fn width(x: impl Into<Num>, width: usize) -> String {
    left_pad(&repr(x.into()), width)
}

/// `f"{s:{width}}"` for a string: padded on the right, by characters.
#[must_use]
pub fn pad(s: &str, width: usize) -> String {
    let n = s.chars().count();
    let mut out = s.to_owned();
    out.extend(std::iter::repeat_n(' ', width.saturating_sub(n)));
    out
}

/// `html.escape(s)` (`quote=True`): `&` first, then `<`, `>`, `"` and `'`.
#[must_use]
pub fn escape(s: &str) -> String {
    s.replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;")
        .replace('"', "&quot;")
        .replace('\'', "&#x27;")
}

/// `s` padded on the left to `width` characters.
fn left_pad(s: &str, width: usize) -> String {
    let n = s.chars().count();
    let mut out: String = std::iter::repeat_n(' ', width.saturating_sub(n)).collect();
    out.push_str(s);
    out
}

/// Fixed text without its trailing fraction zeros, and without the point when nothing follows it.
fn strip_zeros(s: &str) -> &str {
    if s.contains('.') {
        s.trim_end_matches('0').trim_end_matches('.')
    } else {
        s
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn repr_keeps_the_type() {
        assert_eq!(repr(Int(240)), "240");
        assert_eq!(repr(Float(68.0)), "68.0");
        assert_eq!(repr(Float(1e16)), "1e+16");
        assert_eq!(repr(Float(1e-5)), "1e-05");
        assert_eq!(repr(Float(-0.0)), "-0.0");
    }

    #[test]
    fn general_matches_percent_g() {
        assert_eq!(general(Int(5)), "5");
        assert_eq!(general(1e-5), "1e-05");
        assert_eq!(general(123_456_789.0), "1.23457e+08");
        assert_eq!(general(0.0001), "0.0001");
        assert_eq!(general(-0.0), "-0");
        assert_eq!(general(100_000.0), "100000");
        assert_eq!(general(1_000_000.0), "1e+06");
    }

    #[test]
    fn widths_and_escape() {
        assert_eq!(width(Float(6.0), 2), "6.0");
        assert_eq!(width(Int(6), 2), " 6");
        assert_eq!(pad("ab↔", 5), "ab↔  ");
        assert_eq!(fixed(Int(5), 0), "5");
        assert_eq!(escape("a&b<c>\"d'e"), "a&amp;b&lt;c&gt;&quot;d&#x27;e");
    }
}
