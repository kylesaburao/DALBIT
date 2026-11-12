//! The corner fill at a strip's end (`seoul_roof_skin_corner.py`; decision 12): where the domain's boundary turns one
//! corner between the two points a strip's edges leave it by, the end wedge closes only the triangle up to the line
//! between them; this fills the rest out to the corner in the end plate's own plane, as two right-angled wedges split
//! at the foot from the corner facing the triangle's longest side. The corner is filled by the strip laid first
//! whose end holds it (a corner in two strips' plates, a high course's lap, is filled once).

use geom::Vec2;
use geom::pymath::dist;
use poly::locate::point_segment_distance;
use seoul_core::consts::RoofDims;

use crate::error::RoofError;
use crate::skin::chain::Spec;
use crate::skin::consts::COVER_EDGE_TOL;
use crate::skin::laying::{Lay, LayOut};
use crate::skin::part::{SkinPart, Tag, wedge};
use crate::skin::piece::{end_xs, far};
use crate::skin::plate::{Plate, Xz, plate};
use crate::skin::stretch::Ends;
use crate::skin::strip::Strip;

/// `_on_edge(poly, p)`: the index of the polygon edge (vertex k to k + 1) p lies nearest (the first on a tie).
fn on_edge(poly: &[Vec2], p: Vec2) -> usize {
    let n = poly.len();
    let mut best = (0, f64::INFINITY);
    for k in 0..n {
        let d = point_segment_distance(p, poly[k], poly[(k + 1) % n]);
        if d < best.1 {
            best = (k, d);
        }
    }
    best.0
}

/// `_between(poly, a, b)`: the polygon's corners on its boundary between a and b (each on an edge), the shorter way.
fn between(poly: &[Vec2], a: Vec2, b: Vec2) -> Vec<Vec2> {
    let n = poly.len();
    if n == 0 {
        return Vec::new();
    }
    let (ka, kb) = (on_edge(poly, a), on_edge(poly, b));
    let forward: Vec<Vec2> = (0..(kb + n - ka) % n).map(|i| poly[(ka + 1 + i) % n]).collect();
    let back: Vec<Vec2> = (0..(ka + n - kb) % n).map(|i| poly[(ka + n - i % n) % n]).collect();
    if forward.len() <= back.len() { forward } else { back }
}

/// The cross product of `b - a` and `c - a` in plate coordinates.
fn turn(a: Xz, b: Xz, c: Xz) -> f64 {
    (b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)
}

/// `_right_pair(pl, tri, t, tag)`: a triangle (plate coordinates) as two right-angled wedges, split at the foot from
/// the corner facing its longest side.
fn right_pair(pl: &Plate, tri: [Xz; 3], tag: &Tag, wedge_min: f64) -> Vec<SkinPart> {
    let len = |i: usize| {
        let (p, q) = (tri[(i + 1) % 3], tri[(i + 2) % 3]);
        (q.x - p.x).hypot(q.z - p.z)
    };
    let k = (0..3).fold(0, |b, i| if len(i) > len(b) { i } else { b });
    let (c, p, q) = (tri[k], tri[(k + 1) % 3], tri[(k + 2) % 3]);
    let run = Xz::new(q.x - p.x, q.z - p.z);
    let u = ((c.x - p.x) * run.x + (c.z - p.z) * run.z) / (run.x * run.x + run.z * run.z);
    let foot = Xz::new(p.x + run.x * u, p.z + run.z * u);
    [p, q]
        .into_iter()
        .filter_map(|end| wedge(pl, foot, end, c, RoofDims::SHINGLE_T, tag, wedge_min))
        .collect()
}

/// `_corner_tris(pl, ab, corners, ci, own, gap)`: the fan from the end's hypotenuse ab, moved gap off it, through the
/// one corner standing beyond it (away from ci) within `own` of its centre line across; none for no corner or a run
/// of a chain's points (a curved edge).
fn corner_tris(pl: &Plate, ab: (Xz, Xz), corners: &[Vec2], ci: Xz, own: f64, gap: f64) -> Vec<[Xz; 3]> {
    let (ca, cb) = ab;
    let side = turn(ca, cb, ci);
    let out: Vec<Xz> = corners
        .iter()
        .map(|v| pl.coords(*v))
        .filter(|c| turn(ca, cb, *c) * side < 0.0 && c.z.abs() <= own)
        .collect();
    let run = (cb.x - ca.x).hypot(cb.z - ca.z);
    let [corner] = out.as_slice() else {
        return Vec::new();
    };
    if run <= 0.0 {
        return Vec::new();
    }
    let g = gap.copysign(-side);
    let off = Xz::new(g * -(cb.z - ca.z) / run, g * (cb.x - ca.x) / run);
    let (ca, cb) = (Xz::new(ca.x + off.x, ca.z + off.z), Xz::new(cb.x + off.x, cb.z + off.z));
    vec![[ca, *corner, cb]]
}

/// `leg_end(c, p, q)`: the across coordinate where a taper wedge's leg from its right angle c ends: q's, or where the
/// end line p q crosses the leg when q's would carry its tip past that line.
#[must_use]
pub fn leg_end(c: Xz, p: Xz, q: Xz) -> f64 {
    let run = Xz::new(q.x - p.x, q.z - p.z);
    let side = |v: Xz| run.x * (v.z - p.z) - run.z * (v.x - p.x);
    if run.x.abs() <= 0.0 || side(Xz::new(c.x, q.z)) * side(c) >= 0.0 {
        return q.z;
    }
    p.z + run.z * (c.x - p.x) / run.x
}

/// `_past(a, b, c)`: how far c stands off the line a b.
fn past(a: Xz, b: Xz, c: Xz) -> f64 {
    let run = (b.x - a.x).hypot(b.z - a.z);
    if run > 0.0 {
        turn(a, b, c).abs() / run
    } else {
        dist(Vec2::new(a.x, a.z), Vec2::new(c.x, c.z))
    }
}

/// `fill(lay, strip, poly, ends, specs, t0)`: the corner wedges at both ends of one laid stretch, at each end that is
/// open on the domain's boundary (`open`: the start where it lies past the strip's `t_min`; a crest seam's end has
/// none).
pub fn fill(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    poly: &[Vec2],
    ends: &Ends,
    specs: &[Spec],
    open: [bool; 2],
) -> Result<(), RoofError> {
    let (Some(first), Some(last)) = (specs.first(), specs.last()) else {
        return Ok(());
    };
    for (at, spec, open) in [(0, first, open[0]), (1, last, open[1])] {
        if !open {
            continue;
        }
        let corners = between(poly, ends[0][at], ends[1][at]);
        if corners.is_empty() {
            continue;
        }
        let pl = spec.pl;
        let zs = [pl.side(ends[0][0]) * spec.hz, pl.side(ends[1][0]) * spec.hz];
        let xs = end_xs(&pl, ends, zs, at);
        let ab = (Xz::new(xs[0], zs[0]), Xz::new(xs[1], zs[1]));
        let ci = Xz::new((spec.x0 + spec.x1) / 2.0, 0.0);
        let tris = corner_tris(&pl, ab, &corners, ci, spec.hz, lay.rules.joint_gap());
        let deep = tris.iter().map(|t| past(ab.0, ab.1, t[1])).fold(0.0, f64::max);
        if deep <= COVER_EDGE_TOL {
            continue;
        }
        let mine: Vec<Vec2> = corners
            .iter()
            .copied()
            .filter(|v| tris.iter().any(|t| pl.coords(*v) == t[1]))
            .collect();
        if mine.iter().any(|v| out.filled.contains(v)) {
            continue;
        }
        out.filled.extend(mine);
        for tri in tris {
            let mid_x = (tri[0].x + tri[1].x + tri[2].x) / 3.0;
            let frame = end_frame(lay, strip, (&pl, spec.lift), (xs, zs), at, mid_x)?;
            let on = tri.map(|c| frame.coords(pl.plan(c)));
            out.parts
                .extend(right_pair(&frame, on, &strip.tag, lay.rules.wedge_min()));
        }
    }
    Ok(())
}

/// `_frame(lay, strip, pl, end, at, x)`: the frame a corner triangle whose middle is at x lies on: the end plate's own,
/// or on a tapered end the taper's plate over x, lifted with the end plate.
fn end_frame(
    lay: &Lay,
    strip: &Strip,
    plate_lift: (&Plate, f64),
    end: ([f64; 2], [f64; 2]),
    at: usize,
    x: f64,
) -> Result<Plate, RoofError> {
    let (pl, raised) = plate_lift;
    let (xs0, zs0) = end;
    let k = far(xs0, at);
    let (xs, zs) = ((xs0[1 - k], xs0[k]), (zs0[1 - k], zs0[k]));
    let span = lay.rules.end_max();
    if (xs.1 - xs.0).abs() <= span {
        return Ok(*pl);
    }
    // A plate count and index, a handful (`_taper`'s).
    #[allow(
        clippy::cast_possible_truncation,
        clippy::cast_sign_loss,
        clippy::cast_precision_loss
    )]
    let (n, m) = {
        let n = ((xs.1 - xs.0).abs() / span).ceil() as i64;
        let m = (((x - xs.0) / (xs.1 - xs.0) * n as f64) as i64).max(0).min(n - 1);
        (n as f64, m as f64)
    };
    let (xa, xb) = (xs.0 + (xs.1 - xs.0) * m / n, xs.0 + (xs.1 - xs.0) * (m + 1.0) / n);
    let za = zs.1 + (zs.0 - zs.1) * (1.0 - m / n);
    let zc = (zs.1 + za) / 2.0;
    let (lo, hi) = if xa < xb { (xa, xb) } else { (xb, xa) };
    plate(
        lay.shell,
        pl.plan(Xz::new(lo, zc)),
        pl.plan(Xz::new(hi, zc)),
        lay.rules.mid(strip.lift) + raised,
        (za - zs.1).abs() / 2.0,
    )
}
