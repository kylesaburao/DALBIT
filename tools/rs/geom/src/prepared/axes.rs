//! The SAT pass on prepared solids: `crate::sat`'s axes in its order, spans from [`Prepared::span`], and the cross
//! products kept on the stack while there are at most [`INLINE_AXES`] of them.

use super::{INLINE_AXES, Prepared};
use crate::sat::Overlap;
use crate::solid::polyhedron::{AXIS_EPS, NORMAL_DOT};
use crate::vec::Vec3;

/// The cross-product axes met so far, each once up to sign ([`NORMAL_DOT`]), as `crate::sat` keeps them: the first
/// [`INLINE_AXES`] on the stack, any more in `spill`.
struct AxisSet {
    inline: [Vec3; INLINE_AXES],
    len: usize,
    spill: Vec<Vec3>,
}

impl AxisSet {
    fn new() -> Self {
        Self {
            inline: [Vec3::ZERO; INLINE_AXES],
            len: 0,
            spill: Vec::new(),
        }
    }

    /// Adds `d` unless an axis held is the same up to sign (`add_axis`'s test); whether it was added.
    fn add(&mut self, d: Vec3) -> bool {
        let held = self.inline.get(..self.len).unwrap_or(&[]);
        if !held.iter().chain(&self.spill).all(|a| d.dot(*a).abs() < NORMAL_DOT) {
            return false;
        }
        match self.inline.get_mut(self.len) {
            Some(slot) => {
                *slot = d;
                self.len += 1;
            }
            None => self.spill.push(d),
        }
        true
    }
}

/// The least overlap over the axes and the first axis giving it (pointed from a toward b), or `None` as soon as an
/// axis overlaps them by at most `tol`: `crate::sat`'s pass with its stop.
pub(super) fn least(a: &Prepared, b: &Prepared, tol: f64) -> Option<Overlap> {
    let mut best: Option<Overlap> = None;
    for &axis in a.face_axes().iter().chain(b.face_axes()) {
        if !step(a, b, axis, tol, &mut best) {
            return None;
        }
    }
    let mut crosses = AxisSet::new();
    for p in a.edge_directions() {
        for q in b.edge_directions() {
            let c = p.cross(*q);
            if c.length() > AXIS_EPS
                && let Ok(unit) = c.normalise()
                && crosses.add(unit)
                && !step(a, b, unit, tol, &mut best)
            {
                return None;
            }
        }
    }
    best
}

/// Tests one axis: false when it overlaps the pair by at most `tol`, else true with `best` lowered to it when deeper
/// than none before.
fn step(a: &Prepared, b: &Prepared, axis: Vec3, tol: f64, best: &mut Option<Overlap>) -> bool {
    let (sa, sb) = (a.span(axis), b.span(axis));
    let depth = sa.1.min(sb.1) - sa.0.max(sb.0);
    if depth <= tol {
        return false;
    }
    if best.is_none_or(|o| depth < o.depth) {
        let toward_b = sb.0 + sb.1 >= sa.0 + sa.1;
        *best = Some(Overlap {
            depth,
            axis: if toward_b { axis } else { -axis },
        });
    }
    true
}
