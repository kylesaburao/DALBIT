//! Bearing arcs indexed once (survey A's improvement over the Python's linear scans of the sectors and the window's
//! bridges): the arcs' ends, each grown by FAN_MARGIN (as `Fan` grows a chord's), cut [0, TURN) into cells, and each
//! cell keeps the arcs that may contain a bearing in it in their priority order. A query finds its cell by binary
//! search and then runs the Python's own predicate on those candidates in the Python's order, so it answers as the
//! linear scan does: an arc's predicate holds only inside its grown cover, which the cell's list includes whole.

use seoul_core::facts::shell::BearingIndex;

use crate::consts::FAN_MARGIN;
use crate::turn::{TURN, wrap};

/// An arc: its start bearing (any real) and its width (in [0, TURN)).
#[derive(Clone, Copy, Debug)]
pub struct Arc {
    /// The start.
    pub start: f64,
    /// The width.
    pub width: f64,
}

/// The arc's cover over [0, TURN] as one or two closed intervals.
fn cover(a: Arc) -> Vec<(f64, f64)> {
    let lo = wrap(a.start) - FAN_MARGIN;
    let hi = wrap(a.start) + a.width + FAN_MARGIN;
    let mut out = Vec::new();
    for shift in [-TURN, 0.0, TURN] {
        let (l, h) = ((lo + shift).max(0.0), (hi + shift).min(TURN));
        if l <= h {
            out.push((l, h));
        }
    }
    out
}

/// The index over arcs given in priority order.
#[must_use]
pub fn build(arcs: &[Arc]) -> BearingIndex {
    let covers: Vec<Vec<(f64, f64)>> = arcs.iter().map(|a| cover(*a)).collect();
    let mut breaks: Vec<f64> = vec![0.0, TURN];
    for c in &covers {
        for (l, h) in c {
            breaks.push(*l);
            breaks.push(*h);
        }
    }
    breaks.sort_by(f64::total_cmp);
    breaks.dedup();
    let cells = breaks
        .windows(2)
        .map(|w| {
            let (l, h) = (w[0], w[1]);
            covers
                .iter()
                .enumerate()
                .filter(|(_, c)| c.iter().any(|(cl, ch)| *cl <= l && h <= *ch))
                .filter_map(|(i, _)| u32::try_from(i).ok())
                .collect()
        })
        .collect();
    BearingIndex { breaks, cells }
}

/// The candidate arcs for a bearing (any real), in priority order: every arc containing it is among them.
#[must_use]
pub fn candidates(index: &BearingIndex, theta: f64) -> &[u32] {
    let q = wrap(theta);
    let at = index.breaks.partition_point(|b| *b <= q);
    let cell = at.saturating_sub(1).min(index.cells.len().saturating_sub(1));
    index.cells.get(cell).map_or(&[], Vec::as_slice)
}
