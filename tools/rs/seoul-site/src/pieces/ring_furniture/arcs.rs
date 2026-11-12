//! The ring's free arcs (`seoul_landscape.py:251`, `blocked`; `:272`, `free_arcs`): the angles round the ring's
//! radius that its trees keep off (each exit with its bollards, each portal column with its collar and a crown's
//! reach, the entry band), and the free arcs between them.

use std::f64::consts::PI;

use geom::Vec2;
use geom::pymath::{hypot, py_mod};
use poly::polygon::vertex_mean;

/// An angle a ring keeps off: its middle and half width, radians.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Block {
    /// The middle, radians about the root.
    pub angle: f64,
    /// The half width, radians.
    pub half: f64,
}

/// What the ring's blocks read.
#[derive(Clone, Copy, Debug)]
pub struct BlockInputs<'a> {
    /// The root.
    pub root: Vec2,
    /// The ring's radius.
    pub rad: f64,
    /// A tree's crown (`STREET["tree"]["crown"]`).
    pub crown: f64,
    /// A grate's width (`STREET["grate"]["w"]`).
    pub grate_w: f64,
    /// An exit's bollards' offset (`D["bollard_off"]`).
    pub bollard_off: f64,
    /// A column's collar (`D["collar"]`).
    pub collar: f64,
    /// Each exit's angle about the root and its route's width, in the archive's order.
    pub exits: &'a [(f64, f64)],
    /// The portal columns' outlines.
    pub columns: &'a [Vec<Vec2>],
    /// The boulevard's outer sidewalk edges (y0, y1).
    pub boulevard: (f64, f64),
}

/// The half angle a reach takes at radius `rad`.
fn half_angle(reach: f64, rad: f64) -> f64 {
    (reach / rad).min(1.0).asin()
}

/// The angles the ring at `i.rad` keeps off, in the Python's order: the exits, the columns, the entry band (west); an
/// error for a column with no corners.
pub fn blocked(i: &BlockInputs<'_>) -> Result<Vec<Block>, poly::PolyError> {
    let mut out = Vec::new();
    for &(angle, width) in i.exits {
        let half = width / 2.0 + i.bollard_off + i.grate_w;
        out.push(Block {
            angle,
            half: half_angle(half, i.rad),
        });
    }
    for poly in i.columns {
        let c = vertex_mean(poly)?;
        let far = poly
            .iter()
            .map(|p| hypot(p.x - c.x, p.y - c.y))
            .fold(f64::NEG_INFINITY, f64::max);
        out.push(Block {
            angle: (c.y - i.root.y).atan2(c.x - i.root.x),
            half: half_angle(far + i.crown + i.collar, i.rad),
        });
    }
    let (y0, y1) = i.boulevard;
    out.push(Block {
        angle: PI,
        half: half_angle((i.root.y - y0).max(y1 - i.root.y) + i.crown, i.rad),
    });
    Ok(out)
}

/// The free (start, length) arcs, radians, between `blocks`.
#[must_use]
pub fn free_arcs(blocks: &[Block]) -> Vec<(f64, f64)> {
    let turn = 2.0 * PI;
    let mut ivs: Vec<(f64, f64)> = blocks
        .iter()
        .map(|b| (py_mod(b.angle - b.half, turn), 2.0 * b.half))
        .collect();
    ivs.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.total_cmp(&b.1)));
    let mut merged: Vec<(f64, f64)> = Vec::new();
    for (a, ln) in ivs {
        match merged.last_mut() {
            Some(last) if a <= last.0 + last.1 => last.1 = last.1.max(a + ln - last.0),
            _ => merged.push((a, ln)),
        }
    }
    let mut out = Vec::new();
    for (i, &(a, ln)) in merged.iter().enumerate() {
        let last = i + 1 == merged.len();
        let nxt = merged[(i + 1) % merged.len()].0 + if last { turn } else { 0.0 };
        if nxt > a + ln {
            out.push((a + ln, nxt - a - ln));
        }
    }
    out
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;

    #[test]
    fn free_arcs_lie_between_merged_blocks_round_the_turn() {
        let blocks = [
            Block { angle: 0.0, half: 0.1 },
            Block { angle: 0.15, half: 0.1 },
            Block { angle: PI, half: 0.2 },
        ];
        let arcs = free_arcs(&blocks);
        assert_eq!(arcs.len(), 2);
        let total: f64 = arcs.iter().map(|a| a.1).sum();
        assert!((total - (2.0 * PI - 0.35 - 0.4)).abs() < 1e-12);
        assert!((arcs[0].0 - 0.25).abs() < 1e-12);
    }

    #[test]
    fn the_entry_band_blocks_the_west() {
        let i = BlockInputs {
            root: Vec2::new(0.0, 0.0),
            rad: 100.0,
            crown: 5.0,
            grate_w: 1.0,
            bollard_off: 1.0,
            collar: 1.0,
            exits: &[],
            columns: &[],
            boulevard: (-20.0, 10.0),
        };
        let b = blocked(&i).unwrap();
        assert_eq!(b.len(), 1);
        assert!((b[0].half - 0.25_f64.asin()).abs() < 1e-15);
    }
}
