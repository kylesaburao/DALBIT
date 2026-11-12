//! What the towers' nodes read, each value with the fingerprint of what decides it: the plan frame ([`Frames`], with
//! the datum's source items it is made of), the datum's `GROUND_Z`, `LOBBY_TOP` and Plan's `Z_DECK_BOT`, Kit's `COLLAR_PROUD`,
//! `SEAM_W` and `COPLANAR_SET`, each pad's archive mass, and each tower's stone spec values
//! ([`crate::spec::values::SpecValues`]). Nothing here reads a Python file (brief 62 rule 2):
//! context_plan's values come through the `datum` crate, Kit's and Plan's through `kit`.

use std::collections::BTreeMap;
use std::path::Path;
use std::sync::Arc;

use cache::{Fingerprint, FingerprintBuilder};
use datum::{Datum, Item, OWN};
use kit::Kit;
use seoul_core::Archive;
use seoul_core::archive::{Geometry, Object};
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, SEAM_W_PATH};
use seoul_core::consts::stadium::ARRIVAL;
use seoul_core::consts::towers::KIT_TABLE;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::frames::Frames;
use seoul_core::sources::{SourceItem, frames_sources};

use crate::drum_line::archive_dir;
use crate::error::{Result, TowersError};
use crate::law::LawContext;
use crate::law::gust::Z_DECK_BOT;
use crate::spec::values::{self, SpecValues};
use crate::towers::{ALL, pad_mass};

/// Kit's `SeoulTowerKit.COLLAR_PROUD` (`seoul_towerkit_values.COLLAR_PROUD`).
pub const COLLAR_PROUD_PATH: [&str; 2] = [KIT_TABLE, "COLLAR_PROUD"];
/// The domain of `LOBBY_TOP`'s fingerprint.
const LOBBY_TOP_DOMAIN: &str = "seoul.towers.LOBBY_TOP";

/// A value and the fingerprint of what decides it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Sourced<T> {
    /// The value.
    pub value: T,
    /// Its fingerprint.
    pub fingerprint: Fingerprint,
}

/// A pad's archive mass: the loft's id, its first ring (archive metres) and its archive object (the source item
/// `archive.<id>` carries the object's line under its fingerprint, `seoul_core::sources`' convention).
#[derive(Clone, Debug, PartialEq)]
pub struct PadMass {
    /// The archive id (`skyscrapers.tower_mass_A.001`).
    pub id: &'static str,
    /// `rings_m[0]`.
    pub base_m: Vec<[f64; 3]>,
    /// The archive object.
    pub object: Object,
}

/// A pad mass's first ring (`rings_m[0]`, archive metres): an error when the object isn't a loft or has no ring.
pub fn pad_base(obj: &Object) -> Result<Vec<[f64; 3]>> {
    let Geometry::Loft { rings_m } = &obj.geometry else {
        return Err(TowersError::value(format!(
            "seoul_towers_loft: {} isn't a loft",
            obj.id
        )));
    };
    rings_m
        .first()
        .cloned()
        .ok_or_else(|| TowersError::value(format!("seoul_towers_loft: {} has no rings", obj.id)))
}

/// Everything the nodes read, loaded once.
#[derive(Clone, Debug)]
pub struct TowerContext {
    /// The plan frame.
    pub frame: Frames,
    /// The datum's items the frame is made of (`datum.GROUND_Z`, `datum.M_PER_STUD`, `datum.FALL_Z`).
    pub frame_sources: Vec<SourceItem>,
    /// context_plan's `GROUND_Z`.
    pub ground_z: Sourced<f64>,
    /// Kit's `SeoulTowerKit.COLLAR_PROUD`.
    pub collar_proud: Sourced<f64>,
    /// Kit's `Detail.SEAM_W`.
    pub seam_w: Sourced<f64>,
    /// Kit's `Detail.COPLANAR_SET`.
    pub coplanar_set: Sourced<f64>,
    /// Plan's `Z_DECK_BOT`.
    pub z_deck_bot: Sourced<f64>,
    /// `seoul_towers_values.LOBBY_TOP = CP["OWN"]["lobby_floors"] * FLOOR`.
    pub lobby_top: Sourced<f64>,
    /// Each tower's pad mass.
    pub pads: BTreeMap<TowerKey, PadMass>,
    /// Each tower's stone spec values, under the fingerprint of the Kit paths they are read from.
    pub spec_values: BTreeMap<TowerKey, Sourced<SpecValues>>,
}

impl TowerContext {
    /// Reads the archive and Kit (Plan through it) under `repo`.
    pub fn load(repo: &Path) -> Result<Self> {
        let archive = Archive::load(repo)?;
        let kit = Arc::new(Kit::load(repo)?);
        let datum = Datum::from_kit(Arc::clone(&kit))?;
        let kit_value = |path: &[&str]| -> Result<Sourced<f64>> {
            Ok(Sourced {
                value: kit.number(path)?,
                fingerprint: kit.fingerprint(path)?,
            })
        };
        let item = |i: Item| -> Result<Fingerprint> { Ok(datum.source(i)?.fingerprint) };
        let lobby_top = Sourced {
            value: lobby_top(datum.derived().own_tower_floor),
            fingerprint: FingerprintBuilder::new(LOBBY_TOP_DOMAIN)
                .fingerprint(&item(Item::Own)?)
                .fingerprint(&item(Item::OwnTowerFloor)?)
                .finish(),
        };
        let mut pads = BTreeMap::new();
        let mut spec_values = BTreeMap::new();
        for key in ALL {
            spec_values.insert(
                key,
                Sourced {
                    value: SpecValues::from_kit(key, &kit)?,
                    fingerprint: values::fingerprint(key, &kit)?,
                },
            );
            let id = pad_mass(key);
            let object = archive.object(id)?.clone();
            pads.insert(
                key,
                PadMass {
                    id,
                    base_m: pad_base(&object)?,
                    object,
                },
            );
        }
        Ok(Self {
            frame: Frames::from_datum(&datum)?,
            frame_sources: frames_sources(&datum)?,
            ground_z: Sourced {
                value: datum::GROUND_Z,
                fingerprint: item(Item::GroundZ)?,
            },
            collar_proud: kit_value(&COLLAR_PROUD_PATH)?,
            seam_w: kit_value(&SEAM_W_PATH)?,
            coplanar_set: kit_value(&COPLANAR_SET_PATH)?,
            z_deck_bot: Sourced {
                value: datum.plan().value(Z_DECK_BOT)?,
                fingerprint: datum.plan().fingerprint(Z_DECK_BOT)?,
            },
            lobby_top,
            pads,
            spec_values,
        })
    }

    /// What the form laws read.
    #[must_use]
    pub fn law_context(&self) -> LawContext {
        LawContext {
            frame: self.frame,
            ground_z: self.ground_z.value,
            z_deck_bot: self.z_deck_bot.value,
            arrival_dir_deg: archive_dir(&self.frame, ARRIVAL.deg),
        }
    }

    /// `key`'s stone spec values.
    pub fn spec_values(&self, key: TowerKey) -> Result<&Sourced<SpecValues>> {
        self.spec_values
            .get(&key)
            .ok_or_else(|| TowersError::value(format!("no stone spec values for {key:?}")))
    }

    /// `key`'s pad mass.
    pub fn pad(&self, key: TowerKey) -> Result<&PadMass> {
        self.pads
            .get(&key)
            .ok_or_else(|| TowersError::value(format!("no pad mass for {key:?}")))
    }
}

/// `LOBBY_TOP = CP["OWN"]["lobby_floors"] * FLOOR` (`seoul_towers_values.py:32`): the datum's `OWN.lobby_floors`
/// times `OWN_TOWER_FLOOR`.
#[must_use]
pub fn lobby_top(own_tower_floor: f64) -> f64 {
    f64::from(OWN.lobby_floors) * own_tower_floor
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lobby_top_is_the_lobby_floors_storeys() {
        assert_eq!(lobby_top(20.0), f64::from(OWN.lobby_floors) * 20.0);
    }
}
