//! The slat screen (`Fitout.luau` `slatScreen`): a slatted screen on a plinth, in a frame of shared corners.

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;

use super::{Frame, HALF, Layer, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::study::PieceTag;

/// `Kit.Plan.HWA_SCREEN_T`.
const SCREEN_T: [&str; 2] = ["Plan", "HWA_SCREEN_T"];
/// `Kit.Detail.MULLION`.
const MULLION: [&str; 2] = ["Detail", "MULLION"];
/// `Kit.Detail.SLAT_PITCH`.
const SLAT_PITCH: [&str; 2] = ["Detail", "SLAT_PITCH"];
/// `Kit.Detail.SLAT_W`.
const SLAT_W: [&str; 2] = ["Detail", "SLAT_W"];
/// `Kit.Detail.SLAT_T`.
const SLAT_T: [&str; 2] = ["Detail", "SLAT_T"];

/// The slat screen's values, studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SlatScreenValues {
    /// `Plan.HWA_SCREEN_T`: the screen's thickness.
    pub t: f64,
    /// `Detail.MULLION`: the frame members' face width.
    pub mullion: f64,
    /// `Detail.SLAT_PITCH`: the slats' pitch, about.
    pub pitch: f64,
    /// `Detail.SLAT_W`: a slat's width.
    pub slat_w: f64,
    /// `Detail.SLAT_T`: a slat's depth.
    pub slat_t: f64,
}

impl SlatScreenValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        for path in [SCREEN_T, MULLION, SLAT_PITCH, SLAT_W, SLAT_T] {
            print = print.fingerprint(&kit.fingerprint(&path)?);
        }
        let values = Self {
            t: kit.number(&SCREEN_T)?,
            mullion: kit.number(&MULLION)?,
            pitch: kit.number(&SLAT_PITCH)?,
            slat_w: kit.number(&SLAT_W)?,
            slat_t: kit.number(&SLAT_T)?,
        };
        Ok((values, print))
    }
}

/// The slat screen's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct SlatScreenFinish {
    /// The plinth.
    pub plinth: FinishKey,
    /// The frame's four members.
    pub frame: FinishKey,
    /// The slats.
    pub slat: FinishKey,
}

/// A slat screen (`Fitout.luau` `slatScreen`), `length` along local x centred on the frame's origin, its centre plane
/// at local y = 0 and [`SlatScreenValues::t`] thick across it, from the floor to `height`: a plinth
/// [`PieceValues::kick_h`] high set back [`PieceValues::kick_d`] at its ends and faces; above it a frame of
/// [`SlatScreenValues::mullion`] members the screen's thickness deep from its shared corners (`Kit.trimFrame`: the sill
/// and head run the whole length, the posts stand between them); and in it slats [`SlatScreenValues::slat_w`] wide and
/// [`SlatScreenValues::slat_t`] deep about [`SlatScreenValues::pitch`] apart (at least one), from sill to head.
pub fn slat_screen(
    frame: &Frame,
    length: f64,
    height: f64,
    finish: &SlatScreenFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let s = &v.slat_screen;
    let mut lay = Layer::new(frame, source, v);
    let (a0, a1) = (-length * HALF, length * HALF);
    let (face0, face1) = (-s.t * HALF, s.t * HALF);
    let (k, mu) = (v.kick_d, s.mullion);
    let zp = v.kick_h;
    lay.add(
        Vec3::new(a0 + k, face0 + k, 0.0),
        Vec3::new(a1 - k, face1 - k, zp),
        &finish.plinth,
        SOLID,
    )?;
    // The frame's members in `trimFrame`'s order: sill, the far post, head, the near post.
    let members = [
        (a0, a1, zp, zp + mu),
        (a1 - mu, a1, zp + mu, height - mu),
        (a0, a1, height - mu, height),
        (a0, a0 + mu, zp + mu, height - mu),
    ];
    for (x0, x1, z0, z1) in members {
        lay.add(Vec3::new(x0, face0, z0), Vec3::new(x1, face1, z1), &finish.frame, SOLID)?;
    }
    let (b0, b1) = (a0 + mu, a1 - mu);
    let n = slat_count(b1 - b0, s.pitch);
    let (w, d) = (s.slat_w * HALF, s.slat_t * HALF);
    for i in 0..n {
        let a = b0 + (f64::from(i) + HALF) * (b1 - b0) / f64::from(n);
        lay.add(
            Vec3::new(a - w, -d, zp + mu),
            Vec3::new(a + w, d, height - mu),
            &finish.slat,
            SOLID,
        )?;
    }
    Ok(lay.finish())
}

/// The slats about `pitch` apart that fill `span` (`slatScreen`'s rule: as many whole pitches as fit), at least one.
fn slat_count(span: f64, pitch: f64) -> u32 {
    (span / pitch).floor().max(1.0) as u32
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_slat_count_is_the_whole_pitches_and_at_least_one() {
        assert_eq!(slat_count(10.0, 0.8), 12);
        assert_eq!(slat_count(0.5, 0.8), 1);
        assert_eq!(slat_count(1.7, 0.8), 2);
    }
}
