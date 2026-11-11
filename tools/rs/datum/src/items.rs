//! [`Item`]: each value a generator reads, by its top-level context_plan.py name (`DESIGNS` split per design), and
//! the Plan entries each derives from.

use crate::designs::DesignName;
use crate::plan::{PLATE_KEY, Z_LOWER_KEY, Z_MAIN_KEY};

/// The name segment of a design's item: `DESIGNS.<key>`.
pub const DESIGNS_SEGMENT: &str = "DESIGNS";

/// A value a generator reads, by its context_plan.py name.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub enum Item {
    /// `M_PER_STUD`.
    MPerStud,
    /// `ALTITUDE_M`.
    AltitudeM,
    /// `GROUND_Z`.
    GroundZ,
    /// `FADE_GONE`.
    FadeGone,
    /// `SUN`.
    Sun,
    /// `SUN_ELEV`.
    SunElev,
    /// `PLAIN_MULLION`.
    PlainMullion,
    /// `SEED`.
    Seed,
    /// `TAXI_TOWER_MARGIN`.
    TaxiTowerMargin,
    /// `TAXI_SAMPLES`.
    TaxiSamples,
    /// `TAXI_ROUTES`.
    TaxiRoutes,
    /// `STADIUM_LOW_DEPTH`.
    StadiumLowDepth,
    /// `TOWERS`.
    Towers,
    /// `DESIGNS[key]`.
    Design(DesignName),
    /// `TIER`.
    Tier,
    /// `OWN`.
    Own,
    /// `DETAIL`.
    Detail,
    /// `CITY`.
    City,
    /// `PLATE`.
    Plate,
    /// `Z_MAIN`.
    ZMain,
    /// `Z_LOWER`.
    ZLower,
    /// `OWN_TOWER_FLOOR`.
    OwnTowerFloor,
    /// `FALL_MARGIN`.
    FallMargin,
    /// `FALL_Z`.
    FallZ,
    /// `CENTRE`.
    Centre,
}

/// The items that aren't a design, in [`Item::all`]'s order.
const PLAIN_ITEMS: [Item; 24] = [
    Item::MPerStud,
    Item::AltitudeM,
    Item::GroundZ,
    Item::FadeGone,
    Item::Sun,
    Item::SunElev,
    Item::PlainMullion,
    Item::Seed,
    Item::TaxiTowerMargin,
    Item::TaxiSamples,
    Item::TaxiRoutes,
    Item::StadiumLowDepth,
    Item::Towers,
    Item::Tier,
    Item::Own,
    Item::Detail,
    Item::City,
    Item::Plate,
    Item::ZMain,
    Item::ZLower,
    Item::OwnTowerFloor,
    Item::FallMargin,
    Item::FallZ,
    Item::Centre,
];

/// The Plan entries the plate's derived values read.
const PLATE_INPUTS: &[&str] = &[PLATE_KEY];
/// The Plan entries the floor module's derived values read.
const FLOOR_INPUTS: &[&str] = &[Z_MAIN_KEY, Z_LOWER_KEY];

impl Item {
    /// Every item: the plain ones, then one per design.
    pub fn all() -> Vec<Self> {
        let mut items = PLAIN_ITEMS.to_vec();
        items.extend(DesignName::ALL.map(Self::Design));
        items
    }

    /// The context_plan.py name (`GROUND_Z`; `DESIGNS.hanji_lantern` for a design).
    pub fn name(self) -> String {
        let name = match self {
            Self::MPerStud => "M_PER_STUD",
            Self::AltitudeM => "ALTITUDE_M",
            Self::GroundZ => "GROUND_Z",
            Self::FadeGone => "FADE_GONE",
            Self::Sun => "SUN",
            Self::SunElev => "SUN_ELEV",
            Self::PlainMullion => "PLAIN_MULLION",
            Self::Seed => "SEED",
            Self::TaxiTowerMargin => "TAXI_TOWER_MARGIN",
            Self::TaxiSamples => "TAXI_SAMPLES",
            Self::TaxiRoutes => "TAXI_ROUTES",
            Self::StadiumLowDepth => "STADIUM_LOW_DEPTH",
            Self::Towers => "TOWERS",
            Self::Design(d) => return format!("{DESIGNS_SEGMENT}.{}", d.key()),
            Self::Tier => "TIER",
            Self::Own => "OWN",
            Self::Detail => "DETAIL",
            Self::City => "CITY",
            Self::Plate => "PLATE",
            Self::ZMain => "Z_MAIN",
            Self::ZLower => "Z_LOWER",
            Self::OwnTowerFloor => "OWN_TOWER_FLOOR",
            Self::FallMargin => "FALL_MARGIN",
            Self::FallZ => "FALL_Z",
            Self::Centre => "CENTRE",
        };
        name.to_owned()
    }

    /// The Plan entries the value derives from (none for a value context_plan.py writes out).
    pub fn plan_inputs(self) -> &'static [&'static str] {
        match self {
            Self::Plate | Self::Centre => PLATE_INPUTS,
            Self::ZMain => &[Z_MAIN_KEY],
            Self::ZLower => &[Z_LOWER_KEY],
            Self::OwnTowerFloor | Self::FallMargin | Self::FallZ => FLOOR_INPUTS,
            _ => &[],
        }
    }
}
