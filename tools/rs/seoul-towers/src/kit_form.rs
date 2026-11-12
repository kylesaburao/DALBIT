//! The tower kit's form helpers these nodes read (`studio/context/seoul_towerkit_form.py`): `chamfered`, `shape` and
//! `meeting_outlines`, under their Python names. Plan studs; outlines counter-clockwise.

use geom::Vec2;
use seoul_core::facts::form::{FaceKind, Shape};

use crate::form_query::Form;
use geom::pymath::radians;

use crate::drum_line::{offset, py_min};
use crate::error::{Result, TowersError};

/// `CHAMFER_MAX`: a cut leg of half the shorter side leaves that side no main edge.
/// Python: `seoul_towerkit_form.py:97`.
pub const CHAMFER_MAX: f64 = 0.5;
/// `GRADE_Z`: the street, the height whose outlines meet the drum.
/// Python: `seoul_towerkit_form.py:103`.
pub const GRADE_Z: f64 = 0.0;
/// Halves a side.
const HALF: f64 = 2.0;
/// A plain rectangle's corners.
const RECT_POINTS: usize = 4;

/// Which outline meets the drum (`MEETS`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Meets {
    /// `MEETS_COLLAR`: the grade outlines offset `COLLAR_PROUD` outward, mitred (the collar's outline).
    Collar,
    /// `MEETS_SHAFT`: the grade outlines themselves.
    Shaft,
}

/// `chamfered(centre, w, d, chamfer, turn_deg)`: a `w` (local x) by `d` (local y) rectangle about `centre`, each
/// corner cut by a leg of `chamfer * min(w, d)` (8 points, kinds main and chamfer alternating from the edge facing
/// local -y; chamfer 0 gives the 4-point rectangle), turned `turn_deg` counter-clockwise about `centre`.
pub fn chamfered(centre: Vec2, w: f64, d: f64, chamfer: f64, turn_deg: f64) -> Result<Shape> {
    if !(0.0..CHAMFER_MAX).contains(&chamfer) {
        return Err(TowersError::value(format!(
            "seoul_towerkit_form.chamfered: chamfer {chamfer:?} outside 0..{CHAMFER_MAX:?}"
        )));
    }
    if w <= 0.0 || d <= 0.0 {
        return Err(TowersError::value(format!(
            "seoul_towerkit_form.chamfered: sizes must be positive, got {w:?} x {d:?}"
        )));
    }
    let (a, b) = (w / HALF, d / HALF);
    let leg = chamfer * py_min(w, d);
    let (local, kinds) = if leg == 0.0 {
        (
            vec![(-a, -b), (a, -b), (a, b), (-a, b)],
            vec![FaceKind::Main; RECT_POINTS],
        )
    } else {
        (
            vec![
                (-a + leg, -b),
                (a - leg, -b),
                (a, -b + leg),
                (a, b - leg),
                (a - leg, b),
                (-a + leg, b),
                (-a, b - leg),
                (-a, -b + leg),
            ],
            [FaceKind::Main, FaceKind::Chamfer].repeat(RECT_POINTS),
        )
    };
    let (c, s) = (radians(turn_deg).cos(), radians(turn_deg).sin());
    let points = local
        .into_iter()
        .map(|(x, y)| Vec2::new(centre.x + x * c - y * s, centre.y + x * s + y * c))
        .collect();
    Ok(Shape { points, kinds })
}

/// `shape(points, kinds=None)`: a plain outline as a [`Shape`], every edge main.
#[must_use]
pub fn shape(points: Vec<Vec2>) -> Shape {
    let kinds = vec![FaceKind::Main; points.len()];
    Shape { points, kinds }
}

/// `meeting_outlines(form, meets)`: the form's outlines at [`GRADE_Z`], offset `collar_proud` (Kit's
/// `SeoulTowerKit.COLLAR_PROUD`) for [`Meets::Collar`]. An error for a form with no outline there.
pub fn meeting_outlines(form: &Form, meets: Meets, collar_proud: f64) -> Result<Vec<Vec<Vec2>>> {
    let outlines = form.outlines_at(GRADE_Z);
    if outlines.is_empty() {
        return Err(TowersError::value(format!(
            "seoul_towerkit_form.place: the form has no outline at {GRADE_Z:?} to meet the drum"
        )));
    }
    match meets {
        Meets::Shaft => Ok(outlines),
        Meets::Collar => outlines.iter().map(|o| offset(o, collar_proud)).collect(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use geom::pymath::isclose;
    use seoul_core::facts::form::Block;

    #[test]
    fn a_chamfered_square_and_its_turn() {
        let sh = chamfered(Vec2::new(10.0, 0.0), 4.0, 2.0, 0.25, 90.0).unwrap();
        assert_eq!(sh.points.len(), 8);
        assert_eq!(sh.kinds[1], FaceKind::Chamfer);
        // local (-a + leg, -b) = (-1.5, -1) turned a quarter: (1, -1.5) about the centre
        let p = sh.points[0];
        assert!(isclose(p.x, 11.0, 0.0) && isclose(p.y, -1.5, 0.0));
        assert_eq!(chamfered(Vec2::ZERO, 4.0, 2.0, 0.0, 0.0).unwrap().points.len(), 4);
        assert!(chamfered(Vec2::ZERO, 4.0, 2.0, CHAMFER_MAX, 0.0).is_err());
        assert!(chamfered(Vec2::ZERO, 0.0, 2.0, 0.1, 0.0).is_err());
    }

    #[test]
    fn the_collar_meets_offset_from_the_grade_outline() {
        let sq = chamfered(Vec2::ZERO, 4.0, 4.0, 0.0, 0.0).unwrap();
        let form = Form {
            blocks: vec![Block {
                bottom: sq.clone(),
                top: sq,
                z0: 0.0,
                z1: 10.0,
            }],
        };
        let collar = meeting_outlines(&form, Meets::Collar, 1.0).unwrap();
        assert_eq!(collar[0][0], Vec2::new(-3.0, -3.0));
        let lifted = Form {
            blocks: vec![Block {
                z0: 5.0,
                ..form.blocks[0].clone()
            }],
        };
        assert!(meeting_outlines(&lifted, Meets::Shaft, 1.0).is_err());
    }
}
