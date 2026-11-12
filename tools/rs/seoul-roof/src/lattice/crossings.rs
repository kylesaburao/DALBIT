//! A lobe's crossings: every crossing of a first family rib's line with a second family one ([`crossings`],
//! `seoul_roof_lattice.crossings`), and the ones a node stands at ([`kept_crossings`], `Builder.lobe`'s kept list in
//! `seoul_roof_ribs_layout.py:904-912`): a crossing inside both ribs' runs, numbered from 1 in the Python's order (the
//! NODE numbers), the rest counted (`N_SKIPPED`).

use geom::Vec2;
use geom::pymath::dist;
use seoul_roofshell::consts::EPS;
use seoul_roofshell::plane::ray_hit;
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::lattice::lines::{Line, LobeLines};
use crate::names::rows::family::{FIRST, SECOND};

/// A crossing of two ribs' lines (`Node`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Crossing {
    /// The first family rib's place in its family's lines (from 0).
    pub first: usize,
    /// The second family rib's.
    pub second: usize,
    /// Where they cross (plan).
    pub xy: Vec2,
}

/// `segments_cross(a, b, c, d)` (`seoul_roof_geom.py:197`): where segment ab crosses segment cd inside both (not
/// within EPS of an end), else `None`.
#[must_use]
pub fn segments_cross(a: Vec2, b: Vec2, c: Vec2, d: Vec2) -> Option<Vec2> {
    let (t, u) = ray_hit(a, b - a, c, d)?;
    let inside = |s: f64| EPS < s && s < 1.0 - EPS;
    (inside(t) && inside(u)).then(|| Vec2::new(a.x + t * (b.x - a.x), a.y + t * (b.y - a.y)))
}

/// `crossings(lobe, first, second)`: every pair of a first and a second family line that cross, first by first then
/// by second.
#[must_use]
pub fn crossings(first: &[Line], second: &[Line]) -> Vec<Crossing> {
    let mut out = Vec::new();
    for (ia, la) in first.iter().enumerate() {
        for (ib, lb) in second.iter().enumerate() {
            if let Some(xy) = segments_cross(la.a, la.b, lb.a, lb.b) {
                out.push(Crossing {
                    first: ia,
                    second: ib,
                    xy,
                });
            }
        }
    }
    out
}

/// A rib's run along its line: its parameters (plan distance from the line's start `a`) between the faces it ends at
/// (`Builder.span`'s s0 and s1; the rib frames own it).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct RibSpan {
    /// Where the run starts.
    pub s0: f64,
    /// Where it ends.
    pub s1: f64,
}

/// A crossing a node stands at.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct KeptCrossing {
    /// The node's number in its lobe, from 1 (`NODE_ID`'s).
    pub number: usize,
    /// The crossing.
    pub at: Crossing,
    /// Its parameter along the first family rib.
    pub sa: f64,
    /// Its parameter along the second family rib.
    pub sb: f64,
}

/// A lobe's kept crossings (node `roof.crossings.l<k>`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KeptCrossings {
    /// The lobe.
    pub lobe: usize,
    /// The kept crossings by number.
    pub kept: Vec<KeptCrossing>,
    /// The crossings outside a rib's run (`N_SKIPPED`).
    pub skipped: u32,
}

/// The kept crossings of a lobe's lines given each rib's run, `spans[family][i]` the run of `lines.families[family][i]`:
/// a crossing is kept when it lies strictly inside both ribs' runs.
pub fn kept_crossings(lines: &LobeLines, spans: [&[RibSpan]; 2]) -> Result<KeptCrossings, RoofError> {
    let span = |family: u32, index: usize| -> Result<(RibSpan, Vec2), RoofError> {
        let f = family as usize;
        match (spans[f].get(index), lines.families[f].get(index)) {
            (Some(s), Some(l)) => Ok((*s, l.a)),
            _ => Err(RoofError::NoRun {
                lobe: lines.lobe,
                family,
                index,
            }),
        }
    };
    let mut kept = Vec::new();
    let mut skipped = 0;
    for c in &lines.crossings {
        let (a, a_start) = span(FIRST, c.first)?;
        let (b, b_start) = span(SECOND, c.second)?;
        let (sa, sb) = (dist(a_start, c.xy), dist(b_start, c.xy));
        if a.s0 < sa && sa < a.s1 && b.s0 < sb && sb < b.s1 {
            kept.push(KeptCrossing {
                number: kept.len() + 1,
                at: *c,
                sa,
                sb,
            });
        } else {
            skipped += 1;
        }
    }
    Ok(KeptCrossings {
        lobe: lines.lobe,
        kept,
        skipped,
    })
}
