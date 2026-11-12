//! `studio/context/seoul_stadium_drum.py`'s facet constants and plane helpers that the towers' drum lines read (s2's
//! drum geometry), with its names. Archive metres and degrees.

use geom::pymath::radians;

use crate::consts::stadium::{GALLERIES, GLAZING_R, GLAZING_T, RING_FACETS, RING_PHASE, outer_apothem};

/// Degrees in a turn (`FULL_TURN`).
/// Python: `seoul_stadium_drum.py:185`.
pub const FULL_TURN: f64 = 360.0;
/// The halving of a facet and of the glazing's thickness.
const HALF: f64 = 2.0;
/// The arch's first gallery (`ARCH_FROM = dims.GALLERIES[2][0]`, GalleryC): the arch springs from its joint.
/// Python: `seoul_stadium_drum.py:122`.
pub const ARCH_FROM: &str = GALLERIES[2].key;
/// The arch's second gallery (`ARCH_TO = dims.GALLERIES[1][0]`, GalleryB).
/// Python: `seoul_stadium_drum.py:123`.
pub const ARCH_TO: &str = GALLERIES[1].key;

/// `FACET_DEG = 360.0 / dims.RING_FACETS`.
#[must_use]
pub fn facet_deg() -> f64 {
    // RING_FACETS is a small count, so the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let facets = RING_FACETS as f64;
    FULL_TURN / facets
}

/// `HALF_FACET = math.radians(FACET_DEG / 2)`, radians.
#[must_use]
pub fn half_facet() -> f64 {
    radians(facet_deg() / HALF)
}

/// `R_OUT = dims.GLAZING_R + dims.GLAZING_T / 2`: the glazing's outer face (a vertex radius).
#[must_use]
pub fn r_out() -> f64 {
    GLAZING_R + GLAZING_T / HALF
}

/// `PLINTH_APOTHEM = dims.outer_apothem()`: the plinth's outer face.
#[must_use]
pub fn plinth_apothem() -> f64 {
    outer_apothem()
}

/// `theta(k)`: facet k's first bay line, `dims.RING_PHASE + k * FACET_DEG`.
#[must_use]
pub fn theta(k: usize) -> f64 {
    // k is a facet index under RING_FACETS, so the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let k = k as f64;
    RING_PHASE + k * facet_deg()
}

/// `polar(r, deg)`: `(r cos a, r sin a)` with `a = math.radians(deg)`.
#[must_use]
pub fn polar(r: f64, deg: f64) -> (f64, f64) {
    let a = radians(deg);
    (r * a.cos(), r * a.sin())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn python_values() {
        // python3 -I -c 'import math; print(repr(math.radians(3.0 / 2)), repr(74.6 + 0.42 / 2))'
        assert_eq!(facet_deg(), 3.0);
        assert_eq!(half_facet(), 0.026_179_938_779_914_945);
        assert_eq!(r_out(), 74.809_999_999_999_99);
        assert_eq!(theta(2), 6.0);
        assert_eq!(ARCH_FROM, "GalleryC");
        assert_eq!(ARCH_TO, "GalleryB");
    }
}
