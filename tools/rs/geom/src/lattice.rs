//! The output lattice: every number a generator writes is an integer count of thousandths ([`Milli`]): studs for
//! positions and sizes, degrees for angles. Geometry is computed in f64, and every output piece is put on the lattice
//! before it is checked, so the checks see exactly what ships (arch-fable's proposal 1, adopted in the construction
//! plan).
//!
//! The lattice ports `DIGITS = 3` of `studio/context/seoul_plan_luau.py` (the decimal places of the generated tables;
//! `seoul_rows.py` stores numbers as given and the page writer rounds them there).
//!
//! Rounding: [`Milli::from_f64`] rounds half away from zero on `v * 1000`. Python's `round(v, 3)` rounds the exact
//! binary value of `v` to the nearest thousandth, ties to even; since few binary values sit exactly on a tie, it differs
//! from this only for values within an ulp or so of a half-thousandth, where the two land one thousandth apart. The
//! lattice doesn't need to match it: Rust output is compared with the Python pages by the per-element diff report, whose
//! move tolerance is far above a thousandth, and once a generator is Rust its own lattice is the reference.

use std::fmt;

use crate::error::{GeomError, Result, finite};
use crate::frame::{Frame, RowAngles};
use crate::vec::Vec3;

/// Thousandths per unit: the lattice's step is 1 / MILLI (`DIGITS = 3`, `studio/context/seoul_plan_luau.py`).
pub const MILLI: i64 = 1000;
/// The largest lattice count, 2^50 - 1 (about 1.1e12 studs): far inside the integers an f64 holds exactly (2^53), so
/// every count reads back to f64 ([`Milli::to_f64`]) and rounds back to itself ([`Milli::from_f64`]) with room to spare.
pub const LATTICE_MAX: i64 = (1 << 50) - 1;
/// Digits of the fractional part in [`Milli`]'s text (log10 of [`MILLI`]).
const FRACTION_DIGITS: usize = 3;
/// The digit dropped from the end of a fraction's text.
const TRAILING_ZERO: char = '0';

/// A count of thousandths on the output lattice (a stud or a degree, by context).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Milli(pub i64);

impl Milli {
    /// The nearest lattice value to `v`, ties away from zero (module doc); an error when `v` isn't finite or is beyond
    /// [`LATTICE_MAX`] thousandths.
    pub fn from_f64(v: f64) -> Result<Self> {
        let scaled = (finite("Milli::from_f64", v)? * lattice_scale()).round();
        if scaled.abs() > lattice_max_f64() {
            return Err(GeomError::LatticeRange { value: v });
        }
        // In range and integral, so the conversion is exact.
        #[allow(clippy::cast_possible_truncation)]
        Ok(Self(scaled as i64))
    }

    /// The value as f64: the count divided by [`MILLI`], the same double a reader parses from this value's text.
    #[must_use]
    pub fn to_f64(self) -> f64 {
        // |count| <= LATTICE_MAX, so the conversion is exact.
        #[allow(clippy::cast_precision_loss)]
        let count = self.0 as f64;
        count / lattice_scale()
    }
}

/// [`MILLI`] as f64.
fn lattice_scale() -> f64 {
    #[allow(clippy::cast_precision_loss)]
    let scale = MILLI as f64;
    scale
}

/// [`LATTICE_MAX`] as f64 (exact).
fn lattice_max_f64() -> f64 {
    #[allow(clippy::cast_precision_loss)]
    let max = LATTICE_MAX as f64;
    max
}

impl fmt::Display for Milli {
    /// The shortest decimal: `12.5`, `0.001`, `-3`; zero is `0`, never `-0`.
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let magnitude = self.0.unsigned_abs();
        let unit = MILLI.unsigned_abs();
        let (whole, part) = (magnitude / unit, magnitude % unit);
        let sign = if self.0 < 0 { "-" } else { "" };
        if part == 0 {
            return write!(f, "{sign}{whole}");
        }
        let digits = format!("{part:0FRACTION_DIGITS$}");
        write!(f, "{sign}{whole}.{}", digits.trim_end_matches(TRAILING_ZERO))
    }
}

/// A point or size on the lattice.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct LatticeVec3 {
    /// x thousandths.
    pub x: Milli,
    /// y thousandths.
    pub y: Milli,
    /// z thousandths.
    pub z: Milli,
}

impl LatticeVec3 {
    /// `v` put on the lattice (each part by [`Milli::from_f64`]).
    pub fn from_vec3(v: Vec3) -> Result<Self> {
        Ok(Self {
            x: Milli::from_f64(v.x)?,
            y: Milli::from_f64(v.y)?,
            z: Milli::from_f64(v.z)?,
        })
    }

    /// The lattice point as f64.
    #[must_use]
    pub fn to_vec3(self) -> Vec3 {
        Vec3::new(self.x.to_f64(), self.y.to_f64(), self.z.to_f64())
    }
}

/// A row's frame on the lattice: its centre in thousandths of a stud and its angles in thousandths of a degree, as the
/// row is written.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct LatticeFrame {
    /// The centre.
    pub position: LatticeVec3,
    /// Yaw, thousandths of a degree.
    pub yaw: Milli,
    /// Pitch, thousandths of a degree.
    pub pitch: Milli,
    /// Roll, thousandths of a degree.
    pub roll: Milli,
}

impl LatticeFrame {
    /// A row's centre and angles put on the lattice, as the row writes them.
    pub fn from_row(position: Vec3, angles: RowAngles) -> Result<Self> {
        Ok(Self {
            position: LatticeVec3::from_vec3(position)?,
            yaw: Milli::from_f64(angles.yaw)?,
            pitch: Milli::from_f64(angles.pitch)?,
            roll: Milli::from_f64(angles.roll)?,
        })
    }

    /// A frame put on the lattice through its row angles ([`Frame::row_angles`]).
    pub fn from_frame(frame: &Frame) -> Result<Self> {
        Self::from_row(frame.position, frame.row_angles())
    }

    /// The angles as f64 degrees.
    #[must_use]
    pub fn angles(&self) -> RowAngles {
        RowAngles {
            yaw: self.yaw.to_f64(),
            pitch: self.pitch.to_f64(),
            roll: self.roll.to_f64(),
        }
    }

    /// The frame the builder makes from the written row.
    #[must_use]
    pub fn to_frame(&self) -> Frame {
        Frame::from_row(self.position.to_vec3(), self.angles())
    }
}

/// `v` as it ships: put on the lattice and read back.
pub fn snap(v: f64) -> Result<f64> {
    Ok(Milli::from_f64(v)?.to_f64())
}

/// A point or size as it ships.
pub fn snap_vec3(v: Vec3) -> Result<Vec3> {
    Ok(LatticeVec3::from_vec3(v)?.to_vec3())
}

/// A frame as it ships: its row angles and centre on the lattice, rebuilt by the row transform.
pub fn snap_frame(frame: &Frame) -> Result<Frame> {
    Ok(LatticeFrame::from_frame(frame)?.to_frame())
}
