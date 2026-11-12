//! The district's bounds (`g_district_bounds`, `district_plan.py:5106`) from the ground's plates (`GROUND.plates`).
//!
//! The plates tile the bounds grown by `reach` (`g_plate_tiles`, `:5115`), and then the run east under the east tower
//! (`g_plate_east`, `:5123`), less the cuts. The south row of the grown rect lies wholly south of the east run, since
//! that run spans only a footprint's y range grown by SETBACK and `east_lawn`. So the grown rect's east edge is the
//! furthest east x1 of a plate on the least y0. The east run's plates lie east of that edge and the rest lie west of
//! it; a plate across it is a page error. The bounds are the western plates' span, shrunk by `reach`; the run east is
//! the eastern plates' span ([`plates_east`]).

use luaupage::Map;

use crate::error::SiteError;
use crate::facts::PlanRect;
use crate::inputs::district::{at, keys, map_at};
use crate::inputs::read::rect_list;

/// The ground's plates (`GROUND.plates`).
pub fn plates(t: &Map) -> Result<Vec<PlanRect>, SiteError> {
    let a = at();
    let g = map_at(t, &[keys::GROUND])?;
    let place = format!("{}.{}", keys::GROUND, keys::PLATES);
    a.list(a.get(g, keys::PLATES, &place)?, &place)?
        .iter()
        .enumerate()
        .map(|(n, v)| rect_list(a, v, &format!("{place}[{}]", n + 1)))
        .collect()
}

/// The grown rect's east edge: the furthest east x1 of a plate on the least y0 (the module doc).
pub fn east_edge(plates: &[PlanRect]) -> Option<f64> {
    let south = plates.iter().map(|p| p[1]).reduce(f64::min)?;
    plates.iter().filter(|p| p[1] == south).map(|p| p[2]).reduce(f64::max)
}

/// `g_district_bounds()`: the western plates' span, shrunk by `reach`.
pub fn district_bounds(t: &Map, reach: f64) -> Result<PlanRect, SiteError> {
    let a = at();
    let all = plates(t)?;
    let place = format!("{}.{}", keys::GROUND, keys::PLATES);
    let edge = east_edge(&all).ok_or_else(|| a.error(&place, "no plates"))?;
    if let Some(p) = all.iter().find(|p| p[0] < edge && p[2] > edge) {
        return Err(a
            .error(
                &place,
                &format!("the plate {p:?} lies across the grown bounds' east edge x {edge}"),
            )
            .into());
    }
    let west = all.iter().filter(|p| p[2] <= edge);
    let span = west.fold(
        [f64::INFINITY, f64::INFINITY, f64::NEG_INFINITY, f64::NEG_INFINITY],
        |s, p| [s[0].min(p[0]), s[1].min(p[1]), s[2].max(p[2]), s[3].max(p[3])],
    );
    Ok([span[0] + reach, span[1] + reach, span[2] - reach, span[3] - reach])
}

/// The span of the plates east of the grown rect's east edge: DistrictPlan's run east (its plates tile it less the cuts
/// inside it), or `None` when no plate lies there.
pub fn plates_east(t: &Map) -> Result<Option<PlanRect>, SiteError> {
    let all = plates(t)?;
    let Some(edge) = east_edge(&all) else {
        return Ok(None);
    };
    Ok(all
        .iter()
        .filter(|p| p[0] >= edge)
        .fold(None, |s: Option<PlanRect>, p| {
            Some(s.map_or(*p, |s| [s[0].min(p[0]), s[1].min(p[1]), s[2].max(p[2]), s[3].max(p[3])]))
        }))
}
