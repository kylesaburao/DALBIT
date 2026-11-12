//! A kit tower's stone spec (`seoul_towerkit_spec.TowerSpec`'s stone part: the node `seoul.towers.stone_spec.<Tower>`):
//! what the face query reads to give the tower's outermost built stone at any height. Data only; `seoul-towerkit`
//! evaluates it.
//!
//! Left out of the Python's `TowerSpec`: `pattern` and `cuts`. The Roof-first readers evaluate the designed stone
//! (`face_section(..., cuts=False)`), which never reads them.
//!
//! The proud solids' outlines are closed laws, not closures: [`ProudLaw::Fixed`] for every solid whose outlines don't
//! change with z (each collar, NEEDLE's roof stones, GUST's and SKY GATE's pilasters) and [`ProudLaw::NeedleFin`] for
//! NEEDLE's fins (`seoul_tower_needle_plan.fin_outline`), the one law that varies with z.
//!
//! The spec carries the Kit values its evaluator reads ([`FaceKit`]), so a reader's fingerprint follows them.
//!
//! Units: plan studs, z above the street; outlines counter-clockwise. Every number is a raw `f64`.

use geom::Vec2;
use serde::{Deserialize, Serialize};

use super::form::{Outline, PlacedForm};
use super::tower_key::TowerKey;

/// A proud solid's kind (`seoul_towerkit_spec.PROUD_KINDS`, the face query's edge kinds for it).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum ProudKind {
    /// `EDGE_BAND`: a band-like solid (NEEDLE's roof stones).
    Band,
    /// `EDGE_FIN`: a fin or a pilaster.
    Fin,
    /// `EDGE_COLLAR`: a collar; the face query adds its eave from its `z1`.
    Collar,
}

/// A proud solid's plan outlines as a function of z.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub enum ProudLaw {
    /// The same outlines at every height the solid holds.
    Fixed(Vec<Outline>),
    /// NEEDLE's fin `k` (`seoul_tower_needle_plan._fin_outlines`): `[fin_outline(centre, bearing, k, z)]`.
    NeedleFin {
        /// NEEDLE's placed centre (f64 plan studs).
        centre: Vec2,
        /// NEEDLE's bearing (f64 plan degrees).
        bearing: f64,
        /// The fin's index in `seoul_tower_needle_spec.FIN_TOPS`.
        k: usize,
    },
}

/// A solid standing proud of the form, holding `z0 <= z < z1` (`seoul_towerkit_spec.Proud`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Proud {
    /// Its kind.
    pub kind: ProudKind,
    /// Its foot (f64 studs).
    pub z0: f64,
    /// Its top (f64 studs).
    pub z1: f64,
    /// Its outlines' law.
    pub law: ProudLaw,
}

impl Proud {
    /// Whether the solid holds `z` (`z0 <= z < z1`).
    #[must_use]
    pub fn holds(&self, z: f64) -> bool {
        self.z0 <= z && z < self.z1
    }
}

/// A height range whose rhythm keeps every `keep_every`-th pier (`seoul_towerkit_spec.Zone`), holding `z0 <= z < z1`.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Zone {
    /// Its foot (f64 studs).
    pub z0: f64,
    /// Its top (f64 studs).
    pub z1: f64,
    /// Which piers stand (1 keeps every pier).
    pub keep_every: u32,
}

impl Zone {
    /// Whether the zone holds `z` (`z0 <= z < z1`).
    #[must_use]
    pub fn holds(&self, z: f64) -> bool {
        self.z0 <= z && z < self.z1
    }
}

/// The Kit values the face query, the eave and the fins read (`seoul_towerkit_values.py`'s `kit` and `kit_int` over
/// `Kit.SeoulTowerKit`, and `seoul_towers_values.SET`, `Kit.Detail.COPLANAR_SET`); `seoul-towerkit` reads them from Kit.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct FaceKit {
    /// `BAND_H`.
    pub band_h: f64,
    /// `BAND_PROUD`.
    pub band_proud: f64,
    /// `BAND_LIFT`.
    pub band_lift: f64,
    /// `BAND_LIFT_RUN`.
    pub band_lift_run: f64,
    /// `BAND_TIP`.
    pub band_tip: f64,
    /// `EAVE_SEGS`.
    pub eave_segs: u32,
    /// `GLASS_SET` (`seoul_towerkit_face.RECESS_DEPTH`).
    pub glass_set: f64,
    /// `PIER_SLOTS`.
    pub pier_slots: u32,
    /// `SLOT_W`.
    pub slot_w: f64,
    /// `seoul_towers_values.SET` (`Kit.Detail.COPLANAR_SET`).
    pub set: f64,
}

impl FaceKit {
    /// `seoul_towerkit_rhythm.PIER_W`: `PIER_SLOTS * SLOT_W`.
    #[must_use]
    pub fn pier_w(&self) -> f64 {
        f64::from(self.pier_slots) * self.slot_w
    }

    /// `seoul_towerkit_rhythm.PITCH`: `SLOT_W + PIER_W`.
    #[must_use]
    pub fn pitch(&self) -> f64 {
        self.slot_w + self.pier_w()
    }
}

/// A kit tower's stone spec.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct TowerStoneSpec {
    /// The tower.
    pub key: TowerKey,
    /// Its placed form.
    pub form: PlacedForm,
    /// Each band's top z, ascending (f64 studs): a band spans `top - BAND_H` to `top`.
    pub bands: Vec<f64>,
    /// The collar's heights `(z0, z1)`, or `None` (f64 studs).
    pub collar: Option<(f64, f64)>,
    /// The proud solids, in the tower module's order (the face query's owner order).
    pub proud: Vec<Proud>,
    /// The rhythm's zones, ascending and apart.
    pub zones: Vec<Zone>,
    /// The Kit values the evaluator reads.
    pub kit: FaceKit,
}
