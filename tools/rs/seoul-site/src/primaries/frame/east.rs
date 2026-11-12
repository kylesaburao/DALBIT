//! The ground's run east of the plate's east edge (`district_plan.g_plate_east`, `district_plan.py:5123`, a Site rule
//! by R3): under the footprint that reaches furthest east, when it stands within SETBACK and `east_lawn` of the
//! plate's edge or past it, east to its east edge plus both, across its y range grown by both ([`plate_east`]); the
//! Site's run is that within its own y band ([`site_east`]).

use crate::facts::{District, Footprint, PlanRect};
use crate::primaries::view::grow_rect;

/// The run east of the plate (the district's bounds grown by `reach`), or `None` (`g_plate_east`).
#[must_use]
pub fn plate_east(d: &District, footprints: &[Footprint]) -> Option<PlanRect> {
    let plate = grow_rect(&d.bounds, d.reach);
    let max_x = |f: &Footprint| f.points.iter().map(|p| p.x).fold(f64::NEG_INFINITY, f64::max);
    // Python's `max` keeps the first of equals.
    let pts = footprints
        .iter()
        .fold(None, |best: Option<&Footprint>, f| match best {
            Some(b) if max_x(f) <= max_x(b) => Some(b),
            _ => Some(f),
        })?
        .points
        .as_slice();
    let reach = d.setback + d.east_lawn;
    let x1 = pts.iter().map(|p| p.x).fold(f64::NEG_INFINITY, f64::max) + reach;
    if x1 <= plate[2] {
        return None;
    }
    let y0 = pts.iter().map(|p| p.y).fold(f64::INFINITY, f64::min) - reach;
    let y1 = pts.iter().map(|p| p.y).fold(f64::NEG_INFINITY, f64::max) + reach;
    Some([plate[2], y0, x1, y1])
}

/// The Site's run east (`Site.east`): [`plate_east`] within the y band `south`..`north`.
#[must_use]
pub fn site_east(d: &District, footprints: &[Footprint], south: f64, north: f64) -> Option<PlanRect> {
    plate_east(d, footprints).map(|e| [e[0], e[1].max(south), e[2], e[3].min(north)])
}
