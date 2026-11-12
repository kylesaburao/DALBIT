//! The measures `seoul_site.py`'s checks share (`rect_dist`, `nearest`, `footprint_gap`, `footprint_bounds`), over the
//! Site's view: the archive's ground outline points and each tower's footprint parts.

use geom::Vec2;
use poly::Box2;
use poly::locate::dist_poly_poly;
use seoul_core::facts::tower_key::TowerKey;

use crate::consts::checks::OVERLAPS_EPS;
use crate::error::SiteError;
use crate::facts::PlanRect;
use crate::primaries::view::{SiteView, rect_poly};

/// Half a step: rounding to the nearest step moves a value at most this many steps (the page lattice's and
/// DistrictPlan's rounding bounds).
pub const HALF_STEP: f64 = 0.5;

/// The distance from `p` to plan rect `r`, 0 inside (`rect_dist`).
#[must_use]
pub fn rect_dist(/// Whether two plan rects overlap by more than [`OVERLAPS_EPS`] each way (`district_plan.overlaps`).
#[must_use]
pub fn overlaps(a: &PlanRect, b: &PlanRect) -> bool {
    overlaps_by(a, b, OVERLAPS_EPS)
}

/// Whether two plan rects overlap by more than `eps` each way.
#[must_use]
pub fn overlaps_by(a: &PlanRect, b: &PlanRect, eps: f64) -> bool {
    let bx = |r: &PlanRect| Box2::new(r[0], r[1], r[2], r[3]);
    bx(a).overlaps(&bx(b), eps)
}, p: Vec2) -> f64 {
    let [x0, y0, x1, y1] = *r;
    datum::rect_dist(p.x, p.y, &datum::PlanRect { x0, y0, x1, y1 })
}

/// Whether two plan rects overlap by more than [`OVERLAPS_EPS`] each way (`district_plan.overlaps`).
#[must_use]
pub fn overlaps(a: &PlanRect, b: &PlanRect) -> bool {
    let bx = |r: &PlanRect| Box2::new(r[0], r[1], r[2], r[3]);
    bx(a).overlaps(&bx(b), OVERLAPS_EPS)
}

/// A tower's footprint parts.
pub fn parts_of(v: &SiteView, t: TowerKey) -> Result<&[Vec<Vec2>], SiteError> {
    v.facts
        .footprints
        .iter()
        .find(|f| f.tower == t)
        .map(|f| f.parts.as_slice())
        .ok_or_else(|| SiteError::Name(format!("no footprint of {}", t.key())))
}

/// The least distance from plan rect `r` to tower `t`'s footprint, every part (`footprint_gap`).
pub fn footprint_gap(v: &SiteView, t: TowerKey, r: &PlanRect) -> Result<f64, SiteError> {
    let b = rect_poly(r);
    Ok(parts_of(v, t)?
        .iter()
        .map(|p| dist_poly_poly(p, &b))
        .fold(f64::INFINITY, f64::min))
}

/// `(x0, y0, x1, y1)` over every part of tower `t`'s footprint (`footprint_bounds`).
pub fn footprint_bounds(v: &SiteView, t: TowerKey) -> Result<PlanRect, SiteError> {
    let pts: Vec<Vec2> = parts_of(v, t)?.iter().flatten().copied().collect();
    let b = Box2::from_points(&pts).ok_or_else(|| SiteError::Name(format!("{} has an empty footprint", t.key())))?;
    Ok([b.x0, b.y0, b.x1, b.y1])
}

/// `(distance, what)` of what stands on the ground nearest (`nearest`): `point` over the archive's ground outline
/// points but the towers', `part` over each tower's footprint parts.
pub fn nearest(v: &SiteView, point: impl Fn(Vec2) -> f64, part: impl Fn(&[Vec2]) -> f64) -> (f64, String) {
    let mut best = (f64::INFINITY, String::new());
    for p in &v.facts.archive.ground {
        let d = point(*p);
        if d < best.0 {
            best = (d, format!("a ground object's outline at ({:.1}, {:.1})", p.x, p.y));
        }
    }
    for f in &v.facts.footprints {
        for (k, q) in f.parts.iter().enumerate() {
            let d = part(q);
            if d < best.0 {
                best = (d, format!("{}'s footprint part {}", f.tower.key(), k + 1));
            }
        }
    }
    best
}
