//! The fixture table's facts: [`FixtureRow`] (a `Fixtures` row, `_fixture`, `seoul_production.py:613`, with its
//! BindingKey and, on a live laser set's rows, `Set` and `Cluster`), [`LedRun`] (`seoul_production_strips.runs`,
//! `seoul_production_strips.py:93`, numbered by `led_runs`, `seoul_production_fixturelist.py:224`) and
//! [`FixtureRows`], what `production.fixture_rows.main` exports (`fixture_rows`, `seoul_production_fixturelist.py:202`).
//! Plan studs, z above the street, plan yaws and tilts in degrees.

use geom::Vec3;
use serde::{Deserialize, Serialize};

use crate::facts::production::domains::ArchDomain;

/// A fixture's family (`FAMILY`, `seoul_production.py:121`), declared in `FAMILY_ORDER` (`seoul_production.py:128`),
/// so the derived order is the table's sort order.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum Family {
    /// `Head`.
    Head,
    /// `Laser`.
    Laser,
    /// `LedBar`.
    LedBar,
    /// `Haze`.
    Haze,
    /// `Speaker`.
    Speaker,
    /// `Wash`.
    Wash,
    /// `Reveal`.
    Reveal,
    /// `LedStrip`.
    LedStrip,
}

impl Family {
    /// The family's name as `Names.Family` writes it.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Self::Head => "Head",
            Self::Laser => "Laser",
            Self::LedBar => "LedBar",
            Self::Haze => "Haze",
            Self::Speaker => "Speaker",
            Self::Wash => "Wash",
            Self::Reveal => "Reveal",
            Self::LedStrip => "LedStrip",
        }
    }
}

/// A fixture's group (`GROUP`, `seoul_production.py:122`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum FixtureGroup {
    /// `ring`.
    Ring,
    /// `pylon`.
    Pylon,
    /// `drum`.
    Drum,
    /// `platform`.
    Platform,
}

impl FixtureGroup {
    /// The group's name as `Names.Group` writes it.
    #[must_use]
    pub const fn name(self) -> &'static str {
        match self {
            Self::Ring => "ring",
            Self::Pylon => "pylon",
            Self::Drum => "drum",
            Self::Platform => "platform",
        }
    }
}

/// One `Fixtures` row. A field that doesn't apply holds the Python's sentinel (`NO_STATION`, `NO_PYLON`,
/// `NO_SOURCE`, `NO_LASER`, `seoul_production.py:131-136`), as the table does.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct FixtureRow {
    /// Its id.
    pub id: String,
    /// The archive object it stands for (`NO_SOURCE` for none).
    pub source_object_id: String,
    /// Its family.
    pub family: Family,
    /// Its group.
    pub group: FixtureGroup,
    /// Its sector, 1 to `SECTOR_COUNT` (`sector_of`).
    pub sector: u32,
    /// A platform reveal's DJ set (`NO_STATION` otherwise).
    pub station: u32,
    /// A pylon fixture's pylon (`NO_PYLON` otherwise).
    pub pylon: u32,
    /// Its position (`{x, y, z}` on the page).
    pub position: Vec3,
    /// Its plan yaw.
    pub yaw: f64,
    /// Its tilt.
    pub tilt: f64,
    /// Its size (`{x, y, z}` on the page).
    pub size: Vec3,
    /// What it mounts on (an id).
    pub mount: String,
    /// A laser's aim (a `Names.LaserAim` value or a Kit aim's name; empty otherwise).
    pub aim: String,
    /// A laser's fan, degrees.
    pub fan: f64,
    /// A laser's rise, degrees.
    pub rise: f64,
    /// A laser's reach.
    pub reach: f64,
    /// The Speaker row a laser aims at (empty otherwise).
    pub aim_speaker: String,
    /// Its binding key (its model's name and the client's key).
    pub binding_key: String,
    /// A live laser set's name (on those rows only).
    pub set: Option<String>,
    /// A live laser set's neighbour group key (on those rows only).
    pub cluster: Option<String>,
}

/// One LED strip run: a ring's pieces within one sector, clockwise from the run's start.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LedRun {
    /// Its ring's id.
    pub ring: String,
    /// Its sector.
    pub sector: u32,
    /// Its ring's pieces, in sample order.
    pub pieces: Vec<u32>,
    /// Its id (`RIG_RUN_ID`, numbered in ring then sector order).
    pub id: String,
    /// Its fixture row's binding key.
    pub binding_key: String,
}

/// What `production.fixture_rows.main` exports: the `Fixtures` rows in table order (dropped ring heads removed), the
/// LED strip runs and their `ArchDomains` rows.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct FixtureRows {
    /// The fixtures.
    pub fixtures: Vec<FixtureRow>,
    /// The LED strip runs.
    pub led_runs: Vec<LedRun>,
    /// The runs' domains (`arch_domains`, `seoul_production_fixturelist.py:257`).
    pub arch_domains: Vec<ArchDomain>,
}
