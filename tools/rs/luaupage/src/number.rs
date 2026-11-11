//! Numbers as a page writes and reads them: a lattice value ([`Milli`], thousandths) or a raw f64 written by a named
//! [`FloatRule`].
//!
//! # Against the Python's repr-after-round
//!
//! `seoul_plan_luau.normalise` writes `repr(round(v, 3))`, as an int when the rounded value is integral, and `-0` as
//! `0`. [`Number::lattice`] puts `v` on the lattice ([`Milli::from_f64`]) and writes geom's [`Milli`] text, the
//! shortest decimal of the count, never `-0`. Inside the lattice's range (below about 1.1e12) the two texts are the
//! same for every value both round alike: Python's repr only turns to an exponent at 1e16, and no nonzero value rounds
//! below 0.001. They differ only where the roundings differ: Python rounds the exact binary value half to even, the
//! lattice rounds `v * 1000` half away from zero (geom's `lattice` module doc), so a value within an ulp or so of a
//! half-thousandth can land one thousandth apart.
//!
//! The other generators write floats unrounded or rounded elsewhere: `district_plan.py`, `context_plan.py` and
//! `export_luau.py` write Python's `repr` (`-2000.0`, `1e+16`), which [`FloatRule::PythonRepr`] reproduces;
//! `skygarden_plan.py` rounds to 4 places and drops `.0`, and `skyceiling_plan.py` writes `%g` or `%.4f` with the
//! zeros stripped. [`FloatRule::Shortest`] is the shortest text that reads back to the same f64, with no exponent.

use std::fmt::Write as _;

use geom::lattice::{LATTICE_MAX, MILLI};
use geom::{GeomError, Milli};

use crate::error::Result;

/// How a raw f64 is written.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum FloatRule {
    /// The shortest decimal that reads back to the same f64, never with an exponent; zero (either sign) is `0`.
    Shortest,
    /// Python's `repr(float)`: the shortest round-trip digits, fixed notation with at least one fraction digit
    /// (`2000.0`) when the decimal exponent is from -4 to 15, else `d.ddde+XX` with at least two exponent digits.
    PythonRepr,
}

/// One number of a page.
#[derive(Clone, Copy, Debug)]
pub enum Number {
    /// A lattice value, written as geom's [`Milli`] text.
    Lattice(Milli),
    /// A raw f64 (finite), written by its rule.
    Float(f64, FloatRule),
}

/// Python's repr turns to an exponent when the decimal point would sit more than this many digits right of the first
/// digit's place (`float_repr_style` "short": `decpt > 16`).
const REPR_FIXED_MAX_DECPT: i32 = 16;
/// ... or at this many places or more left of it (`decpt <= -4`).
const REPR_FIXED_MIN_DECPT: i32 = -4;
/// Python writes the exponent with at least this many digits (`1e+16`, `1.5e-07`).
const REPR_EXP_DIGITS: usize = 2;
/// The fraction digits a lattice value holds (log10 of [`MILLI`]).
const LATTICE_DIGITS: usize = 3;
/// The radix of decimal text.
const DECIMAL: i64 = 10;

impl Number {
    /// `v` on the lattice (the Python's `round(v, 3)`, module doc); an error when `v` isn't finite or is out of range.
    pub fn lattice(v: f64) -> Result<Self> {
        Ok(Self::Lattice(Milli::from_f64(v)?))
    }

    /// An integer, on the lattice; an error beyond the lattice's range.
    pub fn int(i: i64) -> Result<Self> {
        match i.checked_mul(MILLI) {
            Some(count) if count.abs() <= LATTICE_MAX => Ok(Self::Lattice(Milli(count))),
            #[allow(clippy::cast_precision_loss)]
            _ => Err(GeomError::LatticeRange { value: i as f64 }.into()),
        }
    }

    /// A raw f64 written by `rule`; an error when it isn't finite.
    pub fn float(v: f64, rule: FloatRule) -> Result<Self> {
        if v.is_finite() {
            Ok(Self::Float(v, rule))
        } else {
            Err(GeomError::NonFinite { what: "Number::float" }.into())
        }
    }

    /// The value as f64 (a lattice value as the same double its text reads back to).
    #[must_use]
    pub fn value(self) -> f64 {
        match self {
            Self::Lattice(m) => m.to_f64(),
            Self::Float(v, _) => v,
        }
    }

    /// The number with its sign flipped (the reader's unary minus).
    #[must_use]
    pub fn negated(self) -> Self {
        match self {
            Self::Lattice(m) => Self::Lattice(Milli(-m.0)),
            Self::Float(v, rule) => Self::Float(-v, rule),
        }
    }

    /// Appends the number's text.
    pub fn write(self, out: &mut String) {
        match self {
            // Writing to a String can't fail.
            Self::Lattice(m) => {
                let _ = write!(out, "{m}");
            }
            Self::Float(v, FloatRule::Shortest) => {
                if v == 0.0 {
                    out.push('0');
                } else {
                    let _ = write!(out, "{v}");
                }
            }
            Self::Float(v, FloatRule::PythonRepr) => python_repr(v, out),
        }
    }

    /// A number token's text as the reader takes it: a lattice value when it is plain decimal digits with at most three
    /// significant fraction digits and in the lattice's range, else the f64 it parses to (as [`FloatRule::Shortest`]).
    /// `None` when it isn't a decimal number.
    #[must_use]
    pub fn parse(text: &str) -> Option<Self> {
        if let Some(m) = lattice_text(text) {
            return Some(Self::Lattice(m));
        }
        let v: f64 = text.parse().ok()?;
        v.is_finite().then_some(Self::Float(v, FloatRule::Shortest))
    }
}

impl PartialEq for Number {
    /// Numbers are equal when their values are: a lattice value and the f64 its text reads back to are the same
    /// number, whatever their rules.
    fn eq(&self, other: &Self) -> bool {
        self.value() == other.value()
    }
}

/// Plain decimal text (`123`, `12.5`, `2000.0`, `0.125000`) as a lattice count, when it holds at most
/// [`LATTICE_DIGITS`] significant fraction digits and fits the lattice.
fn lattice_text(text: &str) -> Option<Milli> {
    let (whole, fraction) = match text.split_once('.') {
        Some((w, f)) => (w, f),
        None => (text, ""),
    };
    if whole.is_empty() || !whole.bytes().all(|b| b.is_ascii_digit()) || !fraction.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    let fraction = fraction.trim_end_matches('0');
    if fraction.len() > LATTICE_DIGITS {
        return None;
    }
    let mut count: i64 = 0;
    for b in whole.bytes().chain(fraction.bytes()) {
        count = count.checked_mul(DECIMAL)?.checked_add(i64::from(b - b'0'))?;
    }
    for _ in fraction.len()..LATTICE_DIGITS {
        count = count.checked_mul(DECIMAL)?;
    }
    (count <= LATTICE_MAX).then_some(Milli(count))
}

/// Python's `repr(v)` for a finite f64 (FloatRule::PythonRepr's doc).
fn python_repr(v: f64, out: &mut String) {
    if v.is_sign_negative() {
        out.push('-');
    }
    // Rust's `{:e}` gives the shortest round-trip digits: `d[.ddd]e<exp>`.
    let sci = format!("{:e}", v.abs());
    let (mantissa, exp) = sci.split_once('e').unwrap_or((sci.as_str(), "0"));
    let digits: String = mantissa.chars().filter(char::is_ascii_digit).collect();
    let exp: i32 = exp.parse().unwrap_or(0);
    let decpt = exp + 1;
    let len = i32::try_from(digits.len()).unwrap_or(i32::MAX);
    if decpt > REPR_FIXED_MIN_DECPT && decpt <= REPR_FIXED_MAX_DECPT {
        if decpt <= 0 {
            out.push_str("0.");
            push_zeros(out, -decpt);
            out.push_str(&digits);
        } else if decpt >= len {
            out.push_str(&digits);
            push_zeros(out, decpt - len);
            out.push_str(".0");
        } else {
            let (head, tail) = digits.split_at(usize::try_from(decpt).unwrap_or(0));
            out.push_str(head);
            out.push('.');
            out.push_str(tail);
        }
        return;
    }
    let (first, rest) = digits.split_at(1);
    out.push_str(first);
    if !rest.is_empty() {
        out.push('.');
        out.push_str(rest);
    }
    let shown = decpt - 1;
    let sign = if shown < 0 { '-' } else { '+' };
    let _ = write!(out, "e{sign}{:0width$}", shown.unsigned_abs(), width = REPR_EXP_DIGITS);
}

/// Appends `n` zeros (none when `n` isn't positive).
fn push_zeros(out: &mut String, n: i32) {
    for _ in 0..n.max(0) {
        out.push('0');
    }
}
