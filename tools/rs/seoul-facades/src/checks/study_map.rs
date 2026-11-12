//! `towers.study-map` (brief 64 item 20: nothing the study draws is simplified or dropped): every study piece of a
//! tower is mapped, its map report's totals equal to stage 1's ([`crate::lower::MapReport::check_totals`]: every box,
//! blob and primitive in one family, the primitives' triangles stage 1's). One line per tower, with the map report's
//! fits.

use ::checks::Outcome;

use crate::checks::{check_id, tower_element};
use crate::keep::Result;
use crate::lower::MapReport;
use crate::names::check;
use crate::study::{Prim, Tower};

/// The check on one tower's stage-1 output `t` and `prims` and its map report.
pub fn study_map(t: &Tower, prims: &[Prim], report: &MapReport) -> Result<Outcome> {
    let tris: usize = prims.iter().map(Prim::tri_count).sum();
    let (passed, message) = match report.check_totals(t, prims.len(), tris) {
        Ok(()) => (
            true,
            format!(
                "{} study pieces mapped to {} parts over {} families{}",
                report.pieces(),
                report.parts(),
                report.families.len(),
                report.fits.iter().map(|f| format!("; {f}")).collect::<String>()
            ),
        ),
        Err(e) => (false, format!("pieces unmapped: {e}")),
    };
    Ok(Outcome::new(
        check_id(check::STUDY_MAP)?,
        tower_element(report.tower)?,
        passed,
        &message,
    )?)
}
