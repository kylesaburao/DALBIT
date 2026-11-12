//! The park's lift lobby (the plan's section 8 item 6): SKY GATE's `SkyFloor` stop in the garden's core. The study draws
//! the core as one solid stone block (html line 955) with a glass front, a canopy, an eave and a light line; the game
//! replaces the block by a shell of the house's core walls at the block's place and size, square to the study's axes
//! and open behind the study's glass front, and builds today's lift lobby inside it: the `LiftLobby` model of
//! `studio/context/seoul_towers_lift.py`'s `lift_lobby` ([`hall`]) and the stop's `Lifts` row fields ([`LiftStop`],
//! `studio/lifts/LiftTowerRows.luau`'s header). The floor is the core block's foot, the ledge's top: the study's floor,
//! which the lobby's feet reach into, a car slab deep; a row lying wholly in it (a door's sill) ends a set
//! (`Kit.Detail.COPLANAR_SET`) under its top, so no face of it lies in the floor's top ("No z-fighting").
//!
//! The lobby is laid in plan axes, as `lift_layout` lays every tower's: its lift wall across plan x, so LiftTowerRows
//! builds its bank ([`LiftStop::on_plan_x_wall`]); its hall opens along plan x the way the glass front faces (the sign
//! of the front's plan x), its doors in plan y order. Under the tower's turn it stands turned inside the shell, so it is
//! placed by one rule ([`fit`]): pushed back from the glass front and sideways away from the way the hall opens, as
//! far as the shell's inside allows, so the clear floor between the hall's mouth and the shell is the most the shell
//! gives; a lobby that doesn't fit the shell's inside is an error.
//!
//! The house lobby itself ([`layout`], [`hall`], [`Frame`], [`Out`]) is shared: the towers' ground level (G3) lays
//! every other stop's `LiftLobby` with it.

pub mod hall;
pub mod layout;
pub mod names;

use geom::Vec3;

use super::pieces::{ParkBox, row, tag};
use super::{LobbyValues, STRUCTURE};
use crate::FacadeError;
use crate::Result;
use crate::game::GameRow;
use crate::game::ceiling::finish;
use crate::lower::limits::EPS;
use crate::lower::{PartRow, Placement};
use crate::names::Mat;
use crate::study::PieceTag;
use crate::study::park::site;
use seoul_core::finishes::FinishKey;

/// The core shell's finish: the study's `stone` (`Kit.SeoulTowers.Finish.TowerConcrete`, the plan's section 12).
pub const SHELL_FINISH: &str = "K:SeoulTowers.TowerConcrete";
/// The study's frame's up (its y).
const UP: usize = 1;
/// The study's horizontal axes, x and z.
const ACROSS: [usize; 2] = [0, 2];

/// The stop's `Lifts` row fields (`seoul_towers_lift.lifts_row`), in plan space: `z` studs above the street, points
/// as plan (x, y, z). LiftTowerRows takes a bank only on a wall across plan x ([`LiftStop::on_plan_x_wall`]).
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
}

impl LiftStop {
    /// Whether its lift wall runs across plan x (`inward` along plan x), the one wall LiftTowerRows builds a bank on.
    pub fn on_plan_x_wall(&self) -> bool {
        self.inward.y.abs() <= crate::lower::limits::EPS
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

/// A local frame in plan space (`seoul_towers_lift.lift_layout`'s): `u` and `v` horizontal unit directions square to
/// each other, heights plan z (the study's y).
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

/// A row-writing context: the frame the rows are laid in, the rows so far and their lights, and the source the rows
/// take (each row its own call).
pub struct Out {
    /// The frame.
    pub frame: Frame,
    /// The rows.
    pub rows: Vec<GameRow>,
    /// Their lights (`part` indexes `rows`).
    pub lights: Vec<crate::game::GameLight>,
    /// The rows' source: its builder, helper and site; each row's call is its index.
    pub source: PieceTag,
}

impl Out {
    /// An empty context laying rows in `frame`, sourced from `source`.
    pub fn new(frame: Frame, source: PieceTag) -> Self {
        Self {
            frame,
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
    let hall_frame = fit(&shell, &shell_frame, &lay, v)?;
    let mut out = Out::new(shell_frame, tag(site::CORE, 0));
    shell.build(&mut out, v)?;
    let shell_rows = out.rows.len();
    out.frame = hall_frame;
    let stop = hall::build(&mut out, &lay, v, floor)?;
    for r in out.rows.iter_mut().skip(shell_rows) {
        in_floor(&mut r.part, floor, v.set);
    }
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

/// The hall's frame (`lift_layout`'s): `u` along plan x toward the glass front's side (`hall_side`'s `s`), `v` plan y,
/// its origin the lobby's middle, pushed from the shell's middle back from the front and sideways away from the way
/// the hall opens by the room the shell's inside leaves the lobby's footprint (`ub` to `um` by `vb0` to `vb1`).
fn fit(shell: &Shell, sf: &Frame, lay: &layout::Layout, v: &LobbyValues) -> Result<Frame> {
    let side = if sf.u.x >= 0.0 { 1.0 } else { -1.0 };
    let (hu, hv) = (Vec3::X * side, Vec3::Y);
    let half = [(lay.um - lay.ub) / 2.0, (lay.vb1 - lay.vb0) / 2.0];
    let t = v.core_wall;
    // In the shell's frame: the footprint's half reach along each axis, and the room the inside leaves it.
    let reach = |a: Vec3| half[0] * hu.dot(a).abs() + half[1] * hv.dot(a).abs();
    let room = [
        (shell.u[1] - shell.u[0]) / 2.0 - t - reach(sf.u),
        (shell.v[1] - shell.v[0]) / 2.0 - t - reach(sf.v),
    ];
    let top = shell.y[0] + v.lobby_h + v.car_slab;
    if room.iter().any(|&r| r < -EPS) || top > shell.y[1] - t + EPS {
        return Err(FacadeError::Data {
            file: "park.json",
            detail: "the garden's core shell is too small for the lift lobby".to_owned(),
        });
    }
    let away = -hu.dot(sf.v);
    let sideways = if away.abs() <= EPS { 0.0 } else { away.signum() };
    let centre = [
        (shell.u[0] + shell.u[1]) / 2.0 - room[0].max(0.0),
        (shell.v[0] + shell.v[1]) / 2.0 + sideways * room[1].max(0.0),
    ];
    Ok(Frame::hall(lay, side, sf.at(centre[0], centre[1], shell.y[0])))
}

/// The core shell in local terms: the block's extent, and the door under the glass front.
struct Shell {
    u: [f64; 2],
    v: [f64; 2],
    y: [f64; 2],
    door_v: [f64; 2],
    door_top: f64,
}

impl Shell {
    /// The back and side walls, the front's two piers and the head over the door, and the roof, each the house's
    /// core wall thick ([`LobbyValues::core_wall`]), the shell's outer faces the block's.
    fn build(&self, out: &mut Out, v: &LobbyValues) -> Result<()> {
        let t = v.core_wall;
        let ([u0, u1], [v0, v1], [y0, y1]) = (self.u, self.v, self.y);
        if u1 - u0 <= 2.0 * t || v1 - v0 <= 2.0 * t || y1 - y0 <= t {
            return Err(FacadeError::Data {
                file: "park.json",
                detail: "the garden's core is too small for the house's core walls".to_owned(),
            });
        }
        let fin = finish(SHELL_FINISH)?;
        let [d0, d1] = self.door_v;
        let walls = [
            ([u0, u0 + t], [v0, v1], [y0, y1]),
            ([u0 + t, u1 - t], [v0, v0 + t], [y0, y1]),
            ([u0 + t, u1 - t], [v1 - t, v1], [y0, y1]),
            ([u1 - t, u1], [v0, d0], [y0, y1]),
            ([u1 - t, u1], [d1, v1], [y0, y1]),
            ([u1 - t, u1], [d0, d1], [self.door_top, y1]),
            ([u0 + t, u1 - t], [v0 + t, v1 - t], [y1 - t, y1]),
        ];
        for (u, w, y) in walls {
            out.add(u, w, y, fin.clone(), STRUCTURE, None);
        }
        Ok(())
    }
}
