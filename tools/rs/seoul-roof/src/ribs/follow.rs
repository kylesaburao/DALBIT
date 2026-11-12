//! The lattice's fit to S from under (`seoul_roof_ribs_follow.py`): a rib's top keeps to the deck line, every member's
//! top under S plus `RIB_RISE`. Pure geometry, values passed in; `height` is S's height at a plan point.
//!
//! - [`rise_split`]: stations along a plan line for a chord lifted onto S: a chord over a hollow or a crease takes a
//!   station where it stands highest ([`SAMPLES`], then [`REFINE`] golden-section steps), then again on each side,
//!   until none stands more than `rise` over S or a span is `least` short of splitting.
//! - [`stands_over`]: whether a straight top line stands more than `rise` over S anywhere over a span.
//! - [`pitch_down`], [`turned`] and [`Turn`]: a fill's tip-down turn about its base's bottom edge (design row B8: a
//!   named-tolerance solver, [`PITCH_PASSES`] fixed-point passes).
//!
//! The arithmetic is the Python's, in its order.

use geom::{Vec2, Vec3};
use seoul_core::consts::{PyDatum, PyValue};

use crate::error::RoofError;
use crate::joint::at;

/// The module's Python file.
pub const FOLLOW_PY: &str = "studio/context/seoul_roof_ribs_follow.py";
/// Samples along a chord for the point it stands highest over S (`seoul_roof_ribs_follow.py:29`).
pub const SAMPLES: usize = 16;
/// Golden-section steps closing on that point (`seoul_roof_ribs_follow.py:30`).
pub const REFINE: usize = 24;
/// Fixed-point passes of a run's turn (`seoul_roof_ribs_follow.py:32`).
pub const PITCH_PASSES: usize = 3;
/// Top points this share of the run's reach from the pivot don't set its turn (`seoul_roof_ribs_follow.py:33`).
pub const PITCH_BASE_SHARE: f64 = 0.125;

/// The datum rows of the constants above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum("SAMPLES", 29, PyValue::Int(SAMPLES as i64)),
    datum("REFINE", 30, PyValue::Int(REFINE as i64)),
    datum("PITCH_PASSES", 32, PyValue::Int(PITCH_PASSES as i64)),
    datum("PITCH_BASE_SHARE", 33, PyValue::Float(PITCH_BASE_SHARE)),
];

const fn datum(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: FOLLOW_PY,
        line,
        item: None,
        value,
    }
}

/// `GOLDEN = (math.sqrt(5.0) - 1.0) / 2.0` (`seoul_roof_ribs_follow.py:31`).
fn golden() -> f64 {
    const FIVE: f64 = 5.0;
    (FIVE.sqrt() - 1.0) / 2.0
}

/// Where `f` peaks between `lo` and `hi` (`_golden_top`).
fn golden_top(f: &impl Fn(f64) -> Result<f64, RoofError>, lo: f64, hi: f64) -> Result<f64, RoofError> {
    let g = golden();
    let (mut lo, mut hi) = (lo, hi);
    let (mut x1, mut x2) = (hi - g * (hi - lo), lo + g * (hi - lo));
    let (mut f1, mut f2) = (f(x1)?, f(x2)?);
    for _ in 0..REFINE {
        if f1 > f2 {
            (hi, x2, f2) = (x2, x1, f1);
            x1 = hi - g * (hi - lo);
            f1 = f(x1)?;
        } else {
            (lo, x1, f1) = (x1, x2, f2);
            x2 = lo + g * (hi - lo);
            f2 = f(x2)?;
        }
    }
    Ok((lo + hi) / 2.0)
}

/// Whether the straight line `o + s t` (a piece's top centre line) stands more than `rise` over S anywhere for `s`
/// over `span` ([`SAMPLES`] steps).
pub fn stands_over(
    height: &impl Fn(Vec2) -> Result<f64, RoofError>,
    o: Vec3,
    t: Vec3,
    span: (f64, f64),
    rise: f64,
) -> Result<bool, RoofError> {
    for k in 0..=SAMPLES {
        let p = at(o, &[(t, span.0 + (span.1 - span.0) * k as f64 / SAMPLES as f64)]);
        if p.z - height(p.plan())? > rise {
            return Ok(true);
        }
    }
    Ok(false)
}

/// `[s0, .., s1]`: stations along the plan line `xy` for a chord lifted onto S (module doc).
pub fn rise_split(
    height: &impl Fn(Vec2) -> Result<f64, RoofError>,
    xy: &impl Fn(f64) -> Vec2,
    s0: f64,
    s1: f64,
    least: f64,
    rise: f64,
) -> Result<Vec<f64>, RoofError> {
    if s1 - s0 < 2.0 * least {
        return Ok(vec![s0, s1]);
    }
    let (z0, z1) = (height(xy(s0))?, height(xy(s1))?);
    let over = |s: f64| -> Result<f64, RoofError> { Ok(z0 + (z1 - z0) * (s - s0) / (s1 - s0) - height(xy(s))?) };
    let step = (s1 - s0) / SAMPLES as f64;
    let mut top = 0;
    let mut most = f64::NEG_INFINITY;
    for k in 1..SAMPLES {
        let r = over(s0 + k as f64 * step)?;
        if k == 1 || r > most {
            (top, most) = (k - 1, r);
        }
    }
    if most <= rise {
        return Ok(vec![s0, s1]);
    }
    let at = golden_top(&over, s0 + top as f64 * step, s0 + (top + 2) as f64 * step)?;
    let at = crate::joint::py_min(crate::joint::py_max(at, s0 + least), s1 - least);
    let mut out = rise_split(height, xy, s0, at, least, rise)?;
    out.extend(rise_split(height, xy, at, s1, least, rise)?.into_iter().skip(1));
    Ok(out)
}

/// The point `p` after a turn of `angle` about `pivot` in the plane of `along` and `up` (unit, square to each other).
#[must_use]
pub fn turned(p: Vec3, pivot: Vec3, along: Vec3, up: Vec3, angle: f64) -> Vec3 {
    let d = p - pivot;
    let x = d.x * along.x + d.y * along.y + d.z * along.z;
    let y = d.x * up.x + d.y * up.y + d.z * up.z;
    let (c, s) = (angle.cos(), angle.sin());
    let (dx, dy) = (x * (c - 1.0) + y * s, -x * s + y * (c - 1.0));
    Vec3::new(
        p.x + along.x * dx + up.x * dy,
        p.y + along.y * dx + up.y * dy,
        p.z + along.z * dx + up.z * dy,
    )
}

/// How far to turn a straight run about `pivot`, tip down, so its top points stand at most `rise` over S; 0 when they
/// already do (`pitch_down`).
pub fn pitch_down(
    height: &impl Fn(Vec2) -> Result<f64, RoofError>,
    tops: &[Vec3],
    pivot: Vec3,
    along: Vec3,
    up: Vec3,
    rise: f64,
) -> Result<f64, RoofError> {
    let tops: Vec<(Vec3, f64)> = tops
        .iter()
        .map(|q| {
            (
                *q,
                (q.x - pivot.x) * along.x + (q.y - pivot.y) * along.y + (q.z - pivot.z) * along.z,
            )
        })
        .collect();
    pitch_down_at(height, &tops, pivot, along, up, rise)
}

/// [`pitch_down`] given each top point's reach along `along` from the pivot (a caller that knows it exactly: a
/// fill's top points lie at the piece's end or its far leg, so the reaches are exact where the world points carry
/// rounding).
pub fn pitch_down_at(
    height: &impl Fn(Vec2) -> Result<f64, RoofError>,
    tops: &[(Vec3, f64)],
    pivot: Vec3,
    along: Vec3,
    up: Vec3,
    rise: f64,
) -> Result<f64, RoofError> {
    let far = tops.iter().map(|t| t.1).fold(None, |m: Option<f64>, x| match m {
        Some(m) if x <= m => Some(m),
        _ => Some(x),
    });
    let far = far.unwrap_or(0.0);
    if far <= 0.0 {
        return Ok(0.0);
    }
    let mut angle = 0.0;
    for _ in 0..PITCH_PASSES {
        let mut more: f64 = 0.0;
        for &(q, x) in tops {
            if x < far * PITCH_BASE_SHARE {
                continue;
            }
            let p = turned(q, pivot, along, up, angle);
            more = crate::joint::py_max(more, (p.z - height(p.plan())? - rise) / x);
        }
        if more <= 0.0 {
            break;
        }
        angle += more.atan();
    }
    Ok(angle)
}

/// A wedge fill's turn, tip down about its base's bottom edge (`pivot`, the piece end's bottom edge).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Turn {
    /// The bottom edge it turns about.
    pub pivot: Vec3,
    /// Along the piece, out of its end.
    pub along: Vec3,
    /// The piece's up.
    pub up: Vec3,
    /// The turn.
    pub angle: f64,
    /// The fill's depth.
    pub depth: f64,
}

impl Turn {
    /// How far the base and the piece's end draw back along the piece together.
    #[must_use]
    pub fn back(&self) -> f64 {
        self.depth * self.angle.sin()
    }

    /// The turned along.
    #[must_use]
    pub fn along2(&self) -> Vec3 {
        at(
            Vec3::ZERO,
            &[(self.along, self.angle.cos()), (self.up, -self.angle.sin())],
        )
    }

    /// The turned up.
    #[must_use]
    pub fn up2(&self) -> Vec3 {
        at(
            Vec3::ZERO,
            &[(self.up, self.angle.cos()), (self.along, self.angle.sin())],
        )
    }

    /// The wedge's centre for its along leg `leg`.
    #[must_use]
    pub fn centre(&self, leg: f64) -> Vec3 {
        at(
            self.pivot,
            &[
                (self.along, -self.back()),
                (self.along2(), leg / 2.0),
                (self.up2(), self.depth / 2.0),
            ],
        )
    }
}
