//! The skyline's tower slots (context_plan.py `TOWERS`) and the lookup by name (its `BY`).

use std::sync::LazyLock;

use serde::{Deserialize, Serialize};

use crate::designs::DesignName;
use crate::error::DatumError;

/// The ring a tower stands in (a `TOWERS` entry's `tier`): the sketch's and the checks' grouping, and the city
/// lights' window.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Ring {
    /// The near ring, round the plate.
    Near,
    /// The middle ring.
    Mid,
    /// The far ring, framed in the portal axis gaps.
    Far,
}

/// A sky bridge from a tower (a `TOWERS` entry's `bridge`, a Python tuple): the partner tower's name and the bridge
/// floors' z.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Bridge(pub String, pub Vec<f64>);

impl Bridge {
    /// The partner tower's name.
    pub fn to(&self) -> &str {
        &self.0
    }

    /// The z of each bridge floor.
    pub fn z(&self) -> &[f64] {
        &self.1
    }
}

/// One tower slot (a `TOWERS` entry). Optional keys are `None` where the Python dict has no such key ([`crate::flatten`]
/// writes no line for them).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Tower {
    /// The tower's name (`NW`, `NE-a` ...).
    pub name: String,
    /// The slot's plan centre (x, y).
    pub c: (f64, f64),
    /// The slot's plan size: width along x, depth along y.
    pub s: (f64, f64),
    /// The top's z above the datum.
    pub top: f64,
    /// The ring it stands in.
    pub tier: Ring,
    /// Its design (a `DESIGNS` key).
    pub design: DesignName,
    /// The z of each junction floor (the twins' design).
    pub junctions: Option<Vec<f64>>,
    /// The z of each green junction floor.
    pub greens: Option<Vec<f64>>,
    /// The sky bridge to a partner tower.
    pub bridge: Option<Bridge>,
}

/// A slot with no junctions, greens or bridge.
fn slot(name: &str, c: (f64, f64), s: (f64, f64), top: f64, tier: Ring, design: DesignName) -> Tower {
    Tower {
        name: name.to_owned(),
        c,
        s,
        top,
        tier,
        design,
        junctions: None,
        greens: None,
        bridge: None,
    }
}

/// The twins' junction floors' z (context_plan.py's `junctions` on both NE towers).
const TWIN_JUNCTIONS: [f64; 2] = [-60.0, 520.0];
/// The twins' green junction floor's z (NE-a's `greens`).
const TWIN_GREENS: [f64; 1] = [520.0];
/// NE-a's bridge floors' z (its `bridge`'s list).
const TWIN_BRIDGE_Z: [f64; 2] = [-60.0, 520.0];
/// The NE twins' partner, which NE-a bridges to.
const TWIN_PARTNER: &str = "NE-b";

/// Every tower slot, in context_plan.py's order (`TOWERS`).
pub static TOWERS: LazyLock<Vec<Tower>> = LazyLock::new(|| {
    use DesignName as D;
    use Ring::{Far, Mid, Near};
    let mut ne_a = slot("NE-a", (490.0, 600.0), (200.0, 200.0), 1900.0, Near, D::DancheongFrame);
    ne_a.junctions = Some(TWIN_JUNCTIONS.to_vec());
    ne_a.greens = Some(TWIN_GREENS.to_vec());
    ne_a.bridge = Some(Bridge(TWIN_PARTNER.to_owned(), TWIN_BRIDGE_Z.to_vec()));
    let mut ne_b = slot(
        TWIN_PARTNER,
        (790.0, 600.0),
        (200.0, 200.0),
        1500.0,
        Near,
        D::DancheongFrame,
    );
    ne_b.junctions = Some(TWIN_JUNCTIONS.to_vec());
    ne_b.greens = Some(Vec::new());
    vec![
        slot("NW", (-260.0, 640.0), (220.0, 220.0), 1400.0, Near, D::HanjiLantern),
        ne_a,
        ne_b,
        slot("E", (790.0, 20.0), (260.0, 220.0), 1100.0, Near, D::JadePagoda),
        slot("SE", (420.0, -470.0), (240.0, 240.0), 1600.0, Near, D::DragonGarden),
        slot("SW", (-210.0, -520.0), (220.0, 220.0), 900.0, Near, D::LotusStar),
        slot("N-far", (180.0, 1250.0), (260.0, 260.0), 2200.0, Far, D::SkyPark),
        slot(
            "S-far",
            (90.0, -1150.0),
            (280.0, 280.0),
            2400.0,
            Far,
            D::ConservatoryRing,
        ),
        slot("ESE-mid", (870.0, -920.0), (240.0, 240.0), 1500.0, Mid, D::BambooPrism),
        slot("WNW-mid", (-720.0, 560.0), (240.0, 240.0), 1700.0, Mid, D::InkStone),
        slot(
            "WSW-mid",
            (-640.0, -720.0),
            (240.0, 240.0),
            1300.0,
            Mid,
            D::GardenBreaks,
        ),
    ]
});

/// The tower named `name` (context_plan.py `BY[name]`); an unknown name is [`DatumError::UnknownTower`].
pub fn tower(name: &str) -> Result<&'static Tower, DatumError> {
    TOWERS
        .iter()
        .find(|t| t.name == name)
        .ok_or_else(|| DatumError::UnknownTower { name: name.to_owned() })
}
