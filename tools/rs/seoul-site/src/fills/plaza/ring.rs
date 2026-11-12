//! The ring's geometry (`seoul_landscape.py:94-135`): its chord pieces ([`ring_pieces`]), its grid lines from the kerb in
//! ([`ring_lines`]) and the cut a ring piece takes against the towers, the entry band, the ramp, the columns and
//! Below's shafts and the heads ([`ring_cut`]).

use std::f64::consts::PI;

use geom::pymath::degrees;
use poly::Rect;
use poly::fit::{carve_all, clip_all, cut_round};

use crate::consts::base::{D_KERB, D_PLAZA_R};
use crate::consts::geom::MIN_PIECE;
use crate::consts::landscape::RING_MIN_PIECES;
use crate::fills::cut::tower_cut;
use crate::fills::plaza::slab::{Rules, polys};
use crate::primaries::view::SiteView;

/// One chord piece: its rect, its angle about the root (radians) and its index round the ring.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct RingPiece {
    /// The rect.
    pub rect: Rect,
    /// The angle.
    pub ang: f64,
    /// The index.
    pub i: usize,
}

/// Chord boxes round the ring `r0..r1`, each at most `arc` long, a joint on the arrival axis (`ring_pieces`): sized to
/// the inner chord less `gap` (none overlap), or with `outer` to the outer chord (neighbours overlap; an even count).
#[must_use]
pub fn ring_pieces(s: &SiteView, r0: f64, r1: f64, arc: f64, gap: f64, outer: bool) -> Vec<RingPiece> {
    let n = ring_count(r1, arc);
    #[allow(clippy::cast_precision_loss)]
    let da = 2.0 * PI / n as f64;
    let w = 2.0 * (if outer { r1 } else { r0 }) * (da / 2.0).sin() - (if outer { 0.0 } else { gap });
    (0..n)
        .map(|i| {
            #[allow(clippy::cast_precision_loss)]
            let ang = PI + (i as f64 + 0.5) * da;
            let c = s.at(ang, (r0 + r1) / 2.0);
            RingPiece {
                rect: Rect::new(c, (r1 - r0) / 2.0, w / 2.0, degrees(ang)),
                ang,
                i,
            }
        })
        .collect()
}

/// A ring's piece count: at least [`RING_MIN_PIECES`] and the pieces `arc` long round `r1`, made even.
fn ring_count(r1: f64, arc: f64) -> usize {
    let n = chords(r1, arc).max(RING_MIN_PIECES);
    n + n % 2
}

/// `math.ceil(2 * math.pi * r / arc)`: the chords at most `arc` long round `r`.
#[must_use]
pub fn chords(r: f64, arc: f64) -> usize {
    let n = (2.0 * PI * r / arc).ceil();
    // A ring's count is a small positive whole number.
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let n = n.max(0.0) as usize;
    n
}

/// A polar ring's sag: how far its outer chords fall inside `r1` with `n` of them (`r1 * (1 / cos(pi / n) - 1)`).
#[must_use]
pub fn sag(r1: f64, n: usize) -> f64 {
    #[allow(clippy::cast_precision_loss)]
    let n = n as f64;
    r1 * (1.0 / (PI / n).cos() - 1.0)
}

/// The ring's grid lines `(radius, is_band)` from the drum out (`ring_lines`): the grid in from the kerb, every
/// `band_every`th a band.
#[must_use]
pub fn ring_lines(s: &SiteView, rules: &Rules) -> Vec<(f64, bool)> {
    let mut out = Vec::new();
    let mut rr = D_PLAZA_R - D_KERB;
    let mut k: u32 = 0;
    while rr > s.drum_r {
        out.push((rr, k.is_multiple_of(rules.paving.band_every) && k > 0));
        rr -= rules.paving.grid;
        k += 1;
    }
    out.reverse();
    out
}

/// A ring piece cut clear of the towers' footprints (by a joint, [`tower_cut`]), the entry band and the ramp, and
/// carved round the columns and cut round the shafts and heads, each by `slab_grow` (`ring_cut`; there are no
/// galleries).
#[must_use]
pub fn ring_cut(s: &SiteView, rules: &Rules, rect: &Rect, slab_grow: f64) -> Vec<Rect> {
    let parts = polys(&s.solid_parts);
    let mut long = vec![s.entry_band.as_slice()];
    long.extend(polys(&s.long_blocks));
    let columns = polys(&s.columns);
    let small = polys(&s.small_blocks);
    let mut out = Vec::new();
    for q in tower_cut(Some(rect), &parts, rules.paving.joint) {
        if let Some(q) = clip_all(&q, &long, slab_grow, MIN_PIECE) {
            out.extend(cut_round(
                &carve_all(&[q], &columns, slab_grow, MIN_PIECE),
                &small,
                slab_grow,
                MIN_PIECE,
            ));
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_ring_holds_an_even_count_of_at_least_four_pieces() {
        assert_eq!(ring_count(1.0, 100.0), RING_MIN_PIECES);
        assert_eq!(chords(10.0, 8.0), 8);
        assert_eq!(ring_count(10.0, 8.0), 8);
        assert_eq!(chords(11.0, 8.0), 9);
        assert_eq!(ring_count(11.0, 8.0), 10);
        assert!(sag(100.0, 4) > sag(100.0, 40) && sag(100.0, 40) > 0.0);
    }
}
