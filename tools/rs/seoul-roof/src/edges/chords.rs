//! The tower edge's chords (`seoul_roof_edges.chords` and its helpers): the chain without its collinear points, each
//! run of short chords (a rounded corner's slivers) between two chords at least `TOWER_CHORD_MIN` long, or the chain's
//! end chords, replaced by the long chords' crossing (or a chamfer `TOWER_CHORD_MIN` long), so no edge member is a
//! sliver. Design rule A5: a deterministic rule, kept.

use geom::Vec2;
use geom::pymath::dist;

use crate::edges::consts::{FIT_TOL, TOWER_CHORD_MIN, TOWER_CHORD_SHIFT};
use crate::edges::error::{EdgesError, Result};
use crate::edges::vecs::{angle, flat, unit2};

/// `_merged`: the chain without the points that lie on the line of their kept neighbours (within `FIT_TOL`).
fn merged(chain: &[Vec2]) -> Result<Vec<Vec2>> {
    let (Some(&head), Some(&tail)) = (chain.first(), chain.last()) else {
        return Err(EdgesError::ZeroLength("a tower edge"));
    };
    let mut out = vec![head];
    for j in 1..chain.len().saturating_sub(1) {
        let (a, b, c) = (out[out.len() - 1], chain[j], chain[j + 1]);
        let e = unit2(c - a, "a tower edge's chord")?;
        if ((b.x - a.x) * e.y - (b.y - a.y) * e.x).abs() > FIT_TOL {
            out.push(b);
        }
    }
    out.push(tail);
    Ok(out)
}

/// `_seg_dist`: a point's distance from a segment.
#[must_use]
pub fn seg_dist(p: Vec2, a: Vec2, b: Vec2) -> f64 {
    let d = b - a;
    let t = (((p.x - a.x) * d.x + (p.y - a.y) * d.y) / (d.x * d.x + d.y * d.y)).clamp(0.0, 1.0);
    dist(p, Vec2::new(a.x + d.x * t, a.y + d.y * t))
}

/// `_meet`: where the line through p along da meets the line through q along db: how far along each from its point,
/// or `None` for parallel lines.
fn meet(p: Vec2, da: Vec2, q: Vec2, db: Vec2) -> Option<(f64, f64)> {
    let den = da.x * db.y - da.y * db.x;
    if den.abs() < seoul_roofshell::consts::EPS {
        return None;
    }
    let w = q - p;
    Some(((w.x * db.y - w.y * db.x) / den, (w.x * da.y - w.y * da.x) / den))
}

/// `_corner`: the vertices replacing `pts[s..=e]`. A run turning right keeps both chords' lines, meeting at their
/// crossing when it lies within `TOWER_CHORD_SHIFT` of the chain, else a chamfer `TOWER_CHORD_MIN` long joins them;
/// a run turning left, or between parallel lines, is the chord from `pts[s]` to `pts[e]`.
fn corner(pts: &[Vec2], s: usize, e: usize) -> Result<Vec<Vec2>> {
    let (p, q) = (pts[s], pts[e]);
    let da = unit2(p - pts[s - 1], "a tower edge's chord")?;
    let db = unit2(pts[e + 1] - q, "a tower edge's chord")?;
    let turn = da.x * db.y - da.y * db.x;
    let hit = meet(p, da, q, db);
    let Some((ha, _)) = hit.filter(|&(ha, hb)| turn < 0.0 && ha >= 0.0 && hb <= 0.0) else {
        return Ok(vec![p, q]);
    };
    let x = Vec2::new(p.x + da.x * ha, p.y + da.y * ha);
    let near = pts[s..=e]
        .windows(2)
        .map(|w| seg_dist(x, w[0], w[1]))
        .fold(f64::INFINITY, f64::min);
    if near <= TOWER_CHORD_SHIFT {
        return Ok(vec![x]);
    }
    let reach = TOWER_CHORD_MIN / (2.0 * (angle(flat(da, 0.0), flat(db, 0.0)) / 2.0).cos());
    Ok(vec![
        Vec2::new(x.x - da.x * reach, x.y - da.y * reach),
        Vec2::new(x.x + db.x * reach, x.y + db.y * reach),
    ])
}

/// `_shift`: the most either polyline's vertices lie off the other.
fn shift(old: &[Vec2], new: &[Vec2]) -> f64 {
    let off = |pts: &[Vec2], line: &[Vec2]| {
        pts.iter()
            .map(|&v| {
                line.windows(2)
                    .map(|w| seg_dist(v, w[0], w[1]))
                    .fold(f64::INFINITY, f64::min)
            })
            .fold(f64::NEG_INFINITY, f64::max)
    };
    off(old, new).max(off(new, old))
}

/// `chords(chain)`: the tower edge's chords (module doc). Both ends of the chain stay; an error when a chord comes out
/// shorter than `TOWER_CHORD_MIN` (an end chord: than it was) or the line moves more than `TOWER_CHORD_SHIFT`.
pub fn chords(chain: &[Vec2]) -> Result<Vec<Vec2>> {
    let pts = merged(chain)?;
    let n = pts.len() - 1;
    let anchor: Vec<bool> = (0..n)
        .map(|j| j == 0 || j + 1 == n || dist(pts[j], pts[j + 1]) >= TOWER_CHORD_MIN)
        .collect();
    let mut out = vec![pts[0]];
    let mut j = 0;
    while j < n {
        if anchor[j] {
            out.push(pts[j + 1]);
            j += 1;
            continue;
        }
        let mut e = j;
        while !anchor[e] {
            e += 1;
        }
        out.pop();
        out.extend(corner(&pts, j, e)?);
        out.push(pts[e + 1]);
        j = e + 1;
    }
    let lengths: Vec<f64> = out.windows(2).map(|w| dist(w[0], w[1])).collect();
    let last = lengths.len().saturating_sub(1);
    let least = |k: usize| {
        if k == 0 {
            TOWER_CHORD_MIN.min(dist(pts[0], pts[1]))
        } else if k == last {
            TOWER_CHORD_MIN.min(dist(pts[n - 1], pts[n]))
        } else {
            TOWER_CHORD_MIN
        }
    };
    let short: Vec<String> = lengths
        .iter()
        .enumerate()
        .filter(|&(k, &l)| l < least(k) - FIT_TOL)
        .map(|(_, l)| format!("{l:.3}"))
        .collect();
    let moved = shift(&pts, &out);
    if !short.is_empty() || moved > TOWER_CHORD_SHIFT {
        return Err(EdgesError::Chords(format!(
            "at ({}, {}) come out {short:?} long and move its line {moved:.3} studs (at least {TOWER_CHORD_MIN}, \
             at most {TOWER_CHORD_SHIFT})",
            out[0].x, out[0].y
        )));
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn collinear_points_merge_and_a_rounded_corner_meets_at_its_crossing() {
        // A right turn (clockwise) rounded by two short slivers: the long chords' lines meet within the shift.
        let chain = [
            Vec2::new(0.0, 0.0),
            Vec2::new(5.0, 0.0),
            Vec2::new(10.0, 0.0),
            Vec2::new(10.3, -0.1),
            Vec2::new(10.4, -0.4),
            Vec2::new(10.4, -10.0),
        ];
        let got = chords(&chain).unwrap();
        assert_eq!(got.len(), 3);
        assert!((got[1].x - 10.4).abs() < 1e-9 && got[1].y.abs() < 1e-9);
    }
}
