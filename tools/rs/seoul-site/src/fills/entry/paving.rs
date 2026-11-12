//! The entry plaza's paving (`entry`, `seoul_landscape_entry.py:23`): Stone tiles on the grid from the axis and the
//! boulevard's end with Paving bands, each row on a bed, ending at the drum; and the bollards across the boulevard's
//! end.

use geom::Vec2;
use poly::Rect;

use crate::consts::base::{D_ENTRY_BOLLARD, D_TILE_T};
use crate::consts::geom::MIN_PIECE;
use crate::facts::PieceRow;
use crate::facts::Surface;
use crate::fills::plaza::slab::{Rules, Slab, boulevard};
use crate::names::rows::family;
use crate::names::rows::finish as look;
use crate::pieces::kinds::BOLLARD;
use crate::primaries::view::SiteView;

/// The entry plaza's frame: where its paving starts (`x0`), the boulevard's edges and the drum's edge less a joint.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct EntryFrame {
    /// `x0`: the boulevard's end plus half a joint.
    pub x0: f64,
    /// The boulevard's outer sidewalk edges.
    pub y: [f64; 2],
    /// The root.
    pub c: Vec2,
    /// `rin`: the drum's radius plus a joint.
    pub rin: f64,
    /// The boulevard's sidewalk (`Site.walk_w`).
    pub walk_w: f64,
}

impl EntryFrame {
    /// The frame of the site.
    #[must_use]
    pub fn new(s: &SiteView, rules: &Rules) -> Self {
        Self {
            x0: s.facts.block.boulevard_end_x + rules.paving.joint / 2.0,
            y: boulevard(s),
            c: s.root,
            rin: s.drum_r + rules.paving.joint,
            walk_w: s.frame().walk_w,
        }
    }

    /// The drum's nearest x over `ya..yb` (`east`).
    #[must_use]
    pub fn east(&self, ya: f64, yb: f64) -> f64 {
        let dy = if ya <= self.c.y && self.c.y <= yb {
            0.0
        } else {
            (ya - self.c.y).abs().min((yb - self.c.y).abs())
        };
        self.c.x - (self.rin * self.rin - dy * dy).sqrt()
    }
}

/// Whether the grid line at `v` is a band: every `band_every`th line from `reference` (`line_w(v, ref) == BAND`).
#[must_use]
pub fn is_band(rules: &Rules, v: f64, reference: f64) -> bool {
    let k = ((v - reference) / rules.paving.grid).round_ties_even();
    k.rem_euclid(f64::from(rules.paving.band_every)) == 0.0
}

/// A grid line's width: a band's on a band line, else a joint's (`line_w`).
#[must_use]
pub fn line_w(rules: &Rules, v: f64, reference: f64) -> f64 {
    if is_band(rules, v, reference) {
        rules.paving.band
    } else {
        rules.paving.joint
    }
}

fn tile(rect: Rect, z: (f64, f64), finish: &'static str, surface: Option<Surface>, base: bool) -> Slab {
    Slab {
        rect,
        z0: z.0,
        z1: z.1,
        finish,
        family: family::ENTRY,
        flags: look::LOCKED,
        surface,
        base,
    }
}

fn whole(x: f64) -> i64 {
    // `int()` of a plan span over the grid: a small whole number, truncated toward zero as Python's.
    #[allow(clippy::cast_possible_truncation)]
    let n = x.trunc() as i64;
    n
}

/// `site.entry.paving`: the beds, slabs and bands from the boulevard's end to the drum (`entry`).
#[must_use]
pub fn paving(f: &EntryFrame, rules: &Rules) -> Vec<Slab> {
    let (x0, [y0, y1], cy) = (f.x0, f.y, f.c.y);
    let (g, j) = (rules.paving.grid, rules.paving.joint);
    let span = whole((y1 - y0) / g) + 1;
    let mut ys = vec![y0, y1];
    for k in -span..=span {
        #[allow(clippy::cast_precision_loss)]
        let y = cy + k as f64 * g;
        if y0 < y && y < y1 {
            ys.push(y);
        }
    }
    ys.sort_by(f64::total_cmp);
    ys.dedup();
    #[allow(clippy::cast_precision_loss)]
    let xs: Vec<f64> = (0..=whole((f.c.x - x0) / g)).map(|k| x0 + k as f64 * g).collect();
    let mut out = Vec::new();
    let last = ys.len() - 1;
    for jr in 0..last {
        let ya = ys[jr]
            + if jr > 0 {
                line_w(rules, ys[jr], cy) / 2.0
            } else {
                j / 2.0
            };
        let yb = ys[jr + 1]
            - if jr + 1 < last {
                line_w(rules, ys[jr + 1], cy) / 2.0
            } else {
                j / 2.0
            };
        let xe = f.east(ya, yb);
        let (ym, hy) = ((ya + yb) / 2.0, (yb - ya) / 2.0);
        #[allow(clippy::cast_precision_loss)]
        let step = rules.paving.set * (jr % 2) as f64;
        out.push(tile(
            Rect::new(Vec2::new((x0 + xe) / 2.0, ym), (xe - x0) / 2.0, hy, 0.0),
            (rules.paving.road_z, -D_TILE_T - step),
            look::F_BED,
            None,
            true,
        ));
        for i in 0..xs.len() {
            let xa = xs[i] + if i > 0 { line_w(rules, xs[i], x0) / 2.0 } else { 0.0 };
            let xb = if i + 1 < xs.len() {
                xs[i + 1] - line_w(rules, xs[i + 1], x0) / 2.0
            } else {
                xe
            }
            .min(xe);
            if xb - xa >= MIN_PIECE {
                let r = Rect::new(Vec2::new((xa + xb) / 2.0, ym), (xb - xa) / 2.0, hy, 0.0);
                out.push(tile(r, (-D_TILE_T, 0.0), look::F_SLAB, Some(Surface::Pave), false));
            }
            if i > 0 && is_band(rules, xs[i], x0) && xs[i] + rules.paving.band / 2.0 < xe {
                let r = Rect::new(Vec2::new(xs[i], ym), rules.paving.band / 2.0, hy, 0.0);
                out.push(tile(r, (-D_TILE_T, 0.0), look::F_BAND, Some(Surface::Pave), false));
            }
        }
    }
    for &y in &ys[1..last] {
        if is_band(rules, y, cy) {
            let xe = f.east(y - rules.paving.band / 2.0, y + rules.paving.band / 2.0);
            let r = Rect::new(
                Vec2::new((x0 + xe) / 2.0, y),
                (xe - x0) / 2.0,
                rules.paving.band / 2.0,
                0.0,
            );
            out.push(tile(r, (-D_TILE_T, 0.0), look::F_BAND, Some(Surface::Pave), false));
        }
    }
    out
}

/// The bollards across the boulevard's end, `entry_bollard` apart about the axis between its sidewalks (`entry`).
#[must_use]
pub fn bollards(f: &EntryFrame) -> Vec<PieceRow> {
    let n = whole((f.y[1] - f.y[0] - 2.0 * f.walk_w) / D_ENTRY_BOLLARD);
    (0..=n)
        .map(|k| {
            #[allow(clippy::cast_precision_loss)]
            let (k, n) = (k as f64, n as f64);
            PieceRow {
                kind: BOLLARD.to_owned(),
                at: [
                    f.x0 + D_ENTRY_BOLLARD / 2.0,
                    f.c.y + (k - n / 2.0) * D_ENTRY_BOLLARD,
                    0.0,
                ],
                yaw: 0.0,
                seed: 0,
            }
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fills::path::Paving;

    fn rules() -> Rules {
        let paving = Paving {
            joint: 0.1,
            grid: 8.0,
            band: 1.0,
            band_every: 2,
            road_z: -0.5,
            set: 0.02,
            tile_t: D_TILE_T,
            frame: 6.0,
            min_piece: MIN_PIECE,
        };
        Rules {
            paving,
            max_part: 2048.0,
            brass_w: 0.25,
        }
    }

    #[test]
    fn every_second_line_from_the_reference_is_a_band() {
        let r = rules();
        assert!(is_band(&r, 100.0, 100.0) && is_band(&r, 84.0, 100.0));
        assert!(!is_band(&r, 108.0, 100.0) && !is_band(&r, 92.0, 100.0));
        assert!((line_w(&r, 108.0, 100.0) - r.paving.joint).abs() < f64::EPSILON);
    }
}
