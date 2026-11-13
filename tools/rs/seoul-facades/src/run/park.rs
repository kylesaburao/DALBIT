//! The park's house values for the run ([`ParkValues`], L5's `game::park`): Plan's and Kit's read through Kit, each
//! path's text in the fingerprint every tower's elements are keyed by, and the three values only the Python
//! generators hold ([`CHEEK`], [`FRONT_CLEAR`], [`LIFTS`]), which `tests/game_park.rs` checks against their files.

use cache::{Fingerprint, FingerprintBuilder};
use kit::Kit;

use crate::game::park::{LobbyValues, ParkValues};
use crate::run::error::{Result, RunError};

/// `studio/context/skygarden_plan.py` CHEEK: a stair cheek's width in the garden plan's studs. Its home is that
/// Python file, which no Rust crate reads at run time; the parity test reads it there.
pub const CHEEK: f64 = 1.0;
/// `studio/context/seoul_towers_lift.py` FRONT_CLEAR: b3's clear floor before the lift doors. Its home is that Python
/// file; the parity test reads it there.
pub const FRONT_CLEAR: f64 = 7.5;
/// `studio/context/seoul_towers_lift.py` LIFTS: a bank's cars (answer 52). Its home is that Python file; the parity
/// test reads it there.
pub const LIFTS: usize = 2;

/// Kit's table of Plan.
const PLAN: &str = "Plan";
/// Kit's table of Detail.
const DETAIL: &str = "Detail";
/// Kit's table of the lift hall.
const LIFT_HALL: &str = "LiftHall";
/// A Luau list's first entry (Plan.LOBBY[1] and Plan.CORE[1]: `seoul_towers_lift.SHAFT_D`'s).
const FIRST: &str = "1";
/// The fingerprint domain of the park's Kit values.
const DOMAIN: &str = "seoul-facades.run.park";

/// Reads Kit's numbers, fingerprinting each path's text.
struct Reader<'a> {
    kit: &'a Kit,
    print: FingerprintBuilder,
}

impl Reader<'_> {
    fn number(&mut self, path: &[&str]) -> Result<f64> {
        let print = std::mem::replace(&mut self.print, FingerprintBuilder::new(DOMAIN));
        self.print = print.fingerprint(&self.kit.fingerprint(path)?);
        Ok(self.kit.number(path)?)
    }

    fn plan(&mut self, name: &str) -> Result<f64> {
        self.number(&[PLAN, name])
    }

    fn detail(&mut self, name: &str) -> Result<f64> {
        self.number(&[DETAIL, name])
    }
}

/// The park's values and the fingerprint of the Kit text they come from.
pub fn values(kit: &Kit) -> Result<(ParkValues, Fingerprint)> {
    let mut r = Reader {
        kit,
        print: FingerprintBuilder::new(DOMAIN),
    };
    let (core_wall, lobby_wall) = (r.plan("CORE_WALL")?, r.plan("LOBBY_WALL")?);
    let shaft_d = (r.number(&[PLAN, "LOBBY", FIRST])? - lobby_wall) - (r.number(&[PLAN, "CORE", FIRST])? + core_wall);
    let glow_slots = r.number(&[LIFT_HALL, "GLOW_SLOTS"])?;
    let values = ParkValues {
        riser: r.plan("STAIR_RISER")?,
        seat_pitch: r.plan("SEAT_PITCH")?,
        seat_t: r.detail("SEAT_T")?,
        cheek: CHEEK,
        lobby: LobbyValues {
            lift_door: r.plan("LIFT_DOOR")?,
            lift_door_h: r.plan("LIFT_DOOR_H")?,
            lift_size: r.plan("LIFT_SIZE")?,
            lift_pitch: r.plan("LIFT_PITCH")?,
            lobby_wall,
            shaft_d,
            core_wall,
            lobby_h: r.plan("LOBBY_H")?,
            door_h: r.plan("DOOR_H")?,
            finish_t: r.detail("FINISH_T")?,
            car_slab: r.detail("LOBBY_CEILING_T")?,
            leaf_t: r.detail("LEAF_T")?,
            seam_w: r.detail("SEAM_W")?,
            recess: r.detail("RECESS")?,
            panel_d: r.detail("PANELLING_D")?,
            wainscot_h: r.number(&[LIFT_HALL, "WAINSCOT_H"])?,
            glow_slots: count(glow_slots)?,
            // `seoul_towers_layout.DOWNLIGHT`: twice Kit.Detail.MULLION.
            downlight: 2.0 * r.detail("MULLION")?,
            set: r.detail("COPLANAR_SET")?,
            front_clear: FRONT_CLEAR,
            lifts: LIFTS,
        },
    };
    Ok((values, r.print.finish()))
}

/// A Kit count as a `usize`: a whole number from 0.
fn count(n: f64) -> Result<usize> {
    if n.fract() != 0.0 || n < 0.0 {
        return Err(RunError::Value(format!("{n} is no count")));
    }
    Ok(n as usize)
}
