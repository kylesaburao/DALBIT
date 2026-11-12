//! Where the diamond cross pieces stand (`seoul_roof_ribs_cross.py`'s pure parts): along a rib, the other pieces'
//! ends that cross it ([`crossings`]), the stretches of its built range longer than [`UNCROSSED_PITCHES`] pitches
//! between them with the bearing a piece there takes ([`uncrossed`], [`nearest`]), and a rib's built runs ([`runs`]).

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::consts::{PyDatum, PyValue};

use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::ribs::rib::LAYOUT_PY;

/// The cross module's Python file.
pub const CROSS_PY: &str = "studio/context/seoul_roof_ribs_cross.py";
/// A stretch with no crossing for this many rib pitches is uncrossed (`seoul_roof_ribs_cross.py:44`).
pub const UNCROSSED_PITCHES: u32 = 5;
/// A cross piece reaches its neighbouring rib within this many pitches along its bearing
/// (`seoul_roof_ribs_cross.py:47`).
pub const CROSS_REACH_PITCHES: u32 = 12;
/// The diamond angle's least sine in rib widths over a pitch: neighbouring cross pieces stand this many rib widths
/// apart square to their bearing (`seoul_roof_ribs_cross.py:48`).
pub const CROSS_CLEAR_WIDTHS: u32 = 2;

/// A rib's owner number is its family times this plus its index (`FAMILY_STRIDE`, `seoul_roof_ribs_layout.py:87`): a
/// lobe holds fewer cross pieces.
pub const FAMILY_STRIDE: u32 = 1000;

/// The datum rows of the constants above, for the drift test.
pub const DATUMS: &[PyDatum] = &[
    datum(CROSS_PY, "UNCROSSED_PITCHES", 44, UNCROSSED_PITCHES),
    datum(CROSS_PY, "CROSS_REACH_PITCHES", 47, CROSS_REACH_PITCHES),
    datum(CROSS_PY, "CROSS_CLEAR_WIDTHS", 48, CROSS_CLEAR_WIDTHS),
    datum(LAYOUT_PY, "FAMILY_STRIDE", 87, FAMILY_STRIDE),
];

const fn datum(file: &'static str, name: &'static str, line: usize, value: u32) -> PyDatum {
    PyDatum {
        name,
        file,
        line,
        item: None,
        value: PyValue::Int(value as i64),
    }
}

/// A bearing: a plan unit direction, or none.
pub type Bearing = Option<Vec2>;

/// A piece end: its plan point and its piece's plan direction.
pub type End = (Vec2, Vec2);

/// `_cross2`: the plan cross product.
#[must_use]
pub fn cross2(a: Vec2, b: Vec2) -> f64 {
    a.x * b.y - a.y * b.x
}

/// Each rib piece's two ends (`_ends`): its plan centre less and plus half its run, with its plan direction.
pub fn ends_of<'a>(pieces: impl IntoIterator<Item = &'a Shape>) -> Result<Vec<End>, RoofError> {
    let mut out = Vec::new();
    for p in pieces {
        let d = seoul_roofshell::plane::unit2(p.ex.plan(), "a cross piece's end")?;
        for sign in [-1.0, 1.0] {
            let reach = p.size[0] / 2.0;
            out.push((
                Vec2::new(p.c.x + sign * p.ex.x * reach, p.c.y + sign * p.ex.y * reach),
                d,
            ));
        }
    }
    Ok(out)
}

/// Along the line from `a` running `d`, the plan parameters where a piece end lies within `reach` of it, sorted, each
/// with that piece's direction (`crossings`).
#[must_use]
pub fn crossings(a: Vec2, d: Vec2, ends: &[End], reach: f64) -> Vec<(f64, Vec2)> {
    let mut out: Vec<(f64, Vec2)> = ends
        .iter()
        .filter_map(|&(p, e)| {
            let rel = p - a;
            (cross2(d, rel).abs() <= reach).then_some((rel.x * d.x + rel.y * d.y, e))
        })
        .collect();
    out.sort_by(|x, y| {
        x.0.total_cmp(&y.0)
            .then(x.1.x.total_cmp(&y.1.x))
            .then(x.1.y.total_cmp(&y.1.y))
    });
    out
}

/// The stretches of `extent` longer than `limit` between consecutive crossings (`points`), each with the bearing of
/// the nearest crossing before it, else after, crossing `along` with a sine at least `least` (`uncrossed`).
#[must_use]
pub fn uncrossed(
    extent: (f64, f64),
    points: &[(f64, Vec2)],
    limit: f64,
    along: Vec2,
    least: f64,
) -> Vec<(f64, f64, Bearing)> {
    let inside: Vec<(f64, Vec2)> = points
        .iter()
        .copied()
        .filter(|&(s, _)| extent.0 < s && s < extent.1)
        .collect();
    let mut marks = vec![extent.0];
    marks.extend(inside.iter().map(|&(s, _)| s));
    marks.push(extent.1);
    let steep = |d: &Vec2| cross2(along, *d).abs() >= least;
    let mut out = Vec::new();
    for (m, w) in marks.windows(2).enumerate() {
        let (a, b) = (w[0], w[1]);
        if b - a > limit {
            let before = inside[..m].iter().rev().map(|&(_, d)| d).find(steep);
            let after = inside[m..].iter().map(|&(_, d)| d).find(steep);
            out.push((a, b, before.or(after)));
        }
    }
    out
}

/// A rib's built runs as plan parameter ranges along its line from `a` running `d` (`runs`): its pieces' spans, those
/// within `reach` of each other (a station) joined.
#[must_use]
pub fn runs<'a>(a: Vec2, d: Vec2, pieces: impl IntoIterator<Item = &'a Shape>, reach: f64) -> Vec<(f64, f64)> {
    let mut spans: Vec<(f64, f64)> = pieces
        .into_iter()
        .map(|p| {
            let c = (p.c.x - a.x) * d.x + (p.c.y - a.y) * d.y;
            let half = (p.ex.x * d.x + p.ex.y * d.y).abs() * p.size[0] / 2.0;
            (c - half, c + half)
        })
        .collect();
    spans.sort_by(|x, y| x.0.total_cmp(&y.0).then(x.1.total_cmp(&y.1)));
    let mut out: Vec<(f64, f64)> = Vec::new();
    for (lo, hi) in spans {
        match out.last_mut() {
            Some(last) if lo - last.1 <= reach => {
                if hi > last.1 {
                    last.1 = hi;
                }
            }
            _ => out.push((lo, hi)),
        }
    }
    out
}

/// The direction of the piece end nearest `x` whose bearing crosses `along` with a sine at least `least`; failing
/// any, the steepest crossing's; none when there is no end (`_nearest`).
#[must_use]
pub fn nearest(ends: &[End], x: Vec2, along: Vec2, least: f64) -> Bearing {
    let mut best: Bearing = None;
    let mut near = f64::INFINITY;
    for &(p, d) in ends {
        let r = dist(p, x);
        if cross2(along, d).abs() >= least && r < near {
            (best, near) = (Some(d), r);
        }
    }
    if best.is_none() {
        let mut steep: Option<(f64, Vec2)> = None;
        for &(_, d) in ends {
            let s = cross2(along, d).abs();
            if steep.is_none_or(|(m, _)| s > m) {
                steep = Some((s, d));
            }
        }
        best = steep.map(|(_, d)| d);
    }
    best
}
