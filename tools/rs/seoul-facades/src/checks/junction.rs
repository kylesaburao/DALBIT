//! `towers.junction-roofed` (brief 64 item 12, the user: the junction storey, MOONLIGHT's transfer point, "covered
//! over its whole footprint ... so no part of it is open to the sky"): no point of GUST's junction storey's footprint
//! ([`Junction`]) is open to the sky. At each [`GRID`] point of the footprint a vertical line must meet a row of the
//! tower reaching the storey's top or above (its top at least the storey's top less `Kit.Detail.JOINT_TOL`).

use ::checks::Outcome;
use geom::{Aabb3, Vec2};
use seoul_core::facts::tower_key::TowerKey;

use crate::checks::grid::{GRID, inside};
use crate::checks::{LIST_MAX, Rows, check_id, point_name, row_solid, tower_element};
use crate::keep::column::Columns;
use crate::keep::{Junction, KeepError, Result};
use crate::names::check;

/// The check on `tower`'s rows (GUST's), `joint_tol` being `Kit.Detail.JOINT_TOL`.
pub fn junction_roofed(j: &Junction, tower: TowerKey, rows: &Rows<'_>, joint_tol: f64) -> Result<Outcome> {
    let Some(first) = j.outline.first() else {
        return Err(KeepError::Input {
            what: "the junction",
            reason: "no outline".to_owned(),
        });
    };
    let (lo, hi) = j.outline.iter().fold((*first, *first), |(lo, hi), p| {
        (
            Vec2::new(lo.x.min(p.x), lo.y.min(p.y)),
            Vec2::new(hi.x.max(p.x), hi.y.max(p.y)),
        )
    });
    let roof_from = j.z1 - joint_tol;
    let over = Aabb3::new(lo.at_z(roof_from), hi.at_z(f64::MAX))?;
    let mut solids = Vec::new();
    for (_, parts) in rows.iter().filter(|(e, _)| e.tower == tower) {
        for r in *parts {
            let s = row_solid(r)?;
            if s.aabb()?.intersects(&over) {
                solids.push(s);
            }
        }
    }
    let columns = Columns::new(&solids)?;
    let (mut points, mut open) = (0_usize, Vec::new());
    // The footprint's span in steps: small and finite.
    #[allow(clippy::cast_possible_truncation)]
    let steps = |a: f64, b: f64| ((a / GRID).ceil() as i64)..=((b / GRID).floor() as i64);
    for row in steps(lo.y, hi.y) {
        for col in steps(lo.x, hi.x) {
            let p = Vec2::new(col as f64 * GRID, row as f64 * GRID);
            if !inside(&j.outline, p) {
                continue;
            }
            points += 1;
            if !columns.spans_at(p)?.iter().any(|s| s.hi >= roof_from) {
                open.push(p.at_z(j.z1));
            }
        }
    }
    let shown: Vec<String> = open.iter().take(LIST_MAX).map(|p| point_name(*p)).collect();
    let message = format!(
        "{points} points of the junction storey's footprint ({} to {}, grid {GRID}), {} open to the sky [{}]",
        j.z0,
        j.z1,
        open.len(),
        shown.join(", ")
    );
    Ok(Outcome::new(
        check_id(check::JUNCTION_ROOFED)?,
        tower_element(tower)?,
        open.is_empty(),
        &message,
    )?)
}
