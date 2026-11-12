//! The district block's checks (`seoul_site.check_district`, `seoul_site.py:402`): `site.boulevard_end` and
//! `site.daero_centre` (C, on `site.district_block.main`), `site.plate_cuts_roads` (C, on `site.plate.main`). The
//! district's roadways and Site walks are DistrictPlan's (`District::roadways`, `District::site_walks`); the plate's
//! cuts are the held PlateCuts and Below's openings outside them (`site.plate.main`'s fact: an opening inside a cut
//! meets no rect the cut doesn't). The district's rects are read from its page, written to [`DISTRICT_DIGITS`] places,
//! so `site.plate_cuts_roads` compares them at half that step past `overlaps`' eps: the check's form on page-precision
//! geometry (b5's ruling; no new number).

use crate::checks::geo::{HALF_STEP, overlaps_by};
use crate::checks::outcome::{SiteOutcome, listed};
use crate::checks::subject::Subject;
use crate::consts::checks::{DISTRICT_DIGITS, DISTRICT_EPS, OVERLAPS_EPS};
use crate::consts::site::ENTRY_PLAZA_DEPTH;
use crate::error::SiteError;
use crate::facts::PlanRect;

/// `site.boulevard_end`: the boulevard's paving ends where the entry plaza starts, `ENTRY_PLAZA_DEPTH` short of the
/// drum's face.
pub fn boulevard_end(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let v = s.view;
    let d = &v.facts.district;
    let bv = &d.boulevard;
    // BV_CORRIDOR (district_plan.py:3394): the roadway and its sidewalks across y.
    let (lo, hi) = (bv.c - bv.half - bv.sw[0], bv.c + bv.half + bv.sw[1]);
    let paving = d
        .site_walks
        .iter()
        .filter(|r| r[1] < hi && r[3] > lo)
        .map(|r| r[2])
        .reduce(f64::max)
        .ok_or_else(|| SiteError::Name("no Site walk lies across the boulevard".to_owned()))?;
    let face = v.root.x - v.drum_r;
    let end = v.facts.block.boulevard_end_x;
    let met = (paving - end).abs() < DISTRICT_EPS && (face - end - ENTRY_PLAZA_DEPTH).abs() < DISTRICT_EPS;
    Ok(vec![s.outcome(
        "boulevard_end",
        met,
        &format!(
            "the boulevard's paving ends at x {paving:.1}, where the entry plaza starts ({ENTRY_PLAZA_DEPTH} deep to \
             the drum's face at x {face:.1})"
        ),
    )?])
}

/// `site.daero_centre`: Dalbit-daero's centre line is the root's y.
pub fn daero_centre(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let c = s.view.facts.district.boulevard.c;
    let y = s.view.facts.block.boulevard_y;
    Ok(vec![s.outcome(
        "daero_centre",
        (c - y).abs() < DISTRICT_EPS,
        &format!("Dalbit-daero's centre line y {c} is the root's (the block's boulevard y {y})"),
    )?])
}

/// `site.plate_cuts_roads`: the plate's cuts and openings leave every roadway and Site walk on the plate.
pub fn plate_cuts_roads(s: &Subject) -> Result<Vec<SiteOutcome>, SiteError> {
    let d = &s.view.facts.district;
    let cuts = &s.view.facts.plate;
    let eps = OVERLAPS_EPS + HALF_STEP * 10f64.powi(-DISTRICT_DIGITS);
    let hit: Vec<&PlanRect> = d
        .roadways
        .iter()
        .chain(&d.site_walks)
        .flat_map(|r| cuts.iter().filter(move |c| overlaps_by(r, c, eps)).map(move |_| r))
        .collect();
    let named = if hit.is_empty() {
        String::new()
    } else {
        format!(": {}", listed(&hit))
    };
    Ok(vec![s.outcome(
        "plate_cuts_roads",
        hit.is_empty(),
        &format!(
            "the plate's {} cuts and openings leave every roadway and site walk on the plate{named}",
            cuts.len()
        ),
    )?])
}
