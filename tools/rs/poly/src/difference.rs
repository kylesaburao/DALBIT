//! A convex polygon minus convex polygons, as disjoint convex pieces.
//!
//! [`subtract_convex`] peels the subject by the cutter's sides in order: for each side, the part of what is left that
//! lies outside that side's line is a convex piece (a half-plane clip of a convex polygon), and the rest, inside it,
//! goes on to the next side; what is inside every side is the cut, and is dropped. The pieces are disjoint (each lies
//! outside one side and inside every earlier one) and their union is the subject less the cutter, exactly up to f64
//! rounding. [`subtract_all`] does this for each cutter over the pieces so far.
//!
//! Convex pieces, not general simple polygons, because that is all a cut needs: a panel is convex, a keep-out's
//! footprint is convex (a convex solid's section), and the difference of convex sets is a union of convex pieces, each
//! of which becomes a part or a hull directly. The price is fragmentation: a cutter with `k` sides can leave up to `k`
//! pieces (a 16-sided cylinder stand-in inside a panel, up to 16), never merged back.
//!
//! A subject the cutter doesn't overlap by more than [`AREA_EPS`] comes back whole and untouched, so a cutter that only
//! touches it, or whose sides' lines cross it while the cutter lies elsewhere, splits nothing. A peeled piece of at most
//! [`AREA_EPS`] is rounding along a side the subject shares with the cutter, not a region, and is left out; every
//! larger piece is kept, however small (the caller drops small pieces by its own rule and reports them).

use geom::Vec2;

use crate::convex::{clip_convex, clip_half, edges};
use crate::eps::{AREA_EPS, MIN_POLYGON_SIDES};
use crate::polygon::area;

/// Whether a clip result is a region: three or more corners and more than [`AREA_EPS`] of area.
fn is_region(poly: &[Vec2]) -> bool {
    poly.len() >= MIN_POLYGON_SIDES && area(poly) > AREA_EPS
}

/// The convex subject (counter-clockwise) less the convex cutter (either winding), as disjoint convex counter-clockwise
/// pieces in the cutter's side order (module doc); `[subject]` when they don't overlap, `[]` when the cutter covers it.
#[must_use]
pub fn subtract_convex(subject: &[Vec2], cutter: &[Vec2]) -> Vec<Vec<Vec2>> {
    if !is_region(&clip_convex(subject, cutter)) {
        return vec![subject.to_vec()];
    }
    let cutter = crate::polygon::ccw(cutter);
    let mut out = Vec::new();
    let mut rest = subject.to_vec();
    for e in edges(&cutter) {
        let outside = clip_half(&rest, -e.normal, -e.offset);
        if is_region(&outside) {
            out.push(outside);
        }
        rest = clip_half(&rest, e.normal, e.offset);
        if !is_region(&rest) {
            break;
        }
    }
    out
}

/// The convex subject less every cutter in turn, as disjoint convex counter-clockwise pieces: each cutter applied by
/// [`subtract_convex`] to each piece so far, in order.
#[must_use]
pub fn subtract_all(subject: &[Vec2], cutters: &[&[Vec2]]) -> Vec<Vec<Vec2>> {
    let mut pieces = vec![subject.to_vec()];
    for cutter in cutters {
        pieces = pieces.iter().flat_map(|p| subtract_convex(p, cutter)).collect();
        if pieces.is_empty() {
            break;
        }
    }
    pieces
}
