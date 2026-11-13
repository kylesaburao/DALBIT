//! The grade pieces hold the hall (b5's finding: NEEDLE's drum-side west edge stood outside them): on every tower the
//! union of the pieces Site cuts to (`run::grade_parts`, the facts' `gradeParts`) holds the hall's floor's outline (the
//! facts' `hall.outline`, the ground level's), sampled along each of its edges, and the outer bound (`run::footprint`)
//! holds it too. Containment is worked here, independent of the code under test. Run with
//! `cargo test -p seoul-facades --test grade_hall`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use geom::Vec2;
use seoul_facades::game::ground::StudyChange;

use ground_support::towers;

/// The output lattice's half step: each outline is snapped to the lattice on its own, so a point on another's edge may
/// stand off it by a half step from each snap: a whole step.
const HALF_STEP: f64 = 5e-4;
/// A sample's step along an edge, studs.
const SAMPLE: f64 = 0.5;

/// Whether the convex `poly` (either winding) holds `q`, within `tol` of its edges.
fn within(poly: &[Vec2], q: Vec2, tol: f64) -> bool {
    let n = poly.len();
    let area: f64 = (0..n).map(|i| poly[i].cross(poly[(i + 1) % n])).sum();
    let sign = area.signum();
    (0..n).all(|i| {
        let (a, b) = (poly[i], poly[(i + 1) % n]);
        sign * (b - a).cross(q - a) / (b - a).length() >= -tol
    })
}

/// The points along the closed outline `poly`: its corners and every [`SAMPLE`] along each edge.
fn samples(poly: &[Vec2]) -> Vec<Vec2> {
    let n = poly.len();
    (0..n)
        .flat_map(|i| {
            let (a, b) = (poly[i], poly[(i + 1) % n]);
            let k = ((b - a).length() / SAMPLE).ceil().max(1.0) as usize;
            (0..k).map(move |j| a + (b - a) * (j as f64 / k as f64))
        })
        .collect()
}

#[test]
fn the_grade_parts_and_the_bound_hold_the_hall() {
    for (tower, (b, g)) in towers() {
        let outline = g
            .changes
            .iter()
            .find_map(|c| match c {
                StudyChange::HallFacts { outline, .. } => Some(outline.clone()),
                _ => None,
            })
            .unwrap();
        let poly = |pts: Vec<[f64; 2]>| -> Vec<Vec2> { pts.into_iter().map(|p| Vec2::new(p[0], p[1])).collect() };
        let parts: Vec<Vec<Vec2>> = seoul_facades::run::grade_parts(&b.t, &b.bay, &b.place)
            .unwrap()
            .into_iter()
            .map(poly)
            .collect();
        let bound = poly(seoul_facades::run::footprint(&b.t, &b.bay, &b.place).unwrap());
        let tol = 2.0 * HALF_STEP;
        for q in samples(&outline) {
            assert!(
                parts.iter().any(|p| within(p, q, tol)),
                "{tower:?}: the hall's {q:?} on no grade part"
            );
            assert!(within(&bound, q, tol), "{tower:?}: the hall's {q:?} outside the bound");
        }
    }
}
