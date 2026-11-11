//! The rig's names, decisions and detail the envelopes read, under their Python names. Studs throughout.

use seoul_core::facts::tower_key::TowerKey;

/// Decimals kept on every stud value of the Rig table (`seoul_production.PRECISION`).
pub const PRECISION: i32 = 3;

/// The archive roles read (`seoul_production.Role`): the portal footings.
pub const ROLE_FOOTING: &str = "portal_footing";
/// The portal columns (`Role.MEGACOLUMN`).
pub const ROLE_MEGACOLUMN: &str = "portal_column";
/// The collecting beams (`Role.COLLECTOR`).
pub const ROLE_COLLECTOR: &str = "portal_collecting_beam";
/// The roles whose archive size reads y before x (`seoul_production.SIZE_YX_ROLES`: `Role.PAD`, `Role.PLINTH`); a box
/// of these roles has its size swapped into its own axes (`_own_axes`).
pub const SIZE_YX_ROLES: [&str; 2] = ["independent_foundation", "compound_plinth"];

/// Answer 137: NEEDLE's and GUST's collecting beams go (`seoul_production_rigtable.DROPPED_BEAMS`).
pub const DROPPED_BEAMS: [&str; 2] = [
    "rigging.portal_collecting_beam.001",
    "rigging.portal_collecting_beam.003",
];
/// The members standing exposed in front of a tower's glass, each with that tower's key
/// (`seoul_production_rigtable.EXPOSED`: SKY GATE's column 003 and its collecting beam, answers 117 and 137).
pub const EXPOSED: [(&str, TowerKey); 2] = [
    ("rigging.portal_column.003", TowerKey::SkyGate),
    ("rigging.portal_collecting_beam.002", TowerKey::SkyGate),
];

// `seoul_production_rig.py`'s detail (its "the detail" block).
/// Plan z is measured from the street, so the street is 0: the columns' grade (`STREET_Z`).
pub const STREET_Z: f64 = 0.0;
/// The column base plate's reach past each column face (`BASE_PLATE_MARGIN`).
pub const BASE_PLATE_MARGIN: f64 = 2.4;
/// The base plate's thickness (`BASE_PLATE_T`).
pub const BASE_PLATE_T: f64 = 0.6;
/// Anchor bolts' height above the base plate (`ANCHOR_PROUD`).
pub const ANCHOR_PROUD: f64 = 1.0;
/// Anchor nuts' diameter (`ANCHOR_NUT_D`).
pub const ANCHOR_NUT_D: f64 = 0.9;
/// Anchor nuts' height (`ANCHOR_NUT_H`).
pub const ANCHOR_NUT_H: f64 = 0.4;
/// Base stiffeners' reach out from the face (`STIFF_OUT`).
pub const STIFF_OUT: f64 = 2.0;
/// Base stiffeners' height (`STIFF_H`).
pub const STIFF_H: f64 = 4.5;
/// Splice bands' proud of the face (`SPLICE_T`).
pub const SPLICE_T: f64 = 0.4;
/// Splice bolts' length (`SPLICE_BOLT_L`).
pub const SPLICE_BOLT_L: f64 = 0.3;
/// The cap plate's overhang (`CAP_OVERHANG`).
pub const CAP_OVERHANG: f64 = 0.6;
/// The cap plate's thickness (`CAP_T`).
pub const CAP_T: f64 = 0.8;
/// A beam end this near a column's centre in plan stands on it; a head this short is none (`HEAD_TOL`).
pub const HEAD_TOL: f64 = 1e-3;
/// The Tower white column corner strips' square section (`LIT_W`).
pub const LIT_W: f64 = 0.3;
/// Collecting beams: flange plates' reach past each side face and their thickness (`FLANGE_OUT`, `FLANGE_T`).
pub use seoul_core::consts::production::{FLANGE_OUT, FLANGE_T};

/// How far a column's shaft detail stands proud of its faces: the splice bands with their bolts, the corner strips
/// (centred on the corners), the cap plate's overhang (`COLUMN_PROUD`).
pub const COLUMN_PROUD: f64 = (SPLICE_T + SPLICE_BOLT_L).max(LIT_W / 2.0).max(CAP_OVERHANG);
/// The column foot's reach past each face: the base plate, the stiffeners, the outer anchor nuts (`FOOT_REACH`).
pub const FOOT_REACH: f64 = BASE_PLATE_MARGIN
    .max(STIFF_OUT)
    .max(BASE_PLATE_MARGIN / 2.0 + ANCHOR_NUT_D / 2.0);
/// The column foot's height above the street: the plate and the tallest thing standing on it (`FOOT_H`).
pub const FOOT_H: f64 = BASE_PLATE_T + STIFF_H.max(ANCHOR_PROUD).max(ANCHOR_NUT_H);

/// The exposed tower for a member id, when it is exposed.
#[must_use]
pub fn exposed(id: &str) -> Option<TowerKey> {
    EXPOSED.iter().find(|(e, _)| *e == id).map(|&(_, k)| k)
}
