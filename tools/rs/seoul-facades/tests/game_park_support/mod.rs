//! The park tests' support: [`grid`], the walk test's grid, and the house's values the park tests build with, each
//! read from its home: Plan's and Kit's through the `kit` crate (`studio/build/Kit.luau`, and `studio/build/Plan.luau`
//! as Kit.Plan), the garden plan's and the lift kit's Python constants through `pysource`. Each park test uses part of
//! it.

#![allow(dead_code)]

pub mod grid;

use std::path::PathBuf;
use std::sync::OnceLock;

use kit::Kit;
use pysource::PySource;
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::park::{LobbyValues, ParkValues};
use seoul_facades::lower::Placement;

/// The Sky Garden's plan (STONE_GAP, CHEEK).
const GARDEN_PLAN: &str = "studio/context/skygarden_plan.py";
/// The towers' lift kit (FRONT_CLEAR, LIFTS).
const LIFT_KIT: &str = "studio/context/seoul_towers_lift.py";
/// Kit's table of Plan.
const PLAN: &str = "Plan";
/// Kit's table of Detail.
const DETAIL: &str = "Detail";
/// Kit's table of the lift hall.
const LIFT_HALL: &str = "LiftHall";
/// A Luau list's first entry (Plan.LOBBY[1], the lobby's west x; `lift_layout`'s `RP["LOBBY"][0]`).
const FIRST: &str = "1";

/// The checkout's root.
pub fn repo() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Kit, read once per test binary.
pub fn kit() -> &'static Kit {
    static KIT: OnceLock<Kit> = OnceLock::new();
    KIT.get_or_init(|| Kit::load(&repo()).unwrap())
}

/// Plan's number `path`.
pub fn plan(path: &[&str]) -> f64 {
    let mut full = vec![PLAN];
    full.extend_from_slice(path);
    kit().number(&full).unwrap()
}

/// Kit.Detail's number `name`.
fn detail(name: &str) -> f64 {
    kit().number(&[DETAIL, name]).unwrap()
}

/// The number the Python file `file` gives `name` at its top level.
fn python(file: &str, name: &str) -> f64 {
    PySource::load(&repo(), file).unwrap().number(name, &[]).unwrap()
}

/// Plan.STAIR_RISER.
pub fn riser() -> f64 {
    plan(&["STAIR_RISER"])
}

/// Plan.BALUSTRADE_H: a guard's rail over the floor it protects.
pub fn balustrade_h() -> f64 {
    plan(&["BALUSTRADE_H"])
}

/// `skygarden_plan.py` STONE_GAP, in the garden plan's studs: the most water between stepping stones.
pub fn stone_gap() -> f64 {
    python(GARDEN_PLAN, "STONE_GAP")
}

/// Plan.CLEAR_AISLE and Plan.CLEAR_PRIMARY: the house's aisle and primary route widths.
pub fn clear_aisle() -> f64 {
    plan(&["CLEAR_AISLE"])
}

/// Plan.CLEAR_PRIMARY.
pub fn clear_primary() -> f64 {
    plan(&["CLEAR_PRIMARY"])
}

/// The park's values.
pub fn values() -> ParkValues {
    let (core_wall, lobby_wall) = (plan(&["CORE_WALL"]), plan(&["LOBBY_WALL"]));
    ParkValues {
        riser: riser(),
        seat_pitch: plan(&["SEAT_PITCH"]),
        seat_t: detail("SEAT_T"),
        cheek: python(GARDEN_PLAN, "CHEEK"),
        lobby: LobbyValues {
            lift_door: plan(&["LIFT_DOOR"]),
            lift_door_h: plan(&["LIFT_DOOR_H"]),
            lift_size: plan(&["LIFT_SIZE"]),
            lift_pitch: plan(&["LIFT_PITCH"]),
            lobby_wall,
            // `seoul_towers_lift.SHAFT_D`.
            shaft_d: (plan(&["LOBBY", FIRST]) - lobby_wall) - (plan(&["CORE", FIRST]) + core_wall),
            core_wall,
            lobby_h: plan(&["LOBBY_H"]),
            door_h: plan(&["DOOR_H"]),
            finish_t: detail("FINISH_T"),
            car_slab: detail("LOBBY_CEILING_T"),
            leaf_t: detail("LEAF_T"),
            seam_w: detail("SEAM_W"),
            recess: detail("RECESS"),
            panel_d: detail("PANELLING_D"),
            wainscot_h: kit().number(&[LIFT_HALL, "WAINSCOT_H"]).unwrap(),
            glow_slots: kit().number(&[LIFT_HALL, "GLOW_SLOTS"]).unwrap() as usize,
            // `seoul_towers_layout.DOWNLIGHT`: twice Kit.Detail.MULLION.
            downlight: 2.0 * detail("MULLION"),
            set: detail("COPLANAR_SET"),
            front_clear: python(LIFT_KIT, "FRONT_CLEAR"),
            lifts: python(LIFT_KIT, "LIFTS") as usize,
        },
    }
}

/// SKY GATE turned and moved (the plan's section 7).
pub fn placed() -> Placement {
    Placement {
        tower: TowerKey::SkyGate,
        centre: [1468.864, -616.338],
        yaw_deg: -209.037,
    }
}

/// SKY GATE at the plan's origin, unturned: plan (x, y, z) is the study's (x, -z, y).
pub fn unturned() -> Placement {
    Placement {
        tower: TowerKey::SkyGate,
        centre: [0.0, 0.0],
        yaw_deg: 0.0,
    }
}
