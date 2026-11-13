//! [`PartRow`]: one lowered part, owned, as `seoul_core`'s row writer takes it ([`PartRow::write`]), with its source.

use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape};

use crate::lower::error::{LowerError, Result};
use crate::lower::limits::{MAX_PART, MIN_THICKNESS};
use crate::lower::solid::Solid;
use crate::study::PieceTag;

/// One lowered part: its shape, centre (plan, z above the street), sizes and row angles, its finish and the piece it
/// lowers. Its flags, Meta row and model are the element's to choose when it writes the row ([`PartRow::write`]).
#[derive(Clone, Debug, PartialEq)]
pub struct PartRow {
    /// Box or wedge.
    pub shape: Shape,
    /// The centre.
    pub centre: Vec3,
    /// The sizes (sx, sy, sz).
    pub size: Vec3,
    /// Yaw, pitch and roll, degrees (the rows' transform).
    pub angles: [f64; 3],
    /// The finish.
    pub finish: FinishKey,
    /// The study piece it lowers.
    pub tag: PieceTag,
}

impl PartRow {
    /// The row of a solid, checked against the part limits: none thinner than [`MIN_THICKNESS`], none longer than
    /// [`MAX_PART`].
    pub fn of(solid: &Solid, finish: &FinishKey, tag: PieceTag) -> Result<Self> {
        Self::with_floor(solid, finish, tag, MIN_THICKNESS)
    }

    /// The row of a solid, none thinner than `floor` and none longer than [`MAX_PART`]: the study's lowering takes
    /// [`MIN_THICKNESS`] ([`PartRow::of`]), the fit-out's pieces their own floor (`game::fitout::pieces`).
    pub fn with_floor(solid: &Solid, finish: &FinishKey, tag: PieceTag, floor: f64) -> Result<Self> {
        let [sx, sy, sz] = solid.size;
        let thinnest = sx.min(sy).min(sz);
        if thinnest.is_nan() || thinnest < floor {
            return Err(LowerError::Thin { tag, size: thinnest });
        }
        let longest = sx.max(sy).max(sz);
        if longest > MAX_PART {
            return Err(LowerError::Long { tag, size: longest });
        }
        Ok(Self {
            shape: solid.shape,
            centre: solid.centre,
            size: Vec3::new(sx, sy, sz),
            angles: solid.angles(),
            finish: finish.clone(),
            tag,
        })
    }

    /// Writes it into `w` with the element's Meta row, flags and model (the row takes its finish key's text), giving
    /// the part's index in the element.
    pub fn write(&self, w: &mut ElementWriter, meta: u32, flags: &str, model: Ref) -> seoul_core::error::Result<u32> {
        let finish = self.finish.to_string();
        w.part(&PartSpec {
            shape: self.shape,
            centre: self.centre,
            size: self.size,
            angles: self.angles,
            finish: &finish,
            meta,
            flags,
            model,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lower::solid::cuboid;
    use crate::names::{Builder, Helper};

    /// Below a floor by this.
    const UNDER: f64 = 1e-3;

    /// A unit box `t` thick.
    fn slab(t: f64) -> Solid {
        cuboid(Vec3::ZERO, Vec3::X, Vec3::Y, [1.0, 1.0, t])
    }

    fn tag() -> PieceTag {
        PieceTag {
            builder: Builder::Gust,
            helper: Helper::Inline,
            site: 1,
            call: 1,
        }
    }

    /// Catches the study's lowering taking a thinner part than its floor, or `with_floor` ignoring its own.
    #[test]
    fn the_lowering_keeps_its_floor_and_a_floor_of_its_own_holds() {
        let finish = FinishKey::parse("P:Oak").unwrap();
        assert!(PartRow::of(&slab(MIN_THICKNESS), &finish, tag()).is_ok());
        assert!(matches!(
            PartRow::of(&slab(MIN_THICKNESS - UNDER), &finish, tag()),
            Err(LowerError::Thin { .. })
        ));
        let floor = MIN_THICKNESS / 2.0;
        assert!(PartRow::with_floor(&slab(floor), &finish, tag(), floor).is_ok());
        assert!(PartRow::with_floor(&slab(floor - UNDER), &finish, tag(), floor).is_err());
    }
}
