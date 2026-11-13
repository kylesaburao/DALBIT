//! The table lamp (`Fitout.luau` `lamp` with `kind = "brass"`, `detailedLamp`'s square kind): a foot plate, a stem with
//! a collar, the shade with the lamp's `Lamp` light in it, a cap and a finial, all decor and square on one upright
//! axis; the shade casts no shadow, so as not to box its light in.

use cache::FingerprintBuilder;
use kit::Kit;
use seoul_core::finishes::FinishKey;

use super::lights::{KitLight, hang, square};
use super::{DECOR, Frame, Layer, PROP, PieceOut, PieceValues};
use crate::Result;
use crate::study::PieceTag;

/// The light kind in the shade (`Kit.Light.Lamp`).
const KIND: &str = "Lamp";
/// `Kit.Detail.LAMP_*` and `COLLAR_H`.
const BASE: [&str; 2] = ["Detail", "LAMP_BASE"];
const BASE_H: [&str; 2] = ["Detail", "LAMP_BASE_H"];
const SHADE: [&str; 2] = ["Detail", "LAMP_SHADE"];
const SHADE_H: [&str; 2] = ["Detail", "LAMP_SHADE_H"];
const STEM: [&str; 2] = ["Detail", "LAMP_STEM"];
const FOOT_T: [&str; 2] = ["Detail", "LAMP_FOOT_T"];
const CAP_T: [&str; 2] = ["Detail", "LAMP_CAP_T"];
const FINIAL: [&str; 2] = ["Detail", "LAMP_FINIAL"];
const COLLAR_H: [&str; 2] = ["Detail", "COLLAR_H"];
/// A collar stands proud on both sides of its stem.
const SIDES: f64 = 2.0;

/// The table lamp's values (`Kit.Detail`), studs, and its light.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TableLampValues {
    /// `LAMP_BASE`: the foot plate's side.
    pub base: f64,
    /// `LAMP_BASE_H`: the shade's bottom over the lamp's foot.
    pub base_h: f64,
    /// `LAMP_SHADE`: the shade's side.
    pub shade: f64,
    /// `LAMP_SHADE_H`: the shade's height.
    pub shade_h: f64,
    /// `LAMP_STEM`: the stem's and the finial's side.
    pub stem: f64,
    /// `LAMP_FOOT_T`: the foot plate's thickness.
    pub foot_t: f64,
    /// `LAMP_CAP_T`: the cap's thickness.
    pub cap_t: f64,
    /// `LAMP_FINIAL`: the finial's height.
    pub finial: f64,
    /// `COLLAR_H`: the collar's height.
    pub collar_h: f64,
    /// The shade's light.
    pub light: KitLight,
}

impl TableLampValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        let paths = [BASE, BASE_H, SHADE, SHADE_H, STEM, FOOT_T, CAP_T, FINIAL, COLLAR_H];
        for path in &paths {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let (light, print) = KitLight::read(kit, KIND, print)?;
        let values = Self {
            base: kit.number(&BASE)?,
            base_h: kit.number(&BASE_H)?,
            shade: kit.number(&SHADE)?,
            shade_h: kit.number(&SHADE_H)?,
            stem: kit.number(&STEM)?,
            foot_t: kit.number(&FOOT_T)?,
            cap_t: kit.number(&CAP_T)?,
            finial: kit.number(&FINIAL)?,
            collar_h: kit.number(&COLLAR_H)?,
            light,
        };
        Ok((values, print))
    }
}

/// The table lamp's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct TableLampFinish {
    /// The foot, stem, collar, cap and finial (the house's `Brass`).
    pub metal: FinishKey,
    /// The shade (the house's `Upholstery`).
    pub shade: FinishKey,
}

/// A table lamp (`Fitout.luau` `detailedLamp`, its square kind) standing on the frame's origin (on a table top: the
/// frame's floor is the top's height): a foot plate [`TableLampValues::base`] square and
/// [`TableLampValues::foot_t`] thick; a [`TableLampValues::stem`] stem up to [`TableLampValues::base_h`] with a collar
/// [`PieceValues::collar_d`] proud round its top; the [`TableLampValues::shade`] shade, carrying the `Lamp` light; a
/// cap and a stem-square finial. Six parts, all decor, the shade casting no shadow.
pub fn table_lamp(frame: &Frame, finish: &TableLampFinish, v: &PieceValues, source: PieceTag) -> Result<PieceOut> {
    let t = &v.table_lamp;
    let mut lay = Layer::new(frame, source, v);
    let metal = &finish.metal;
    let z_shade = t.base_h;
    let z_cap = z_shade + t.shade_h;
    let z_finial = z_cap + t.cap_t;
    square(&mut lay, t.base, 0.0, t.foot_t, metal, DECOR)?;
    square(&mut lay, t.stem, t.foot_t, z_shade, metal, DECOR)?;
    let collar = t.stem + SIDES * v.collar_d;
    square(&mut lay, collar, z_shade - t.collar_h, z_shade, metal, DECOR)?;
    let shade = square(&mut lay, t.shade, z_shade, z_cap, &finish.shade, PROP)?;
    hang(&mut lay, &t.light, shade);
    square(&mut lay, t.shade, z_cap, z_finial, metal, DECOR)?;
    square(&mut lay, t.stem, z_finial, z_finial + t.finial, metal, DECOR)?;
    Ok(lay.finish())
}
