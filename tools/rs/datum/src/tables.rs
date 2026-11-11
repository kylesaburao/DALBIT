//! context_plan.py's smaller dict tables the generators read: `TIER`, `OWN`, `CITY` and `TAXI_ROUTES`. Field names
//! are the Python keys; studs unless a field says otherwise.

use std::collections::BTreeMap;
use std::sync::LazyLock;

use serde::{Deserialize, Serialize};

/// Every skyline tower's detail (context_plan.py `TIER`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Tier {
    /// Facade fin spacing.
    pub fin_step: f64,
    /// Fin depth inside the slab-edge line.
    pub fin_d: f64,
    /// Fin width.
    pub fin_w: f64,
    /// Mullion and groove depth off the glass.
    pub fin2_d: f64,
    /// Mullion and groove width.
    pub fin2_w: f64,
    /// The glass line inside the slab-edge line.
    pub glass_in: f64,
    /// The slab edge proud of the face.
    pub slab_out: f64,
    /// Spandrel height.
    pub spandrel: f64,
    /// The share of floors with lit window panels.
    pub lit: f64,
    /// Dark interior silhouettes per lit panel.
    pub people: u32,
    /// Junction columns per side, corners included.
    pub cols: u32,
    /// Junction trees per side.
    pub trees: u32,
}

/// context_plan.py `TIER`.
pub const TIER: Tier = Tier {
    fin_step: 16.0,
    fin_d: 3.0,
    fin_w: 1.0,
    fin2_d: 1.5,
    fin2_w: 0.5,
    glass_in: 3.0,
    slab_out: 1.0,
    spandrel: 3.0,
    lit: 0.25,
    people: 2,
    cols: 3,
    trees: 4,
};

/// Dalbit's own tower's context-only values (context_plan.py `OWN`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Own {
    /// The top's z.
    pub top: f64,
    /// Studs between junctions.
    pub junction_gap: f64,
    /// The share of floors with lit panels.
    pub lit: f64,
    /// People per lit panel.
    pub people: u32,
    /// The slab edge proud of the face (negative: inside it).
    pub slab_out: f64,
    /// Spandrel height.
    pub spandrel: f64,
    /// Trees per junction side.
    pub trees: u32,
    /// The crown's height.
    pub crown_h: f64,
    /// The mast's height.
    pub mast: f64,
    /// The own tower's seed.
    pub seed: u64,
    /// The podium's storeys at the street (the G lobby hall's double height).
    pub lobby_floors: u32,
}

/// context_plan.py `OWN`.
pub const OWN: Own = Own {
    top: 2000.0,
    junction_gap: 600.0,
    lit: 0.25,
    people: 2,
    slab_out: -0.5,
    spandrel: 3.0,
    trees: 8,
    crown_h: 200.0,
    mast: 240.0,
    seed: 1,
    lobby_floors: 2,
};

/// A lighting window: the ClockTimes its floor lines come on between.
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Window {
    /// The first ClockTime.
    pub first: f64,
    /// The last ClockTime.
    pub last: f64,
}

/// The city lights' window per ring and for the own tower (`CITY["windows"]`).
#[derive(Debug, Clone, Copy, PartialEq, Serialize, Deserialize)]
pub struct Windows {
    /// The near ring's.
    pub near: Window,
    /// The own tower's.
    pub own: Window,
    /// The middle ring's.
    pub mid: Window,
    /// The far ring's.
    pub far: Window,
}

/// The city's lights through dusk (context_plan.py `CITY`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct City {
    /// The share of floor lines lit from golden hour.
    pub on_at_start: f64,
    /// The windows.
    pub windows: Windows,
    /// The sky key by whose ClockTime every lit floor is on.
    pub full_by: String,
    /// Glow parts by name and the ClockTime each comes on.
    pub features: BTreeMap<String, f64>,
    /// The part name of a lit panel.
    pub panel: String,
    /// The part name of a person.
    pub person: String,
    /// Floor bottoms closer than this are one floor line.
    pub key_step: f64,
}

/// context_plan.py `CITY`.
pub static CITY: LazyLock<City> = LazyLock::new(|| City {
    on_at_start: 0.3,
    windows: Windows {
        near: Window {
            first: 17.75,
            last: 18.35,
        },
        own: Window {
            first: 17.75,
            last: 18.35,
        },
        mid: Window {
            first: 17.90,
            last: 18.45,
        },
        far: Window {
            first: 18.00,
            last: 18.45,
        },
    },
    full_by: "Blue".to_owned(),
    features: [
        ("LanternCore", 18.10),
        ("FinialGlow", 18.10),
        ("RoomCeiling", 18.15),
        ("BridgeCeiling", 18.15),
        ("HallCeiling", 18.20),
    ]
    .into_iter()
    .map(|(name, at)| (name.to_owned(), at))
    .collect(),
    panel: "Lit".to_owned(),
    person: "Person".to_owned(),
    key_step: 0.1,
});

/// An air-taxi route (a `TAXI_ROUTES` entry): a closed loop of plan waypoints.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct TaxiRoute {
    /// The route's name.
    pub name: String,
    /// Craft on the route.
    pub craft: u32,
    /// Speed, studs a second.
    pub speed: f64,
    /// The waypoints (x, y, z), in loop order.
    pub pts: Vec<(f64, f64, f64)>,
}

/// A route from its waypoints.
fn route(name: &str, craft: u32, speed: f64, pts: &[(f64, f64, f64)]) -> TaxiRoute {
    TaxiRoute {
        name: name.to_owned(),
        craft,
        speed,
        pts: pts.to_vec(),
    }
}

/// context_plan.py `TAXI_ROUTES`, in its order.
pub static TAXI_ROUTES: LazyLock<Vec<TaxiRoute>> = LazyLock::new(|| {
    vec![
        route(
            "north",
            3,
            55.0,
            &[
                (125.0, 560.0, 150.0),
                (300.0, 760.0, 180.0),
                (180.0, 1000.0, 210.0),
                (-100.0, 1000.0, 200.0),
                (-60.0, 760.0, 170.0),
            ],
        ),
        route(
            "east",
            3,
            45.0,
            &[
                (560.0, 300.0, 60.0),
                (1000.0, 280.0, 90.0),
                (1060.0, -200.0, 100.0),
                (640.0, -260.0, 40.0),
                (540.0, -20.0, 50.0),
            ],
        ),
        route(
            "south (below the datum)",
            2,
            50.0,
            &[
                (-20.0, -330.0, -150.0),
                (220.0, -330.0, -130.0),
                (220.0, -850.0, -180.0),
                (-20.0, -850.0, -160.0),
            ],
        ),
    ]
});
