//! The values a tower's stone spec reads besides its form and the rig: the evaluator's [`FaceKit`] (which the spec
//! carries) and the tower's own Kit and Plan values, each read from Kit by path. [`paths`] lists them per tower, and
//! [`SpecValues::from_kit`] reads exactly those, so the node's source fingerprint ([`fingerprint`]) follows each.
//! GUST's street is context_plan's `GROUND_Z` (the `datum` crate's constant: code, under the node's code hash).

use cache::{Fingerprint, FingerprintBuilder};
use kit::Kit;
use seoul_core::consts::kit_refs::SEAM_W_PATH;
use seoul_core::consts::seat::set;
use seoul_core::consts::towers::KIT_TABLE;
use seoul_core::facts::stone::FaceKit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towerkit::values::KIT_PATHS;
use serde::{Deserialize, Serialize};

use crate::context::COLLAR_PROUD_PATH;
use crate::error::Result;
use crate::law::gust::Z_DECK_BOT;
use crate::spec::face::PilasterKit;

/// `Kit.SeoulTowerKit.ROOF_STONE_T`: NEEDLE's roof stone's thickness.
pub const ROOF_STONE_T_PATH: [&str; 2] = [KIT_TABLE, "ROOF_STONE_T"];
/// `Kit.SeoulTowerKit.ROOF_STONE_PROJ`: its projection past the course standing on it.
pub const ROOF_STONE_PROJ_PATH: [&str; 2] = [KIT_TABLE, "ROOF_STONE_PROJ"];
/// `Kit.SeoulTowerKit.ROOF_WRAP_PROJ`: its wrap's projection past a fin's outer line.
pub const ROOF_WRAP_PROJ_PATH: [&str; 2] = [KIT_TABLE, "ROOF_WRAP_PROJ"];
/// `Kit.SeoulTowerKit.PILASTER_COVER`: a pilaster's cover round its column.
pub const PILASTER_COVER_PATH: [&str; 2] = [KIT_TABLE, "PILASTER_COVER"];
/// `Kit.SeoulTowerKit.CAP_T`: a cap stone's thickness (a pilaster's cap).
pub const CAP_T_PATH: [&str; 2] = [KIT_TABLE, "CAP_T"];
/// Plan's `Z_DECK_TOP` scalar (`_P["Z_DECK_TOP"]`, GUST's `JUNCTION_Z1`).
/// Python: `seoul_tower_gust.py:164`.
pub const Z_DECK_TOP: &str = "Z_DECK_TOP";
/// `Kit.Plan.Z_DECK_BOT` (GUST's `JUNCTION_Z0`).
pub const Z_DECK_BOT_PATH: [&str; 2] = [datum::PLAN_FIELD, Z_DECK_BOT];
/// `Kit.Plan.Z_DECK_TOP`.
pub const Z_DECK_TOP_PATH: [&str; 2] = [datum::PLAN_FIELD, Z_DECK_TOP];
/// The domain of a spec's values' fingerprint.
const VALUES_DOMAIN: &str = "seoul.towers.stone_spec.values";

/// NEEDLE's own values (`seoul_tower_needle_plan.proud`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct NeedleValues {
    /// `COLLAR_PROUD`: the collar's ring and fin wraps stand this far out.
    pub collar_proud: f64,
    /// `ROOF_STONE_T`.
    pub roof_stone_t: f64,
    /// `ROOF_STONE_PROJ`.
    pub roof_stone_proj: f64,
    /// `ROOF_WRAP_PROJ`.
    pub roof_wrap_proj: f64,
}

/// GUST's own values (`pilaster_proud`, `zones`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct GustValues {
    /// The pilasters' Kit values.
    pub pilaster: PilasterKit,
    /// `JUNCTION_Z0 = _STREET + _P["Z_DECK_BOT"]`.
    pub junction_z0: f64,
    /// `JUNCTION_Z1 = _STREET + _P["Z_DECK_TOP"]`.
    pub junction_z1: f64,
}

/// A tower's own values.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub enum TowerValues {
    /// `seoul_tower_needle`'s.
    Needle(NeedleValues),
    /// `seoul_tower_gust`'s.
    Gust(GustValues),
    /// `seoul_tower_skygate`'s: its pilaster's.
    SkyGate(PilasterKit),
}

/// Everything a spec reads from Kit and Plan.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct SpecValues {
    /// The evaluator's values, carried by the spec.
    pub face: FaceKit,
    /// The tower's own.
    pub tower: TowerValues,
}

/// The tower's own Kit paths, after [`KIT_PATHS`].
fn own_paths(t: TowerKey) -> &'static [[&'static str; 2]] {
    match t {
        TowerKey::Needle => &[
            COLLAR_PROUD_PATH,
            ROOF_STONE_T_PATH,
            ROOF_STONE_PROJ_PATH,
            ROOF_WRAP_PROJ_PATH,
        ],
        TowerKey::Gust => &[
            PILASTER_COVER_PATH,
            CAP_T_PATH,
            SEAM_W_PATH,
            Z_DECK_BOT_PATH,
            Z_DECK_TOP_PATH,
        ],
        TowerKey::SkyGate => &[PILASTER_COVER_PATH, CAP_T_PATH, SEAM_W_PATH],
    }
}

/// Every Kit path `t`'s spec reads, in order: the evaluator's ([`KIT_PATHS`]), then the tower's own.
#[must_use]
pub fn paths(t: TowerKey) -> Vec<[&'static str; 2]> {
    KIT_PATHS.iter().chain(own_paths(t)).copied().collect()
}

/// The fingerprint of `t`'s values: each of [`paths`] with kit's fingerprint of it.
pub fn fingerprint(t: TowerKey, kit: &Kit) -> Result<Fingerprint> {
    let mut b = FingerprintBuilder::new(VALUES_DOMAIN).str(t.key());
    for path in paths(t) {
        b = b.str(&path.join(".")).fingerprint(&kit.fingerprint(&path)?);
    }
    Ok(b.finish())
}

/// The pilaster values ([`PILASTER_COVER_PATH`], [`CAP_T_PATH`], `SET` from [`SEAM_W_PATH`]).
fn pilaster_kit(kit: &Kit) -> Result<PilasterKit> {
    Ok(PilasterKit {
        cover: kit.number(&PILASTER_COVER_PATH)?,
        cap_t: kit.number(&CAP_T_PATH)?,
        set: set(kit.number(&SEAM_W_PATH)?),
    })
}

impl SpecValues {
    /// `t`'s values from Kit ([`paths`]).
    pub fn from_kit(t: TowerKey, kit: &Kit) -> Result<Self> {
        let tower = match t {
            TowerKey::Needle => TowerValues::Needle(NeedleValues {
                collar_proud: kit.number(&COLLAR_PROUD_PATH)?,
                roof_stone_t: kit.number(&ROOF_STONE_T_PATH)?,
                roof_stone_proj: kit.number(&ROOF_STONE_PROJ_PATH)?,
                roof_wrap_proj: kit.number(&ROOF_WRAP_PROJ_PATH)?,
            }),
            TowerKey::Gust => {
                let street = -datum::GROUND_Z;
                TowerValues::Gust(GustValues {
                    pilaster: pilaster_kit(kit)?,
                    junction_z0: street + kit.number(&Z_DECK_BOT_PATH)?,
                    junction_z1: street + kit.number(&Z_DECK_TOP_PATH)?,
                })
            }
            TowerKey::SkyGate => TowerValues::SkyGate(pilaster_kit(kit)?),
        };
        Ok(Self {
            face: seoul_towerkit::face_kit(kit)?,
            tower,
        })
    }
}
