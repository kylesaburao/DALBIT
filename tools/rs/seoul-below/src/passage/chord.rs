//! `seoul_below_corridor.Chord` with its ends (`chords()`), `span`, `_cuts`, `Run.pieces` and `Run.seg`, and the slot
//! search `_blocked` and `_nearest_free` (`seoul_below_corridor.py:96` to 175 and 349 to 387,
//! `seoul_below_corridor_base.py:203` to 216), for a straight corridor: an end is a wall or open. A mitred end (an
//! arc's chords) isn't ported: [`Chord::new`] refuses a corridor whose end another chord meets with no opening.

use geom::pymath::{degrees, hypot};

use crate::error::{Result, rule};
use crate::passage::dims::Dims;
use crate::passage::names::Names;
use crate::passage::record::{Corridor, Opening, Wall};
use crate::passage::values::{END_MARGIN, FIRE_STEP, JOIN_TOL, OPENING_MARGIN};

/// An end's state (`END_OPEN`, `END_WALL`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum End {
    /// An opening at least the clear width: the corridor stops on the face of what it meets.
    Open,
    /// An end wall, with its opening (if any) centred on the axis.
    Wall,
}

/// A corridor record in its frame: origin a, u along a to b, v to the left (heights absolute).
#[derive(Clone, Debug)]
pub struct Chord {
    /// The record.
    pub rec: Corridor,
    /// Its length.
    pub l: f64,
    /// Its direction.
    pub d: (f64, f64),
    /// Its yaw, degrees.
    pub yaw: f64,
    /// Its clear width.
    pub w: f64,
    /// Its floor.
    pub z: f64,
    /// Its floor to lining.
    pub h: f64,
    /// Its ends A and B.
    pub end: [End; 2],
    /// The opening at each end.
    pub end_opening: [Option<Opening>; 2],
}

impl Chord {
    /// `Chord(rec)` with its ends classified (`chords()`); an error for a zero length, two openings at an end or a
    /// mitred end.
    pub fn new(rec: &Corridor, names: &Names) -> Result<Self> {
        let l = hypot(rec.b.0 - rec.a.0, rec.b.1 - rec.a.1);
        if l <= 0.0 {
            return Err(rule(format!("corridor {} has a zero length", rec.name)));
        }
        let d = ((rec.b.0 - rec.a.0) / l, (rec.b.1 - rec.a.1) / l);
        let mut end = [End::Wall; 2];
        let mut end_opening = [None, None];
        for (i, side) in [Wall::A, Wall::B].into_iter().enumerate() {
            let ops: Vec<&Opening> = rec.side_openings(side).collect();
            match ops.as_slice() {
                [] => {}
                [o] => {
                    end[i] = if o.width >= rec.width - JOIN_TOL {
                        End::Open
                    } else {
                        End::Wall
                    };
                    end_opening[i] = Some((*o).clone());
                }
                _ => {
                    return Err(rule(format!(
                        "{} has {} openings at end {}",
                        rec.name,
                        ops.len(),
                        side.name()
                    )));
                }
            }
        }
        if let Some(other) = names.joined(&rec.name).into_iter().flatten().next() {
            return Err(rule(format!(
                "{} meets {other} mitred; an arc's chords aren't ported",
                rec.name
            )));
        }
        Ok(Self {
            rec: rec.clone(),
            l,
            d,
            yaw: degrees(d.1.atan2(d.0)),
            w: rec.width,
            z: rec.z,
            h: rec.h,
            end,
            end_opening,
        })
    }

    /// The openings in a side wall.
    pub fn side_openings(&self, side: Wall) -> impl Iterator<Item = &Opening> {
        self.rec.side_openings(side)
    }

    /// `span(ch, v_lo, v_hi, inner, d)`: a layer's u range, inside an end wall when `inner`, else the record's ends.
    #[must_use]
    pub fn span(&self, inner: bool, d: &Dims) -> (f64, f64) {
        let lo = if inner && self.end[0] == End::Wall { d.t } else { 0.0 };
        let hi = if inner && self.end[1] == End::Wall {
            self.l - d.t
        } else {
            self.l
        };
        (lo, hi)
    }
}

/// `_blocked(ch, side, margin)`: each opening's span in a side wall, widened by margin.
#[must_use]
pub fn blocked(ch: &Chord, side: Wall, margin: f64) -> Vec<(f64, f64)> {
    ch.side_openings(side)
        .map(|o| (o.s - o.width / 2.0 - margin, o.s + o.width / 2.0 + margin))
        .collect()
}

/// `_nearest_free(target, blocked, lo, hi, half)`: the point nearest target, in FIRE_STEP steps, within lo..hi whose
/// span target +/- half misses every blocked interval.
#[must_use]
pub fn nearest_free(target: f64, blocked: &[(f64, f64)], (lo, hi): (f64, f64), half: f64) -> Option<f64> {
    let steps = ((hi - lo) / FIRE_STEP).trunc() + 2.0;
    let mut i = 0.0;
    while i < steps {
        for x in [target + i * FIRE_STEP, target - i * FIRE_STEP] {
            if lo + half <= x && x <= hi - half && blocked.iter().all(|&(b0, b1)| x + half <= b0 || x - half >= b1) {
                return Some(x);
            }
        }
        i += 1.0;
    }
    None
}

/// `_cuts(ch, d)`: the segment boundaries along u, about `segment_len` apart, each moved off any opening and clear of
/// the ends; the warnings for a cut with no free place.
#[must_use]
pub fn cuts(ch: &Chord, d: &Dims) -> (Vec<f64>, Vec<String>) {
    let n = (ch.l / d.segment_len).ceil().max(1.0);
    let mut stop = blocked(ch, Wall::L, OPENING_MARGIN);
    stop.extend(blocked(ch, Wall::R, OPENING_MARGIN));
    let (lo, hi) = (d.t + END_MARGIN + ch.w, ch.l - d.t - END_MARGIN - ch.w);
    let mut out = vec![0.0];
    let mut warnings = Vec::new();
    let mut k = 1.0;
    while k < n {
        match nearest_free(k * ch.l / n, &stop, (lo, hi), 0.0) {
            Some(x) => out.push(x),
            None => warnings.push(format!(
                "{}: no free cut near u {:.1}; one longer model there",
                ch.rec.name,
                k * ch.l / n
            )),
        }
        k += 1.0;
    }
    out.sort_by(f64::total_cmp);
    out.dedup();
    let mut kept: Vec<f64> = Vec::with_capacity(out.len() + 1);
    for (k, &c) in out.iter().enumerate() {
        if k == 0 || c - out[k - 1] > JOIN_TOL {
            kept.push(c);
        }
    }
    kept.push(ch.l);
    (kept, warnings)
}

/// `Run.pieces(lo, hi)`: (u0, u1, segment) pieces of lo..hi cut at the segment boundaries `cuts`.
#[must_use]
pub fn pieces(cuts: &[f64], lo: f64, hi: f64) -> Vec<(f64, f64, usize)> {
    let last = cuts.len().saturating_sub(2);
    let mut out = Vec::new();
    for k in 0..cuts.len().saturating_sub(1) {
        let u0 = if k == 0 { lo } else { lo.max(cuts[k]) };
        let u1 = if k == last { hi } else { hi.min(cuts[k + 1]) };
        if u1 - u0 > JOIN_TOL {
            out.push((u0, u1, k));
        }
    }
    out
}

/// `Run.seg(u)`: the segment holding u.
#[must_use]
pub fn seg(cuts: &[f64], u: f64) -> usize {
    let n = cuts.len().saturating_sub(1);
    (0..n.saturating_sub(1))
        .find(|&k| u <= cuts[k + 1])
        .unwrap_or(n.saturating_sub(1))
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used, clippy::expect_used)]

    use super::{nearest_free, pieces, seg};

    #[test]
    fn pieces_and_segments_follow_the_cuts() {
        let cuts = [0.0, 50.0, 100.0];
        assert_eq!(pieces(&cuts, 1.0, 99.0), [(1.0, 50.0, 0), (50.0, 99.0, 1)]);
        assert_eq!((seg(&cuts, 50.0), seg(&cuts, 50.5)), (0, 1));
        assert_eq!(pieces(&[0.0, 10.0], 0.0, 10.0), [(0.0, 10.0, 0)]);
    }

    #[test]
    fn the_slot_search_steps_off_a_blocked_span() {
        assert_eq!(nearest_free(5.0, &[(4.0, 6.0)], (0.0, 20.0), 0.5), Some(6.5));
        assert_eq!(nearest_free(5.0, &[(0.0, 20.0)], (0.0, 20.0), 0.5), None);
    }
}
