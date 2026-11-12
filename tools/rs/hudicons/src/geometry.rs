//! Curves and arcs flattened to polylines within [`FLATNESS`] grid units of the true curve, and `math.hypot` with
//! the bits CPython 3.12 and later give it (the flattening's thresholds compare its results). Pure, no I/O.

use std::f64::consts::PI;

/// A point on the icon grid.
pub type Point = (f64, f64);

/// Grid units: a flattened curve stays this close to the true one (0.14 px at the 34 px icon).
pub const FLATNESS: f64 = 0.1;
/// A cubic is split at most this many times deep.
const MAX_DEPTH: u32 = 12;
/// A cubic's control points stray from the chord by at most this share of their distance (the flatness bound).
const CONTROL_BOUND: f64 = 0.75;
/// Below this a length or radius counts as zero.
const EPSILON: f64 = 1e-12;

/// `math.hypot(x, y)` as CPython 3.12 and later compute it (`vector_norm`): the sides scaled by a power of two,
/// squared and summed losslessly, then one differential correction of the square root.
#[must_use]
pub fn hypot(x: f64, y: f64) -> f64 {
    let sides = [x.abs(), y.abs()];
    let mut max = 0.0;
    for side in sides {
        if side > max {
            max = side;
        }
    }
    if max.is_infinite() {
        return max;
    }
    if sides[0].is_nan() || sides[1].is_nan() {
        return f64::NAN;
    }
    if max == 0.0 {
        return max;
    }
    let max_e = frexp_exponent(max);
    if max_e < SUBNORMAL_EXPONENT {
        // ldexp(1.0, -max_e) would overflow: scale both sides to normals first, as vector_norm does
        return f64::MIN_POSITIVE * hypot(x / f64::MIN_POSITIVE, y / f64::MIN_POSITIVE);
    }
    let scale = pow2(-max_e);
    let mut csum = 1.0;
    let mut frac1 = 0.0;
    let mut frac2 = 0.0;
    for side in sides {
        let s = side * scale;
        let (hi, lo) = dl_mul(s, s);
        let (sum, err) = dl_fast_sum(csum, hi);
        csum = sum;
        frac1 += lo;
        frac2 += err;
    }
    let mut h = (csum - 1.0 + (frac1 + frac2)).sqrt();
    let (hi, lo) = dl_mul(-h, h);
    let (sum, err) = dl_fast_sum(csum, hi);
    csum = sum;
    frac1 += lo;
    frac2 += err;
    let r = csum - 1.0 + (frac1 + frac2);
    h += r / (2.0 * h);
    h / scale
}

/// A product as its rounded value and its exact error.
fn dl_mul(a: f64, b: f64) -> (f64, f64) {
    let z = a * b;
    (z, a.mul_add(b, -z))
}

/// A sum as its rounded value and its exact error, for `|a| >= |b|`.
fn dl_fast_sum(a: f64, b: f64) -> (f64, f64) {
    let x = a + b;
    let z = x - a;
    (x, b - z)
}

/// The bits of an `f64`'s exponent field.
const EXP_SHIFT: u32 = 52;
const EXP_MASK: u64 = 0x7ff;
/// The exponent bias, and frexp's (its mantissa is in [0.5, 1)).
const EXP_BIAS: i32 = 1023;
const FREXP_BIAS: i32 = 1022;

/// vector_norm rescales below this frexp exponent.
const SUBNORMAL_EXPONENT: i32 = -1023;
/// A subnormal times `2^SUBNORMAL_SHIFT` is normal.
const SUBNORMAL_SHIFT: i32 = 54;

/// `frexp(x)`'s exponent for a finite positive `x`.
fn frexp_exponent(x: f64) -> i32 {
    // the field is 11 bits, so it always fits an i32
    let field = i32::try_from((x.to_bits() >> EXP_SHIFT) & EXP_MASK).unwrap_or(0);
    if field == 0 {
        return frexp_exponent(x * pow2(SUBNORMAL_SHIFT)) - SUBNORMAL_SHIFT;
    }
    field - FREXP_BIAS
}

/// The exponent of the smallest subnormal, `2^-1074`.
const MIN_SUBNORMAL_EXPONENT: i32 = -1074;

/// `2^e`, exact for every `e` an `f64` holds (subnormals included); 0 below them.
fn pow2(e: i32) -> f64 {
    let field = e + EXP_BIAS;
    if field > 0 {
        return f64::from_bits(u64::try_from(field).unwrap_or(0) << EXP_SHIFT);
    }
    u32::try_from(e - MIN_SUBNORMAL_EXPONENT).map_or(0.0, |shift| f64::from_bits(1u64 << shift))
}

fn mid(a: Point, b: Point) -> Point {
    ((a.0 + b.0) / 2.0, (a.1 + b.1) / 2.0)
}

/// Appends the points after `p0` up to `p3` along the cubic, subdivided until flat.
pub fn flatten_cubic(p0: Point, p1: Point, p2: Point, p3: Point, out: &mut Vec<Point>) {
    flatten_cubic_at(p0, p1, p2, p3, out, 0);
}

fn flatten_cubic_at(p0: Point, p1: Point, p2: Point, p3: Point, out: &mut Vec<Point>, depth: u32) {
    let (ux, uy) = (p3.0 - p0.0, p3.1 - p0.1);
    let chord = hypot(ux, uy);
    let dist = |p: Point| {
        if chord < EPSILON {
            hypot(p.0 - p0.0, p.1 - p0.1)
        } else {
            ((p.0 - p0.0) * uy - (p.1 - p0.1) * ux).abs() / chord
        }
    };
    let (d1, d2) = (dist(p1), dist(p2));
    let far = if d2 > d1 { d2 } else { d1 };
    if depth >= MAX_DEPTH || far * CONTROL_BOUND <= FLATNESS {
        out.push(p3);
        return;
    }
    let (a, b, c) = (mid(p0, p1), mid(p1, p2), mid(p2, p3));
    let (d, e) = (mid(a, b), mid(b, c));
    let m = mid(d, e);
    flatten_cubic_at(p0, a, d, m, out, depth + 1);
    flatten_cubic_at(m, e, c, p3, out, depth + 1);
}

/// How many chords an arc of `radius` through `sweep` radians takes to stay within FLATNESS.
fn arc_steps(radius: f64, sweep: f64) -> u32 {
    if radius <= FLATNESS {
        return 1;
    }
    let step = 2.0 * (1.0 - FLATNESS / radius).acos();
    let n = (sweep.abs() / step).ceil();
    // a glyph's arc takes a few dozen chords; the cast saturates on anything absurd
    #[expect(
        clippy::cast_possible_truncation,
        clippy::cast_sign_loss,
        reason = "ceil of a small positive ratio"
    )]
    let n = n as u32;
    n.max(1)
}

/// The points after the start along an elliptical arc (`phi` in radians).
#[must_use]
pub fn ellipse_points(centre: Point, rx: f64, ry: f64, phi: f64, theta1: f64, sweep: f64) -> Vec<Point> {
    let n = arc_steps(if ry > rx { ry } else { rx }, sweep);
    let (cp, sp) = (phi.cos(), phi.sin());
    (1..=n)
        .map(|i| {
            let t = theta1 + sweep * f64::from(i) / f64::from(n);
            let (x, y) = (rx * t.cos(), ry * t.sin());
            (centre.0 + cp * x - sp * y, centre.1 + sp * x + cp * y)
        })
        .collect()
}

/// An SVG arc's flags.
#[derive(Debug, Clone, Copy)]
pub struct ArcFlags {
    /// The large-arc flag.
    pub large: bool,
    /// The sweep flag.
    pub sweep: bool,
}

/// SVG's endpoint arc to centre form (SVG 1.1 appendix F.6.5), flattened: the points after `p0`.
#[must_use]
pub fn flatten_arc(p0: Point, radii: (f64, f64), angle: f64, flags: ArcFlags, p1: Point) -> Vec<Point> {
    let (mut rx, mut ry) = (radii.0.abs(), radii.1.abs());
    if rx < EPSILON || ry < EPSILON || (p0.0 == p1.0 && p0.1 == p1.1) {
        return vec![p1];
    }
    let phi = geom::pymath::radians(angle);
    let (cp, sp) = (phi.cos(), phi.sin());
    let (dx, dy) = ((p0.0 - p1.0) / 2.0, (p0.1 - p1.1) / 2.0);
    let (x1, y1) = (cp * dx + sp * dy, -sp * dx + cp * dy);
    let lam = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry);
    if lam > 1.0 {
        rx *= lam.sqrt();
        ry *= lam.sqrt();
    }
    let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1;
    let den = rx * rx * y1 * y1 + ry * ry * x1 * x1;
    let ratio = num / den;
    let root = (if ratio > 0.0 { ratio } else { 0.0 }).sqrt();
    let coef = if flags.large == flags.sweep { -root } else { root };
    let (cxp, cyp) = (coef * rx * y1 / ry, -coef * ry * x1 / rx);
    let cx = cp * cxp - sp * cyp + (p0.0 + p1.0) / 2.0;
    let cy = sp * cxp + cp * cyp + (p0.1 + p1.1) / 2.0;
    let (ux, uy) = ((x1 - cxp) / rx, (y1 - cyp) / ry);
    let (vx, vy) = ((-x1 - cxp) / rx, (-y1 - cyp) / ry);
    let theta1 = uy.atan2(ux);
    let mut sweep = (ux * vy - uy * vx).atan2(ux * vx + uy * vy);
    if !flags.sweep && sweep > 0.0 {
        sweep -= 2.0 * PI;
    } else if flags.sweep && sweep < 0.0 {
        sweep += 2.0 * PI;
    }
    let mut pts = ellipse_points((cx, cy), rx, ry, phi, theta1, sweep);
    if let Some(last) = pts.last_mut() {
        *last = p1;
    }
    pts
}

/// A whole ellipse as a closed polyline from its last point.
#[must_use]
pub fn ellipse_subpath(centre: Point, rx: f64, ry: f64) -> Vec<Point> {
    let pts = ellipse_points(centre, rx, ry, 0.0, 0.0, 2.0 * PI);
    let mut out = Vec::with_capacity(pts.len() + 1);
    if let Some(&last) = pts.last() {
        out.push(last);
    }
    out.extend(pts);
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn hypot_is_exact_on_pythagorean_triples_and_handles_zero_and_infinity() {
        assert_eq!(hypot(3.0, 4.0).to_bits(), 5.0f64.to_bits());
        assert_eq!(hypot(-5.0, 12.0).to_bits(), 13.0f64.to_bits());
        assert_eq!(hypot(0.0, 0.0), 0.0);
        assert!(hypot(f64::INFINITY, f64::NAN).is_infinite());
        assert!(hypot(1.0, f64::NAN).is_nan());
    }

    #[test]
    fn a_flattened_quarter_circle_stays_within_flatness() {
        let pts = flatten_arc(
            (10.0, 0.0),
            (10.0, 10.0),
            0.0,
            ArcFlags {
                large: false,
                sweep: true,
            },
            (0.0, 10.0),
        );
        assert_eq!(pts.last(), Some(&(0.0, 10.0)));
        let mut prev = (10.0, 0.0);
        for p in pts {
            let m = mid(prev, p);
            assert!(10.0 - hypot(m.0, m.1) <= FLATNESS + 1e-9);
            prev = p;
        }
    }
}
