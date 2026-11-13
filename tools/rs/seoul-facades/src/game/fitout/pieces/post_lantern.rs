//! The post lantern (`StreetKit.luau` `lantern`, the street's seokdeung lantern): a dark stone footing, a stone shaft
//! with a brass band under its cap, and the house's seokdeung ([`super::seokdeung`]) on the cap, its fire at a
//! standing head's height, with the seokdeung's `Seokdeung` light. Its pedestal's sizes are the street's, from the
//! generated ground district (`studio/context/DistrictPlan.luau`, `GROUND.street.D.lantern`, written by
//! `district_plan.py`'s `STREET`), not Kit: [`PostLanternValues::read`] takes that module beside Kit. The house's
//! fire also lights at the street lamps' hour (`Kit.dayNight` with the `StreetLamp` kind), which a piece's light row
//! can't name; its `Seokdeung` kind keeps its own.

use cache::{Fingerprint, FingerprintBuilder};
use kit::Kit;
use seoul_core::finishes::FinishKey;

use super::lights::square;
use super::seokdeung::{SeokdeungFinish, lay_seokdeung};
use super::{Frame, HALF, Layer, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::study::PieceTag;

/// The ground district's generated module, repo-relative, for [`Kit::load_module`].
pub const DISTRICT_PATH: &str = "studio/context/DistrictPlan.luau";
/// Its name in Kit's messages.
pub const DISTRICT_NAME: &str = "DistrictPlan";
/// The fingerprint domain of the post lantern's values.
const DOMAIN: &str = "seoul-facades.game.fitout.pieces.post_lantern";
/// `DistrictPlan.GROUND.street.D.lantern`'s path.
const LANTERN: [&str; 4] = ["GROUND", "street", "D", "lantern"];
/// Its keys.
const FOOT: &str = "foot";
const FOOT_H: &str = "foot_h";
const SHAFT: &str = "shaft";
const CAP: &str = "cap";
const CAP_T: &str = "cap_t";
const BAND: &str = "band";
/// `Kit.Plan.AVATAR_H` and `Kit.Detail.RECESS`.
const AVATAR_H: [&str; 2] = ["Plan", "AVATAR_H"];
const RECESS: [&str; 2] = ["Detail", "RECESS"];
/// The band stands proud on both sides of its shaft.
const SIDES: f64 = 2.0;

/// The post lantern's pedestal values (studs): the street's, and Kit's head height and recess.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PostLanternValues {
    /// `lantern.foot`: the footing's side.
    pub foot: f64,
    /// `lantern.foot_h`: its height.
    pub foot_h: f64,
    /// `lantern.shaft`: the shaft's side.
    pub shaft: f64,
    /// `lantern.cap`: the cap's side.
    pub cap: f64,
    /// `lantern.cap_t`: its thickness.
    pub cap_t: f64,
    /// `lantern.band`: the brass band's height under the cap.
    pub band: f64,
    /// `Kit.Plan.AVATAR_H`: a standing head's height, the fire's middle.
    pub avatar_h: f64,
    /// `Kit.Detail.RECESS`: the band's stand proud of the shaft.
    pub recess: f64,
}

impl PostLanternValues {
    /// Reads them from `district` (the module at [`DISTRICT_PATH`]) and `kit`, with the fingerprint of their text.
    pub fn read(kit: &Kit, district: &Kit) -> std::result::Result<(Self, Fingerprint), kit::KitError> {
        let [a, b, c, d] = LANTERN;
        let street = |key: &'static str| [a, b, c, d, key];
        let mut print = FingerprintBuilder::new(DOMAIN);
        for key in [FOOT, FOOT_H, SHAFT, CAP, CAP_T, BAND] {
            print = print.fingerprint(&district.fingerprint(&street(key))?);
        }
        for path in &[AVATAR_H, RECESS] {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let values = Self {
            foot: district.number(&street(FOOT))?,
            foot_h: district.number(&street(FOOT_H))?,
            shaft: district.number(&street(SHAFT))?,
            cap: district.number(&street(CAP))?,
            cap_t: district.number(&street(CAP_T))?,
            band: district.number(&street(BAND))?,
            avatar_h: kit.number(&AVATAR_H)?,
            recess: kit.number(&RECESS)?,
        };
        Ok((values, print.finish()))
    }
}

/// The post lantern's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct PostLanternFinish {
    /// The footing (the house's `BlackStone`).
    pub foot: FinishKey,
    /// The band (`Brass`).
    pub band: FinishKey,
    /// The seokdeung's; its stone is also the shaft's and the cap's (`Kit.Finish.Seokdeung`).
    pub seokdeung: SeokdeungFinish,
}

/// The cap's top over the floor: where the seokdeung on it puts its fire's middle at [`PostLanternValues::avatar_h`].
pub fn cap_top(v: &PieceValues, post: &PostLanternValues) -> f64 {
    let s = &v.seokdeung;
    post.avatar_h - (s.shaft_top + s.deck_t + s.box_h * HALF)
}

/// A post lantern (`StreetKit.luau` `lantern`) on the frame's origin: a [`PostLanternValues::foot`] footing
/// [`PostLanternValues::foot_h`] high; the [`PostLanternValues::shaft`] shaft up to the cap, with a brass band
/// [`PostLanternValues::band`] high under it, [`PostLanternValues::recess`] proud; the [`PostLanternValues::cap`] cap,
/// its top at [`cap_top`]; on it the house's seokdeung at its house base ([`super::SeokdeungValues::side`]), its
/// `Seokdeung` light in its core. Fifteen parts, the seokdeung's core lit decor and the rest solid.
pub fn post_lantern(
    frame: &Frame,
    finish: &PostLanternFinish,
    v: &PieceValues,
    post: &PostLanternValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let mut lay = Layer::new(frame, source, v);
    let stone = &finish.seokdeung.stone;
    let z_top = cap_top(v, post);
    let z_cap = z_top - post.cap_t;
    square(&mut lay, post.foot, 0.0, post.foot_h, &finish.foot, SOLID)?;
    square(&mut lay, post.shaft, post.foot_h, z_cap, stone, SOLID)?;
    let band = post.shaft + SIDES * post.recess;
    square(&mut lay, band, z_cap - post.band, z_cap, &finish.band, SOLID)?;
    square(&mut lay, post.cap, z_cap, z_top, stone, SOLID)?;
    lay_seokdeung(&mut lay, v.seokdeung.side, z_top, z_top, &finish.seokdeung, v)?;
    Ok(lay.finish())
}
