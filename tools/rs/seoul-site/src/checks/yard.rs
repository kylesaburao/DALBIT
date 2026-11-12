//! The loading yard's checks (`seoul_site.check_yard`, `seoul_site.py:330`, and the yard search's give-up,
//! `seoul_site.yard`, `:180`), over the held District block's yard: `site.yard_outside_disc`,
//! `site.yard_clear_development`, `site.yard_clear_footings`, `site.yard_setback` and `site.yard_beside_ramp` (L, on
//! `site.yard.main`); `site.yard_clear_east_leg`, `site.yard_on_plate` and `site.yard_no_place` (C, on
//! `site.district_block.main`). The block is held, so no yard place is searched: `site.yard_no_place` asserts the
//! search's condition at the held place, the setback off the east tower (b5's ruling).

use poly::locate::dist_poly_poly;

use crate::checks::geo::{footprint_gap, nearest, overlaps, rect_dist};
use crate::checks::outcome::SiteOutcome;
use crate::checks::subject::Subject;
use crate::consts::site::{FOOTING_ROLE, HEAD_TOL, RAMP_OPENING};
use crate::error::SiteError;
use crate::primaries::view::{grow_rect, rect_poly};

/// `site.yard_outside_disc`: the yard stands outside the stadium's disc.
pub fn yard_outside_disc(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let yd = v.yard();
    let disc = rect_dist(&yd, v.root) - v.drum_r;
    Ok(vec![s.outcome(
        "yard_outside_disc",
        disc > 0.0,
        &format!(
            "the yard {yd:?} {disc:.1} outside the stadium's disc (radius {:.0})",
            v.drum_r
        ),
    )?])
}

/// `site.yard_clear_east_leg`: the yard's south edge clears the east leg's north sidewalk's back.
pub fn yard_clear_east_leg(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let yd = v.yard();
    let road = &v.facts.block.service_road;
    let [.., east, _] = road.legs.as_slice() else {
        return Err(SiteError::Name("the service road has fewer than two legs".to_owned()));
    };
    let walk = east.y + road.half + road.sidewalk;
    Ok(vec![s.outcome(
        "yard_clear_east_leg",
        yd[1] >= walk - HEAD_TOL,
        &format!(
            "the yard's south edge (y {}) clears the east leg's north walk (its back y {walk})",
            yd[1]
        ),
    )?])
}

/// `site.yard_clear_development`: nothing of the development stands inside the yard.
pub fn yard_clear_development(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let yd = v.yard();
    let b = rect_poly(&yd);
    let (d, what) = nearest(v, |p| rect_dist(&yd, p), |poly| dist_poly_poly(poly, &b));
    Ok(vec![s.outcome(
        "yard_clear_development",
        d > 0.0,
        &format!("nothing of the development inside the yard: the nearest, {what}, {d:.1} off"),
    )?])
}

/// `site.yard_clear_footings`: the rig's footings stand off the yard.
pub fn yard_clear_footings(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let yd = v.yard();
    let gap = v
        .facts
        .archive
        .footings
        .iter()
        .flatten()
        .map(|p| rect_dist(&yd, *p))
        .reduce(f64::min);
    let (passed, d) = match gap {
        Some(d) => (d > 0.0, d),
        None => (false, f64::NAN),
    };
    Ok(vec![s.outcome(
        "yard_clear_footings",
        passed,
        &format!("the rig's footings ({FOOTING_ROLE}) {d:.1} off the yard"),
    )?])
}

/// The yard's gap to the east tower's footprint, and the outcome text.
fn east_gap(s: &Subject) -> Result<(f64, String), SiteError> {
    let v = s.view;
    let gap = footprint_gap(v, v.sides.east, &v.yard())?;
    let setback = v.facts.district.setback;
    Ok((
        gap,
        format!(
            "the yard {gap:.1} off the east tower ({})'s footprint (at least the setback {setback})",
            v.sides.east.key()
        ),
    ))
}

/// `site.yard_setback`: the yard keeps the setback off the east tower's footprint.
pub fn yard_setback(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let (gap, msg) = east_gap(s)?;
    Ok(vec![s.outcome(
        "yard_setback",
        gap >= s.view.facts.district.setback,
        &msg,
    )?])
}

/// `site.yard_no_place`: the held yard is a place that keeps the setback off the east tower (the module doc).
pub fn yard_no_place(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let (gap, msg) = east_gap(s)?;
    Ok(vec![s.outcome(
        "yard_no_place",
        gap >= s.view.facts.district.setback,
        &format!("{msg}; the District block is held, so its yard is the one place"),
    )?])
}

/// `site.yard_on_plate`: the yard lies wholly on the ground plate (the district's bounds grown by its reach).
pub fn yard_on_plate(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let d = &s.view.facts.district;
    let yd = s.view.yard();
    let plate = grow_rect(&d.bounds, d.reach);
    let inside = plate[0] <= yd[0] && plate[1] <= yd[1] && yd[2] <= plate[2] && yd[3] <= plate[3];
    Ok(vec![s.outcome(
        "yard_on_plate",
        inside,
        &format!(
            "the yard on the ground plate, {:.1} in from its east edge (x {:.0})",
            plate[2] - yd[2],
            plate[2]
        ),
    )?])
}

/// `site.yard_beside_ramp`: the yard lies beside the ramp's opening, not over it.
pub fn yard_beside_ramp(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let ramp = s.view.ramp;
    Ok(vec![s.outcome(
        "yard_beside_ramp",
        !overlaps(&s.view.yard(), &ramp),
        &format!("the yard beside the {RAMP_OPENING} opening {ramp:?}, not over it"),
    )?])
}
