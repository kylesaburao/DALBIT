//! A lift lobby's turn (brief 64 item 30.3): every stop's `LiftLobby` is laid in its own local frame, plan axes about
//! its footprint's middle, then turned about that point by its tower's yaw reduced to a quarter turn, so its walls stand
//! square to its tower's axes. The stop's `Lifts` row carries the same turn and pivot (`turn` and `pivot`,
//! `studio/lifts/LiftTowerRows.luau`'s header), its other fields local: world = pivot + rotate(turn)(local - pivot), so
//! the parts and the row can't disagree. The turn is counter-clockwise from above in plan (x east, y north), the tower
//! yaws' sense (`crate::lower::place`); a turn of 0 leaves every part and point as laid.

use geom::frame::{RowAngles, rotation_angles, row_rotation};
use geom::lattice::snap;
use geom::{Mat3, Vec2, Vec3};

use crate::game::GameLight;
use crate::lower::error::LowerError;
use crate::lower::row::PartRow;
use crate::study::PieceTag;

/// A quarter turn, degrees: walls square to a tower's axes repeat every quarter turn of its yaw.
const QUARTER: f64 = 90.0;
/// Half a quarter turn: the reduced turn lies in (-EIGHTH, EIGHTH], the one nearest plan axes.
const EIGHTH: f64 = 45.0;
/// Why a turn can't be made.
const NOT_FINITE: &str = "a lift lobby's turn or pivot is not a finite number";

/// A lobby's turn: degrees counter-clockwise from above, about the plan point `pivot`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Turn {
    /// The turn, degrees, on the output lattice.
    pub deg: f64,
    /// The pivot (plan x, y), on the output lattice when the turn isn't 0.
    pub pivot: Vec2,
}

impl Turn {
    /// No turn, about `pivot`.
    pub fn none(pivot: Vec2) -> Self {
        Self { deg: 0.0, pivot }
    }

    /// The turn that squares a lobby to a tower turned `yaw_deg`: the yaw reduced to (-45, 45] degrees, about `pivot`;
    /// both snapped to the output lattice, so the parts turn by the values the row writes. A tower whose yaw is a whole
    /// number of quarter turns gives no turn, and its pivot stays as given.
    pub fn square(yaw_deg: f64, pivot: Vec2, tag: PieceTag) -> Result<Self, LowerError> {
        let bad = |_| LowerError::Unmapped { tag, why: NOT_FINITE };
        let mut deg = yaw_deg.rem_euclid(QUARTER);
        if deg > EIGHTH {
            deg -= QUARTER;
        }
        let deg = snap(deg).map_err(bad)?;
        if deg == 0.0 {
            return Ok(Self::none(pivot));
        }
        Ok(Self {
            deg,
            pivot: Vec2::new(snap(pivot.x).map_err(bad)?, snap(pivot.y).map_err(bad)?),
        })
    }

    /// Whether it turns anything.
    pub fn is_turned(&self) -> bool {
        self.deg != 0.0
    }

    /// The plan rotation.
    fn rotation(&self) -> Mat3 {
        row_rotation(RowAngles {
            yaw: self.deg,
            pitch: 0.0,
            roll: 0.0,
        })
    }

    /// A plan direction turned (its z kept).
    pub fn dir(&self, d: Vec3) -> Vec3 {
        if !self.is_turned() {
            return d;
        }
        self.rotation() * d
    }

    /// A plan point turned about the pivot (its z kept).
    pub fn point(&self, p: Vec3) -> Vec3 {
        if !self.is_turned() {
            return p;
        }
        let pivot = self.pivot.at_z(p.z);
        pivot + self.rotation() * (p - pivot)
    }

    /// A plan point (x, y) turned about the pivot.
    pub fn plan(&self, p: Vec2) -> Vec2 {
        self.point(p.at_z(0.0)).plan()
    }

    /// A part turned about the pivot: its centre and its axes.
    pub fn row(&self, part: &mut PartRow) {
        if !self.is_turned() {
            return;
        }
        let [yaw, pitch, roll] = part.angles;
        let a = rotation_angles(&(self.rotation() * row_rotation(RowAngles { yaw, pitch, roll })));
        part.angles = [a.yaw, a.pitch, a.roll];
        part.centre = self.point(part.centre);
    }

    /// A light's place turned about the pivot.
    pub fn light(&self, light: &mut GameLight) {
        light.at = self.point(light.at);
    }
}
