//! The truck ramp's checks (`seoul_site.check_ramp`, `seoul_site.py:372`), on `site.opening.ramp`:
//! `site.ramp_orientation`, `site.ramp_carriageway` and `site.ramp_fallback_warn` (C), `site.ramp_setback` (L). Below
//! gives the ramp, so the ramp is always its own (`ramp(ctx)`'s second value) and no fallback copy is read:
//! `site.ramp_fallback_warn` asserts the ramp is Below's (b5's ruling), and a short setback fails.

use crate::checks::geo::footprint_gap;
use crate::checks::outcome::SiteOutcome;
use crate::checks::subject::Subject;
use crate::consts::site::{HEAD_TOL, RAMP_OPENING};
use crate::error::SiteError;
use crate::names::ids::RAMP;

/// `(axis x, head y, problem)` of the ramp (`ramp_axis`): Below gives no head point, so the axis is the middle x and
/// the head the south edge; the problem says why the ramp doesn't run north-south with its head at its south end.
fn ramp_axis(r: &[f64; 4]) -> (f64, f64, Option<String>) {
    let [x0, y0, x1, y1] = *r;
    let (x, head) = ((x0 + x1) / 2.0, y0);
    let problem = if y1 - y0 <= x1 - x0 {
        Some(format!(
            "its long side runs east-west ({} by {}), not north-south",
            x1 - x0,
            y1 - y0
        ))
    } else if (head - y0).abs() > HEAD_TOL || !(x0..=x1).contains(&x) {
        Some(format!(
            "its head ({x}, {head}) isn't on its south edge (y {y0}, x {x0}..{x1})"
        ))
    } else {
        None
    };
    (x, head, problem)
}

/// `site.ramp_orientation`: the ramp runs north-south with its head at its south end.
pub fn ramp_orientation(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let r = s.view.ramp;
    let (_, head, problem) = ramp_axis(&r);
    let why = problem.as_ref().map_or_else(String::new, |p| format!(": {p}"));
    Ok(vec![s.outcome(
        "ramp_orientation",
        problem.is_none(),
        &format!(
            "the {RAMP_OPENING} {r:?} runs north-south, its head (y {head}) at its south end, where the road comes up \
             from the south{why}"
        ),
    )?])
}

/// `site.ramp_carriageway`: the last leg's carriageway runs inside the ramp's opening.
pub fn ramp_carriageway(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let r = s.view.ramp;
    let road = &s.view.facts.block.service_road;
    let end = road
        .legs
        .last()
        .ok_or_else(|| SiteError::Name("the service road has no legs".to_owned()))?;
    let wide = r[2] - r[0];
    let inside = 2.0 * road.half <= wide && r[0] <= end.x - road.half && end.x + road.half <= r[2];
    Ok(vec![s.outcome(
        "ramp_carriageway",
        inside,
        &format!("the carriageway {} runs inside the ramp's {wide}", 2.0 * road.half),
    )?])
}

/// `site.ramp_setback`: the ramp keeps the setback off the east tower's footprint.
pub fn ramp_setback(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let setback = v.facts.district.setback;
    let gap = footprint_gap(v, v.sides.east, &v.ramp)?;
    let short = if gap >= setback {
        ""
    } else {
        "; Below's ramp must move (answer 78), the last leg follows its axis"
    };
    Ok(vec![s.outcome(
        "ramp_setback",
        gap >= setback,
        &format!(
            "Below's {RAMP_OPENING} {:?} {gap:.1} off the east tower ({})'s footprint (at least the setback \
             {setback}){short}",
            v.ramp,
            v.sides.east.key()
        ),
    )?])
}

/// `site.ramp_fallback_warn`: the ramp is Below's, so no fallback copy's setback is read.
pub fn ramp_fallback_warn(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let given = s.view.facts.openings.iter().flatten().any(|o| o.key == RAMP.key);
    Ok(vec![s.outcome(
        "ramp_fallback_warn",
        given,
        &format!("the {RAMP_OPENING} is Below's own, so no fallback copy of its figures stands in for it"),
    )?])
}
