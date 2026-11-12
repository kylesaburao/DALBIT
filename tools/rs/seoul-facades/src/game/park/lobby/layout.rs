//! The bank's geometry in the hall's local frame (`seoul_towers_lift.lift_layout`) and the stop's `Lifts` row fields
//! (`lifts_row`).

use super::{LiftStop, Out};
use crate::game::park::LobbyValues;

/// The bank's plan geometry in the hall's frame (`lift_layout`'s dict).
pub struct Layout {
    /// The lobby's back (u).
    pub ub: f64,
    /// The shafts' back.
    pub u_shaft: f64,
    /// The lift wall's back.
    pub u_back: f64,
    /// The lift wall's hall face.
    pub uf: f64,
    /// The hall's mouth.
    pub um: f64,
    /// The hall's first side (v).
    pub v0: f64,
    /// Its other side.
    pub v1: f64,
    /// The lobby's first side, outside its core wall.
    pub vb0: f64,
    /// Its other side.
    pub vb1: f64,
    /// The bank's width.
    pub bank: f64,
    /// Each door's span along v.
    pub doors: Vec<[f64; 2]>,
    /// Each shaft's span along v.
    pub shafts: Vec<[f64; 2]>,
    /// The directory's place along v.
    pub dir_v: f64,
    /// The call panel's place along v.
    pub call_v: f64,
    /// The hall's depth.
    pub hall_d: f64,
}

impl Layout {
    /// `lift_layout` about the lobby's middle.
    pub fn new(v: &LobbyValues) -> Self {
        let hall_d = v.front_clear + v.core_wall;
        let l_u = v.core_wall + v.shaft_d + v.lobby_wall + hall_d;
        let ub = -l_u / 2.0;
        let u_shaft = ub + v.core_wall;
        let u_back = u_shaft + v.shaft_d;
        let uf = u_back + v.lobby_wall;
        let um = uf + hall_d;
        let bank = (v.lifts as f64 - 1.0) * v.lift_pitch + v.lift_size;
        let hall_w = bank + (v.lift_pitch - v.lift_door);
        let v0 = -(hall_w + 2.0 * v.core_wall) / 2.0 + v.core_wall;
        let v1 = v0 + hall_w;
        let jamb = (v.lift_size - v.lift_door) / 2.0;
        let at = |i: usize| v0 + i as f64 * v.lift_pitch;
        let doors: Vec<[f64; 2]> = (0..v.lifts)
            .map(|i| [at(i) + jamb, at(i) + jamb + v.lift_door])
            .collect();
        let shafts = (0..v.lifts).map(|i| [at(i), at(i) + v.lift_size]).collect();
        let last = doors.last().map_or(v0, |d| d[1]);
        let call_v = match doors.as_slice() {
            [a, b, ..] => (a[1] + b[0]) / 2.0,
            _ => v0,
        };
        Self {
            ub,
            u_shaft,
            u_back,
            uf,
            um,
            v0,
            v1,
            vb0: v0 - v.core_wall,
            vb1: v1 + v.core_wall,
            bank,
            doors,
            shafts,
            dir_v: (last + v1) / 2.0,
            call_v,
            hall_d,
        }
    }
}

/// `lifts_row`'s fields in the hall's local frame, with the turn that places them ([`Out::turn`]).
pub fn stop(out: &Out, lay: &Layout, v: &LobbyValues, z: f64) -> LiftStop {
    let frame = &out.frame;
    let point = |u: f64, w: f64| frame.at(u, w, z);
    let first = lay.doors.first().map_or(lay.v0, |d| (d[0] + d[1]) / 2.0);
    let last = lay.doors.last().map_or(lay.v0, |d| d[1]);
    LiftStop {
        z,
        face: point(lay.uf, 0.0),
        inward: frame.u,
        along: frame.v,
        door1: point(lay.uf, first),
        pitch: v.lift_pitch,
        doors: v.lifts,
        depth: v.shaft_d,
        bay_width: (lay.v1 - v.panel_d) - last,
        panel_d: v.panel_d,
        call_panel: point(lay.uf, lay.call_v),
        directory: point(lay.uf, lay.dir_v),
        teleport: point(lay.uf + lay.hall_d / 2.0, lay.dir_v),
        turn: out.turn,
    }
}
