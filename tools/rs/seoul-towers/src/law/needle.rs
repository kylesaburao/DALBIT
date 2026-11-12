//! 바늘 NEEDLE's form law (`studio/context/seoul_tower_needle_spec.py` and `seoul_tower_needle_plan.py`, brief 60
//! item 7): one chamfered square prism per course of the accepted massing, each course's width and chamfer item 7's
//! straight taper at the course's mid-height, its main faces square to the bearing.

use geom::Vec2;
use seoul_core::consts::stadium::DRUM_TOP;
use seoul_core::facts::form::Block;

use crate::form_query::Form;
use seoul_towerkit::needle::course_at;
use serde::{Deserialize, Serialize};

use crate::error::Result;
use crate::kit_form::chamfered;

pub use seoul_core::consts::needle::{SHAFT_FOOT, SHAFT_TOP, TOP_Z};
/// `CHAMFER_FOOT`: the corner chamfer's share at the street.
/// Python: `seoul_tower_needle_spec.py:95`.
pub const CHAMFER_FOOT: f64 = 0.15;
/// `COLLAR_Z0`.
/// Python: `seoul_tower_needle_spec.py:155`.
pub const COLLAR_Z0: f64 = 0.0;
/// Halves a course's span to its mid-height.
const HALF: f64 = 2.0;
/// The square root `CHAMFER_OCTAGON` takes.
/// Python: `seoul_towerkit_form.py:98`.
const OCTAGON_ROOT: f64 = 2.0;

/// `SPANS` (`seoul_tower_needle_spec.py`): each course's (z0, z1), as `COURSES` has them (the massing Massing59_K
/// x10). `COURSES`' width and chamfer columns are the export's, checked against the law there; the form reads the law.
/// Python: `seoul_tower_needle_spec.py:99-124`.
pub const SPANS: [(f64, f64); 20] = [
    (0.0, 144.0),
    (144.0, 288.0),
    (288.0, 432.0),
    (432.0, 576.0),
    (576.0, 720.0),
    (750.0, 894.0),
    (894.0, 1038.0),
    (1038.0, 1182.0),
    (1182.0, 1326.0),
    (1326.0, 1470.0),
    (1500.0, 1644.0),
    (1644.0, 1788.0),
    (1788.0, 1932.0),
    (1932.0, 2076.0),
    (2076.0, 2220.0),
    (2250.0, 2400.0),
    (2400.0, 2550.0),
    (2550.0, 2700.0),
    (2700.0, 2850.0),
    (2850.0, 3000.0),
];

/// `CHAMFER_TOP = F.CHAMFER_OCTAGON = 1 / (2 + sqrt(2))`: a regular octagon at [`TOP_Z`].
#[must_use]
pub fn chamfer_top() -> f64 {
    1.0 / (OCTAGON_ROOT + OCTAGON_ROOT.sqrt())
}

/// `_lerp(a, b, z)`: `a + (b - a) * z / TOP_Z`.
fn lerp(a: f64, b: f64, z: f64) -> f64 {
    a + (b - a) * z / TOP_Z
}

/// `chamfer_at(z)` (`seoul_tower_needle_spec.py:194`): the corner chamfer's share of the course holding `z`
/// (`seoul_towerkit::needle::course_at`), item 7's taper of the chamfer at that course's mid-height.
#[must_use]
pub fn chamfer_at(z: f64) -> f64 {
    let (z0, z1) = SPANS[course_at(z)];
    lerp(CHAMFER_FOOT, chamfer_top(), (z0 + z1) / HALF)
}

/// One course of the law: its heights, its square's width and its chamfer share.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct NeedleCourse {
    /// The course's foot.
    pub z0: f64,
    /// The course's top.
    pub z1: f64,
    /// `width_at(z0)`: `taper_at` at the course's mid-height.
    pub w: f64,
    /// `chamfer_at(z0)`: the chamfer's share there.
    pub chamfer: f64,
}

/// NEEDLE's law: its courses and its collar's top.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct NeedleLaw {
    /// One per [`SPANS`] entry, bottom up.
    pub courses: Vec<NeedleCourse>,
    /// `COLLAR_TOP = SDIM.DRUM_TOP / M_PER_STUD` (unrounded).
    pub collar_top: f64,
}

impl NeedleLaw {
    /// The law at a frame's scale (`M_PER_STUD` for the collar's top).
    #[must_use]
    pub fn new(m_per_stud: f64) -> Self {
        let courses = SPANS
            .iter()
            .map(|&(z0, z1)| {
                // course_at(z0) of a span's own foot is that span, so its mid-height is the span's
                let mid = (z0 + z1) / HALF;
                NeedleCourse {
                    z0,
                    z1,
                    w: lerp(SHAFT_FOOT, SHAFT_TOP, mid),
                    chamfer: lerp(CHAMFER_FOOT, chamfer_top(), mid),
                }
            })
            .collect();
        Self {
            courses,
            collar_top: DRUM_TOP / m_per_stud,
        }
    }

    /// `seoul_tower_needle_plan.form(centre, bearing)`: block i the course i's prism.
    pub fn form_at(&self, centre: Vec2, bearing_deg: f64) -> Result<Form> {
        let blocks = self
            .courses
            .iter()
            .map(|c| {
                let sh = chamfered(centre, c.w, c.w, c.chamfer, bearing_deg)?;
                Ok(Block {
                    bottom: sh.clone(),
                    top: sh,
                    z0: c.z0,
                    z1: c.z1,
                })
            })
            .collect::<Result<Vec<_>>>()?;
        Ok(Form { blocks })
    }

    /// The collar's (z0, z1): `(COLLAR_Z0, COLLAR_TOP)`.
    #[must_use]
    pub fn collar(&self) -> (f64, f64) {
        (COLLAR_Z0, self.collar_top)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_law_at_the_courses() {
        let law = NeedleLaw::new(0.3);
        // python3 -I -c 'print(repr(550.0 + (430.0 - 550.0) * 72.0 / 3000.0), repr(20.1 / 0.3))'
        assert_eq!(law.courses[0].w, 547.12);
        assert_eq!(law.collar(), (0.0, 67.000_000_000_000_01));
        assert_eq!(chamfer_top(), 0.292_893_218_813_452_5);
        let form = law.form_at(Vec2::ZERO, 0.0).unwrap();
        assert_eq!(form.blocks.len(), SPANS.len());
        assert_eq!(form.outlines_at(0.0)[0].len(), 8);
    }
}
