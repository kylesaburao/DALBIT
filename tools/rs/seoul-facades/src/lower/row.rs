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
        Self::of_min(solid, finish, tag, MIN_THICKNESS)
    }

    /// [`PartRow::of`] with the caller's thinnest part `min` in place of [`MIN_THICKNESS`]: the fit-out's constructor,
    /// whose minimum is `Kit.Detail.COPLANAR_SET` (brief 66: GUST's interior fit-out, the hall's 0.1 floor, courses and
    /// bed edges among it), read from Kit by the caller. Every other caller goes through [`PartRow::of`], unchanged.
    pub fn of_min(solid: &Solid, finish: &FinishKey, tag: PieceTag, min: f64) -> Result<Self> {
        let [sx, sy, sz] = solid.size;
        let thinnest = sx.min(sy).min(sz);
        if thinnest.is_nan() || thinnest < min {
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

    /// Writes it as a ring, its bore `inner` across (`ElementWriter::ring`), as [`PartRow::write`] writes any other.
    pub fn write_ring(
        &self,
        w: &mut ElementWriter,
        meta: u32,
        flags: &str,
        model: Ref,
        inner: f64,
    ) -> seoul_core::error::Result<u32> {
        let finish = self.finish.to_string();
        w.ring(
            &PartSpec {
                shape: self.shape,
                centre: self.centre,
                size: self.size,
                angles: self.angles,
                finish: &finish,
                meta,
                flags,
                model,
            },
            inner,
        )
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
