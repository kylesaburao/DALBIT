//! The Kit values the evaluator reads (`seoul_towerkit_values.py`'s `kit` and `kit_int` over `Kit.SeoulTowerKit`, and
//! `seoul_towers_values.SET`, `Kit.Detail.COPLANAR_SET`), read through the kit crate into seoul-core's [`FaceKit`],
//! which a spec carries (`TowerStoneSpec::kit`); the node that makes a spec fingerprints [`KIT_PATHS`].

use kit::Kit;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::consts::towers::BAND_H_KEY;
use seoul_core::facts::stone::FaceKit;

use crate::eave::EaveLaw;
use crate::error::{Result, TowerKitError};

pub use seoul_core::consts::towers::KIT_TABLE;

/// `Kit.SeoulTowerKit.BAND_H`: the band's height (seoul-core's key).
pub const BAND_H: &str = BAND_H_KEY;
/// `Kit.SeoulTowerKit.BAND_PROUD`: the band's face this far proud of the stone.
pub const BAND_PROUD: &str = "BAND_PROUD";
/// `Kit.SeoulTowerKit.BAND_LIFT`: a band corner lifts this much.
pub const BAND_LIFT: &str = "BAND_LIFT";
/// `Kit.SeoulTowerKit.BAND_LIFT_RUN`: over this run before the corner.
pub const BAND_LIFT_RUN: &str = "BAND_LIFT_RUN";
/// `Kit.SeoulTowerKit.BAND_TIP`: the band's extra projection at a corner's vertex.
pub const BAND_TIP: &str = "BAND_TIP";
/// `Kit.SeoulTowerKit.EAVE_SEGS` (a count): straight segments per side of a corner.
pub const EAVE_SEGS: &str = "EAVE_SEGS";
/// `Kit.SeoulTowerKit.GLASS_SET`: the glass this far behind the pier face (a slot's recess depth).
pub const GLASS_SET: &str = "GLASS_SET";
/// `Kit.SeoulTowerKit.PIER_SLOTS` (a count): a pier is this many slots wide.
pub const PIER_SLOTS: &str = "PIER_SLOTS";
/// `Kit.SeoulTowerKit.SLOT_W`: a slot's width.
pub const SLOT_W: &str = "SLOT_W";

/// Every Kit path [`face_kit`] reads, in field order.
pub const KIT_PATHS: [[&str; 2]; 10] = [
    [KIT_TABLE, BAND_H],
    [KIT_TABLE, BAND_PROUD],
    [KIT_TABLE, BAND_LIFT],
    [KIT_TABLE, BAND_LIFT_RUN],
    [KIT_TABLE, BAND_TIP],
    [KIT_TABLE, EAVE_SEGS],
    [KIT_TABLE, GLASS_SET],
    [KIT_TABLE, PIER_SLOTS],
    [KIT_TABLE, SLOT_W],
    COPLANAR_SET_PATH,
];

fn count(kit: &Kit, path: [&str; 2]) -> Result<u32> {
    let value = kit.number(&path)?;
    if value.fract() != 0.0 || value < 0.0 || value > f64::from(u32::MAX) {
        return Err(TowerKitError::KitCount {
            name: path.join("."),
            value,
        });
    }
    // The checks above make the value a whole number in u32's range, so the cast is exact.
    Ok(value as u32)
}

/// The values from Kit, as a spec carries them (`TowerStoneSpec::kit`).
pub fn face_kit(kit: &Kit) -> Result<FaceKit> {
    let [h, proud, lift, run, tip, segs, glass, piers, slot, set] = KIT_PATHS;
    Ok(FaceKit {
        band_h: kit.number(&h)?,
        band_proud: kit.number(&proud)?,
        band_lift: kit.number(&lift)?,
        band_lift_run: kit.number(&run)?,
        band_tip: kit.number(&tip)?,
        eave_segs: count(kit, segs)?,
        glass_set: kit.number(&glass)?,
        pier_slots: count(kit, piers)?,
        slot_w: kit.number(&slot)?,
        set: kit.number(&set)?,
    })
}

/// The band's eave preset (`seoul_towerkit_band.band_eave`).
#[must_use]
pub fn band_law(kit: &FaceKit) -> EaveLaw {
    EaveLaw {
        h: kit.band_h,
        proj: kit.band_proud,
        lift: kit.band_lift,
        run: kit.band_lift_run,
        tip: kit.band_tip,
        segs: kit.eave_segs,
    }
}
