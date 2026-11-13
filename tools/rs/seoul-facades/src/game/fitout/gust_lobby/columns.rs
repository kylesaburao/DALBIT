//! The hall's twelve round columns (plan section 5 "Columns"), each its own element of [`Zone::Structure`]: the house's
//! mega-column (`Structure.luau` `megaColumn`) from the hall's floor to its ceiling, in board-formed concrete bands
//! about `Detail.BAND` high, alternate bands toned `Detail.TONE` either way (`Kit.bands`), with a titanium ring
//! `Detail.RING_H` high and `Detail.RECESS` proud at its base and capital. A column meets no keep-out but its own
//! clearance, or the build fails.

use geom::Vec3;
use seoul_core::rows::Shape;

use super::frame::{STUDY_MINUS_Z, STUDY_X, StudyFrame};
use super::layout::{KeepKind, KeepOuts, Zone, column_rect, columns};
use super::values::HallValues;
use super::{Rows, SOLID, TRIM};
use crate::Result;
use crate::game::fitout::Stop;
use crate::lower::LowerError;
use crate::lower::finish::finish;
use crate::lower::row::PartRow;
use crate::lower::solid::Solid;
use crate::names::Mat;

/// Half: a middle.
const HALF: f64 = 0.5;
/// Why a column can't stand.
const MEETS: &str = "a hall column meets a keep-out it must clear";

/// Builds every column from `z[0]` (the hall's floor) to `z[1]` (its ceiling) into `rows`, against the keep-outs.
pub(super) fn build(
    rows: &mut Rows,
    frame: &StudyFrame<'_>,
    keep: &KeepOuts,
    v: &HallValues,
    z: [f64; 2],
) -> Result<()> {
    let tower = rows.tower();
    let concrete = finish(Mat::Stone, tower);
    let ring = finish(Mat::SigRail, tower);
    for (i, c) in columns().into_iter().enumerate() {
        let id = Stop::Lobby.element(tower, Zone::Structure.index(), u32::try_from(i).unwrap_or(u32::MAX));
        if keep.meets(&column_rect(c, v), KeepKind::Column(i)).is_some() {
            return Err(LowerError::Unmapped {
                tag: rows.tag(Zone::Structure),
                why: MEETS,
            }
            .into());
        }
        for (k, band) in bands(z, v.band).into_iter().enumerate() {
            let tone = if k % 2 == 0 { v.tone } else { -v.tone };
            let mut toned = concrete.clone();
            toned.tone = Some(tone);
            let tag = rows.tag(Zone::Structure);
            rows.push(id, PartRow::of(&cylinder(frame, c, band, v.col_r), &toned, tag)?, SOLID);
        }
        let r = v.col_r + v.recess;
        for span in [[z[0], z[0] + v.ring_h], [z[1] - v.ring_h, z[1]]] {
            let tag = rows.tag(Zone::Structure);
            rows.push(id, PartRow::of(&cylinder(frame, c, span, r), &ring, tag)?, TRIM);
        }
    }
    Ok(())
}

/// The bands from `z[0]` to `z[1]` (`Kit.bands`): as many about `band` high as round to the height, at least one, all
/// one height.
fn bands(z: [f64; 2], band: f64) -> Vec<[f64; 2]> {
    let n = ((z[1] - z[0]) / band).round().max(1.0) as u32;
    let h = (z[1] - z[0]) / f64::from(n);
    (0..n)
        .map(|i| [z[0] + f64::from(i) * h, z[0] + f64::from(i + 1) * h])
        .collect()
}

/// An upright cylinder at study point `at` from height `z[0]` to `z[1]`, radius `r` (its axis, local `u`, up).
fn cylinder(frame: &StudyFrame<'_>, at: [f64; 2], z: [f64; 2], r: f64) -> Solid {
    Solid {
        shape: Shape::Cyl,
        centre: frame.point(at, (z[0] + z[1]) * HALF),
        // Its section's square stands on the study's axes, so its bounds there are its own.
        axes: [Vec3::Z, frame.dir(STUDY_X), frame.dir(STUDY_MINUS_Z)],
        size: [z[1] - z[0], 2.0 * r, 2.0 * r],
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bands_fill_the_height_in_equal_steps() {
        let b = bands([0.0, 88.0], 2.0);
        assert_eq!(b.len(), 44);
        assert!(b.windows(2).all(|w| w[0][1] == w[1][0]));
        assert_eq!(b.last().map(|s| s[1]), Some(88.0));
        assert_eq!(bands([0.0, 0.5], 2.0).len(), 1);
    }
}
