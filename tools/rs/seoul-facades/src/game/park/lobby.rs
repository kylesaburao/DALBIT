//! The park's lift lobby (the plan's section 8 item 6): SKY GATE's `SkyFloor` stop in the garden's core. The study draws
//! the core as one solid stone block (html line 1185) with a glass front, a canopy, an eave and a light line; the game
//! replaces the block by a shell of the house's core walls at the block's place and size, square to the study's axes
//! and open behind the study's glass front ([`Shell`]), and builds today's lift lobby inside it: the `LiftLobby` model
//! of `studio/context/seoul_towers_lift.py`'s `lift_lobby` ([`hall`]) and the stop's `Lifts` row fields ([`LiftStop`],
//! `studio/lifts/LiftTowerRows.luau`'s header). The floor is the core block's foot, the ledge's top: the study's floor,
//! which the lobby's feet reach into, a car slab deep; a row lying wholly in it (a door's sill) ends a set
//! (`Kit.Detail.COPLANAR_SET`) under its top, so no face of it lies in the floor's top ("No z-fighting").
//!
//! The lobby is laid in its local frame, as `lift_layout` lays every tower's: its lift wall across local x, its hall
//! opening along local x, its doors in local y order; then turned square to the tower ([`Turn`]), so its hall opens
//! straight at the glass front. It stands in the shell by one rule ([`place`]): centred across, its back on the shell's
//! back wall; a lobby that doesn't fit the shell's inside is an error.
//!
//! The house lobby itself ([`layout`], [`hall`], [`Frame`], [`Out`], [`Turn`]) and its core shell ([`Shell`]) are
//! shared: the towers' ground level (G3) lays every other stop's `LiftLobby` with them, walls its sky stop and its
//! street halls' cores with [`Shell::round`], and GUST's house elevator hall with [`Shell::new`].

pub mod hall;
pub mod layout;
pub mod names;
pub mod turn;

use geom::Vec3;

use super::pieces::{ParkBox, row, tag};
use super::{LobbyValues, STRUCTURE};
use crate::FacadeError;
use crate::Result;
use crate::game::GameRow;
use crate::game::ceiling::finish;
use crate::lower::error::LowerError;
use crate::lower::limits::EPS;
use crate::lower::{PartRow, Placement};
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::park::site;
use seoul_core::finishes::FinishKey;
pub use turn::Turn;

/// The park's stop is the core bank's `SkyFloor`, never its lowest: no pit.
const NO_PIT: f64 = 0.0;
/// The core shell's finish: the study's `stone` (`Kit.SeoulTowers.Finish.TowerConcrete`, the plan's section 12).
pub const SHELL_FINISH: &str = "K:SeoulTowers.TowerConcrete";
/// The study's frame's up (its y).
const UP: usize = 1;
/// The study's horizontal axes, x and z.
const ACROSS: [usize; 2] = [0, 2];

/// The stop's `Lifts` row fields (`seoul_towers_lift.lifts_row`) in the lobby's local frame: `z` studs above the street,
/// points as local plan (x, y, z), each placed in plan by [`LiftStop::turn`] ([`LiftStop::world`]). LiftTowerRows lays a
/// bank on a local wall across x ([`LiftStop::on_plan_x_wall`]) and turns it by the row's `turn` about its `pivot`.
#[derive(Clone, Debug, PartialEq)]
pub struct LiftStop {
    /// The hall's floor.
    pub z: f64,
    /// The lift wall's hall face, on the bank's axis.
    pub face: Vec3,
    /// The unit plan direction from the lift wall into the hall (the row's `inward`).
    pub inward: Vec3,
    /// The unit plan direction from door 1 to door 2.
    pub along: Vec3,
    /// Door 1's middle on the wall's face (the row's `door1Y`).
    pub door1: Vec3,
    /// The shafts' pitch.
    pub pitch: f64,
    /// The bank's cars.
    pub doors: usize,
    /// The shaft's depth.
    pub depth: f64,
    /// The directory bay's clear width.
    pub bay_width: f64,
    /// The cladding's depth off the return walls.
    pub panel_d: f64,
    /// The call panel's point on the wall face, at the floor (Kit.Lifts.CallPanel.z up from it).
    pub call_panel: Vec3,
    /// The directory plate's point on the wall face, at the floor (Kit.Lifts.Directory.z up from it).
    pub directory: Vec3,
    /// The staff teleport point on the hall floor.
    pub teleport: Vec3,
    /// The turn that places the local frame in plan (the row's `turn` and `pivot`).
    pub turn: Turn,
}

impl LiftStop {
    /// Whether its lift wall runs across local x (`inward` along local x), the one wall LiftTowerRows builds a bank on.
    pub fn on_plan_x_wall(&self) -> bool {
        self.inward.y.abs() <= crate::lower::limits::EPS
    }

    /// A local point of the stop in plan.
    pub fn world(&self, p: Vec3) -> Vec3 {
        self.turn.point(p)
    }
}

/// The lobby: the shell and the `LiftLobby` model's rows, the stop, and the study block it replaces; `None` when the
/// park draws no core.
pub struct Lobby {
    /// The rows: the shell's, then the model's.
    pub rows: Vec<GameRow>,
    /// How many of [`Lobby::rows`] are the shell's; the rest are the `LiftLobby` model's.
    pub shell: usize,
    /// The lights on them (`part` indexes `rows`).
    pub lights: Vec<crate::game::GameLight>,
    /// The stop.
    pub stop: LiftStop,
    /// The study's core block.
    pub replaced: PieceTag,
}

/// A local frame (`seoul_towers_lift.lift_layout`'s): `u` and `v` horizontal unit directions square to each other,
/// heights plan z (the study's y). A lobby's hall frame is local, placed in plan by its [`Turn`]; the park's shell frame
/// is in plan.
#[derive(Clone, Copy, Debug)]
pub struct Frame {
    /// The local origin (plan; its z unused).
    pub origin: Vec3,
    /// The plan direction of `u`.
    pub u: Vec3,
    /// The plan direction of `v`.
    pub v: Vec3,
}

impl Frame {
    /// The hall's frame of a lobby laid out by `lay` (`lift_layout`'s, about the lobby's middle): `u` along plan x to
    /// the `side` (+1 or -1) the hall opens to, `v` plan y, the lobby's footprint (`ub` to `um` by `vb0` to `vb1`)
    /// centred on the plan point `centre`.
    pub fn hall(lay: &layout::Layout, side: f64, centre: Vec3) -> Self {
        let (u, v) = (Vec3::X * side, Vec3::Y);
        let mid = [(lay.um + lay.ub) / 2.0, (lay.vb1 + lay.vb0) / 2.0];
        Self {
            origin: centre - u * mid[0] - v * mid[1],
            u,
            v,
        }
    }

    /// The plan point at (`u`, `v`) and height `z`.
    pub fn at(&self, u: f64, v: f64, z: f64) -> Vec3 {
        let p = self.origin + self.u * u + self.v * v;
        Vec3::new(p.x, p.y, z)
    }
}

/// A row-writing context: the frame the rows are laid in, the turn that places a lobby's rows in plan, the rows so far
/// and their lights, and the source the rows take (each row its own call).
pub struct Out {
    /// The frame.
    pub frame: Frame,
    /// The turn the stop's fields carry and [`Out::turn_from`] gives the rows.
    pub turn: Turn,
    /// The rows.
    pub rows: Vec<GameRow>,
    /// Their lights (`part` indexes `rows`).
    pub lights: Vec<crate::game::GameLight>,
    /// The rows' source: its builder, helper and site; each row's call is its index.
    pub source: PieceTag,
}

impl Out {
    /// An empty context laying rows in `frame`, unturned, sourced from `source`.
    pub fn new(frame: Frame, source: PieceTag) -> Self {
        let turn = Turn::none(frame.origin.plan());
        Self {
            frame,
            turn,
            rows: Vec::new(),
            lights: Vec::new(),
            source,
        }
    }

    /// Adds the frame's box over `u`, `v` and heights `z` as a row with `finish`, `flags` and `name`; returns its index.
    pub fn add(
        &mut self,
        u: [f64; 2],
        v: [f64; 2],
        z: [f64; 2],
        finish: FinishKey,
        flags: crate::game::RowFlags,
        name: Option<&'static str>,
    ) -> usize {
        let f = &self.frame;
        let centre = f.at((u[0] + u[1]) / 2.0, (v[0] + v[1]) / 2.0, (z[0] + z[1]) / 2.0);
        // The part's axes: u along the frame's, v along or against its v, so that u x v is up.
        let along = if f.u.cross(f.v).dot(Vec3::Z) < 0.0 { -f.v } else { f.v };
        let size = [u[1] - u[0], v[1] - v[0], z[1] - z[0]];
        let tag = PieceTag {
            call: u32::try_from(self.rows.len()).unwrap_or(u32::MAX),
            ..self.source
        };
        let part = row(centre, f.u, along, size, finish, tag);
        self.rows.push(GameRow { part, flags, name });
        self.rows.len() - 1
    }

    /// Turns the rows from index `from` on, and the lights on them, by [`Out::turn`].
    pub fn turn_from(&mut self, from: usize) {
        let turn = self.turn;
        for r in self.rows.iter_mut().skip(from) {
            turn.row(&mut r.part);
        }
        for l in self.lights.iter_mut().filter(|l| l.part >= from) {
            turn.light(l);
        }
    }
}

/// The lobby in the core block among `boxes`, entered through its glass front.
pub fn lobby(place: &Placement, boxes: &[ParkBox], v: &LobbyValues) -> Result<Option<Lobby>> {
    let block = |s: u32, m: Mat| boxes.iter().find(|b| b.site() == s && b.mat == m);
    let (Some(core), Some(glass)) = (block(site::CORE, Mat::Stone), block(site::CORE_GLASS, Mat::GlassBox)) else {
        return Ok(None);
    };
    let (c, g) = (core.centre(), glass.centre());
    // The shell's u toward the glass front, along whichever study axis it lies off the core's middle; its v the other.
    let [x, z] = ACROSS;
    let axis = if (g[x] - c[x]).abs() >= (g[z] - c[z]).abs() {
        x
    } else {
        z
    };
    let mut u = [0.0; 3];
    u[axis] = (g[axis] - c[axis]).signum();
    let mut w = [0.0; 3];
    w[x + z - axis] = 1.0;
    let floor = core.lo[UP];
    let origin = [c[x], floor, c[z]];
    let local = |p: [f64; 3]| -> [f64; 2] {
        let d: [f64; 3] = std::array::from_fn(|k| p[k] - origin[k]);
        [d[x] * u[x] + d[z] * u[z], d[x] * w[x] + d[z] * w[z]]
    };
    let (core_lo, core_hi) = (local(core.lo), local(core.hi));
    let (glass_lo, glass_hi) = (local(glass.lo), local(glass.hi));
    let span = |a: f64, b: f64| [a.min(b), a.max(b)];
    let shell = Shell {
        u: span(core_lo[0], core_hi[0]),
        v: span(core_lo[1], core_hi[1]),
        y: [floor, core.top()],
        door_v: span(glass_lo[1], glass_hi[1]),
        door_top: glass.top(),
    };
    let shell_frame = Frame {
        origin: place.point(origin),
        u: place.vector(u),
        v: place.vector(w),
    };
    let lay = layout::Layout::new(v);
    let (hall_frame, turn) = self::place(&shell, &shell_frame, &lay, v, place.yaw_deg, core.tag)?;
    let mut out = Out::new(shell_frame, tag(site::CORE, 0));
    shell.build(&mut out, v)?;
    let shell_rows = out.rows.len();
    out.frame = hall_frame;
    out.turn = turn;
    let stop = hall::build(&mut out, &lay, v, floor, NO_PIT)?;
    for r in out.rows.iter_mut().skip(shell_rows) {
        in_floor(&mut r.part, floor, v.set);
    }
    out.turn_from(shell_rows);
    Ok(Some(Lobby {
        rows: out.rows,
        shell: shell_rows,
        lights: out.lights,
        stop,
        replaced: core.tag,
    }))
}

/// A lobby row lying wholly in a floor whose top is `floor` (a door's sill, an upright box) ends `set`
/// (`Kit.Detail.COPLANAR_SET`) under that top, so no face of it lies in the floor's top; any other row is unchanged.
pub(crate) fn in_floor(part: &mut PartRow, floor: f64, set: f64) {
    if part.centre.z + part.size.z / 2.0 <= floor + EPS {
        part.size.z -= set;
        part.centre.z -= set / 2.0;
    }
}

/// A lobby row whose foot lies in the foot `foot` of a floor of the lobby's own, no deeper than its feet (a pier's, a
/// sill's: the street hall's), starts `set` (`Kit.Detail.COPLANAR_SET`) above it, so its underside never lies in the
/// floor's: the lobby is turned by its lattice turn and the floor laid on the tower's yaw, so their edges may cross by a
/// sliver ("No z-fighting"); any other row is unchanged.
pub(crate) fn off_foot(part: &mut PartRow, foot: f64, set: f64) {
    if (part.centre.z - part.size.z / 2.0 - foot).abs() <= EPS {
        part.size.z -= set;
        part.centre.z += set / 2.0;
    }
}

/// A lobby row in a floor of the lobby's own from `foot` to `top` (the street hall's): wholly in it, it ends a set under
/// its top ([`in_floor`]); its foot in the floor's foot, it starts a set over it ([`off_foot`]); a row reaching under the
/// floor (a shaft's pit) or standing on it is unchanged.
pub(crate) fn in_own_floor(part: &mut PartRow, [foot, top]: [f64; 2], set: f64) {
    if part.centre.z - part.size.z / 2.0 >= foot - EPS {
        in_floor(part, top, set);
    }
    off_foot(part, foot, set);
}

/// The hall's local frame and its turn: the lobby centred across the shell's inside, its back (`ub`) on the inside of the
/// shell's back wall, turned square to the tower (yaw `yaw_deg`, [`Turn::square`]) about its footprint's middle, its
/// hall opening along the shell's `u`, toward the glass front. An error when the lobby doesn't fit the shell's inside,
/// or when the turn doesn't bring its hall square to the front.
fn place(
    shell: &Shell,
    sf: &Frame,
    lay: &layout::Layout,
    v: &LobbyValues,
    yaw_deg: f64,
    tag: PieceTag,
) -> Result<(Frame, Turn)> {
    let t = v.core_wall;
    let length = lay.um - lay.ub;
    let room = [
        shell.u[1] - shell.u[0] - 2.0 * t - length,
        shell.v[1] - shell.v[0] - 2.0 * t - (lay.vb1 - lay.vb0),
    ];
    let top = shell.y[0] + v.lobby_h + v.car_slab;
    if room.iter().any(|&r| r < -EPS) || top > shell.y[1] - t + EPS {
        return Err(FacadeError::Data {
            file: "park.json",
            detail: "the garden's core shell is too small for the lift lobby".to_owned(),
        });
    }
    let centre = sf.at(
        shell.u[0] + t + length / 2.0,
        (shell.v[0] + shell.v[1]) / 2.0,
        shell.y[0],
    );
    let turn = Turn::square(yaw_deg, centre.plan(), tag)?;
    let side = if turn.dir(Vec3::X).dot(sf.u) >= 0.0 { 1.0 } else { -1.0 };
    if (turn.dir(Vec3::X * side) - sf.u).length() > SQUARE {
        return Err(LowerError::Unmapped { tag, why: NOT_SQUARE }.into());
    }
    let at = Vec3::new(turn.pivot.x, turn.pivot.y, shell.y[0]);
    Ok((Frame::hall(lay, side, at), turn))
}

/// How far a turned lobby's opening direction may lie from the way it must face (a unit vector's length): the turn is
/// snapped to the output lattice ([`Turn::square`]), so it may miss the tower's yaw by half a lattice step of a degree.
pub(crate) const SQUARE: f64 = HALF_STEP_DEG * std::f64::consts::PI / 180.0 + EPS;
/// Half the output lattice's step, in degrees.
const HALF_STEP_DEG: f64 = 0.5 / geom::lattice::MILLI as f64;
/// Why a lobby's turn fails.
const NOT_SQUARE: &str = "the tower's turn doesn't bring the garden's lift lobby square to its glass front";

/// A core shell in its frame's terms: its outer extent along `u` (its front, open but for the door's piers and head, at
/// `u[1]`), across (`v`) and up (`y`), and the door in its front: across `door_v`, up to `door_top`.
pub(crate) struct Shell {
    u: [f64; 2],
    v: [f64; 2],
    y: [f64; 2],
    door_v: [f64; 2],
    door_top: f64,
}

impl Shell {
    /// The shell round a lobby laid out by `lay` in its hall frame, from its floor `y[0]` to `y[1]`: its walls outside
    /// the lobby's back (`ub`) and sides (`vb0`, `vb1`), its front in the hall's mouth (`um`), the door the mouth's
    /// width up to the lobby's top (its ceiling's), so the hall opens out of it.
    pub(crate) fn round(lay: &layout::Layout, v: &LobbyValues, y: [f64; 2]) -> Self {
        let t = v.core_wall;
        Self {
            u: [lay.ub - t, lay.um],
            v: [lay.vb0 - t, lay.vb1 + t],
            y,
            door_v: [lay.vb0, lay.vb1],
            door_top: y[0] + v.lobby_h + v.car_slab,
        }
    }

    /// The shell of outer extent `u` (its front at `u[1]`), `v` and `y`, its front's door across `door_v` up to
    /// `door_top`.
    pub(crate) fn new(u: [f64; 2], v: [f64; 2], y: [f64; 2], door_v: [f64; 2], door_top: f64) -> Self {
        Self {
            u,
            v,
            y,
            door_v,
            door_top,
        }
    }

    /// The back and side walls, the front's two piers and the head over the door, and the roof, each the house's
    /// core wall thick ([`LobbyValues::core_wall`]), the shell's outer faces its extent; into `out` in its frame.
    pub(crate) fn build(&self, out: &mut Out, v: &LobbyValues) -> Result<()> {
        let t = v.core_wall;
        let ([u0, u1], [v0, v1], [y0, y1]) = (self.u, self.v, self.y);
        if u1 - u0 <= 2.0 * t || v1 - v0 <= 2.0 * t || y1 - y0 <= t {
            return Err(LowerError::Degenerate {
                tag: out.source,
                what: "a lift lobby's core shell inside the house's core walls",
            }
            .into());
        }
        let fin = finish(SHELL_FINISH)?;
        let [d0, d1] = self.door_v;
        let mut walls = vec![
            ([u0, u0 + t], [v0, v1], [y0, y1]),
            ([u0 + t, u1 - t], [v0, v0 + t], [y0, y1]),
            ([u0 + t, u1 - t], [v1 - t, v1], [y0, y1]),
            ([u1 - t, u1], [v0, d0], [y0, y1]),
            ([u1 - t, u1], [d1, v1], [y0, y1]),
        ];
        if y1 - self.door_top > EPS {
            walls.push(([u1 - t, u1], [d0, d1], [self.door_top, y1]));
        }
        walls.push(([u0 + t, u1 - t], [v0 + t, v1 - t], [y1 - t, y1]));
        for (u, w, y) in walls {
            out.add(u, w, y, fin.clone(), STRUCTURE, None);
        }
        Ok(())
    }
}
