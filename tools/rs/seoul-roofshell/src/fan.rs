//! `seoul_roof_geom.Fan`: a tower edge chain's chords by bearing about the root, so a ray tries only the chords it can
//! meet (a binary search over the chords' offsets).

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::shell::ChainFan;

use crate::consts::{FAN_MARGIN, FAN_MAX_REACH, FAN_MIN_R};
use crate::turn::{TURN, ccw_from};

/// The chain's fan (`Fan.__init__`).
#[must_use]
pub fn fan(root: Vec2, chain: &[Vec2]) -> ChainFan {
    let count = chain.len().saturating_sub(1);
    let unsteady = |a0| ChainFan {
        count,
        steady: false,
        a0,
        lo: Vec::new(),
        hi: Vec::new(),
    };
    if count == 0 {
        return unsteady(0.0);
    }
    let rs: Vec<f64> = chain.iter().map(|p| dist(root, *p)).collect();
    if rs.iter().copied().fold(f64::INFINITY, f64::min) < FAN_MIN_R {
        return unsteady(0.0);
    }
    let bearing = |p: Vec2| (p.y - root.y).atan2(p.x - root.x);
    let a0 = bearing(chain[0]);
    let mut offs: Vec<f64> = chain.iter().map(|p| ccw_from(a0, bearing(*p))).collect();
    offs[0] = 0.0;
    for j in 0..count {
        let step = offs[j + 1] - offs[j];
        if !(0.0..std::f64::consts::PI).contains(&step)
            || dist(chain[j], chain[j + 1]) > FAN_MAX_REACH * rs[j].min(rs[j + 1])
        {
            return unsteady(a0);
        }
    }
    if offs[count] >= TURN - 2.0 * FAN_MARGIN {
        return unsteady(a0);
    }
    ChainFan {
        count,
        steady: true,
        a0,
        lo: (0..count).map(|j| offs[j] - FAN_MARGIN).collect(),
        hi: (0..count).map(|j| offs[j + 1] + FAN_MARGIN).collect(),
    }
}

/// `Fan.candidates(theta)`: the chords a ray at bearing theta can meet, in chain order.
#[must_use]
pub fn candidates(f: &ChainFan, theta: f64) -> Vec<usize> {
    if !f.steady {
        return (0..f.count).collect();
    }
    let q = ccw_from(f.a0, theta);
    let mut out = Vec::new();
    if q > TURN - 2.0 * FAN_MARGIN {
        span(f, q - TURN, &mut out);
    }
    span(f, q, &mut out);
    out
}

/// `Fan._span(q)`: the chords from the first whose `hi` reaches q while their `lo` stays at or under it.
fn span(f: &ChainFan, q: f64, out: &mut Vec<usize>) {
    let mut j = f.hi.partition_point(|h| *h < q);
    while j < f.count && f.lo[j] <= q {
        out.push(j);
        j += 1;
    }
}
