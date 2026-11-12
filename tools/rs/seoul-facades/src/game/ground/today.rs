//! Each tower's lobby as built today, the data the ground level re-lays (the plan's section 8 item 1): the lobby's
//! lift row (the core's lift wall), the below-street heads' openings in the floor, the street entrance's keep-clear and
//! the rows of the `Lobby` model's Core, LiftLobby, Fitout and Heads. [`read`] reads them from the committed Towers
//! pages (`studio/context/SeoulPlanTowers*.luau`) at run time through `seoul_core`'s decoder, so the ground level
//! follows the pages whenever they are regenerated.
//!
//! Today's hall is one storey under a ceiling slab from [`TODAY_CEILING`] to [`TODAY_CEILING_TOP`]
//! (`studio/context/seoul_towers_layout.py` `ZC` and `TOP_GLASS`); the new hall rises to the collar's slab, so rows
//! that reach today's ceiling are re-laid to the new one ([`relay`]).

mod names;
mod page;

use geom::frame::{Frame, RowAngles};
use geom::{Vec2, Vec3};
use seoul_core::finishes::FinishKey;

use crate::game::{GameLight, RowFlags};

pub use names::PartName;
pub use page::{TOWERS_SECTION, read};

/// Today's hall ceiling's underside (`seoul_towers_layout.py` `ZC`).
pub const TODAY_CEILING: f64 = 37.6;
/// Today's hall ceiling slab's top (`seoul_towers_layout.py` `TOP_GLASS`): the slab is the top less [`TODAY_CEILING`]
/// thick.
pub const TODAY_CEILING_TOP: f64 = 39.6;
/// Today's hall ceiling's finish, a `Kit.Palette` entry (the `lobby_ceiling` rows' `P:Oak`).
pub const TODAY_CEILING_FINISH: &str = "Oak";
/// Today's hall floor's finish, a `Kit.Palette` entry (the `lobby_floor` rows' `P:Stone`).
pub const TODAY_FLOOR_FINISH: &str = "Stone";
/// Today's hall floor's depth under its top at the street (the `lobby_floor` rows' sz, s2's slab).
pub const TODAY_FLOOR_T: f64 = 1.667;
/// Heights within this of each other are one height: the page's numbers are rounded to 3 decimals.
pub const SAME_Z: f64 = 1e-3;

/// The sub-model of `Lobby` a row is in (`seoul_towers_layout.py` `M_CORE`, `M_LIFT`, `M_FITOUT`, `DP.M_HEADS`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Sub {
    /// The board-formed core and the tower's name.
    Core,
    /// The lift hall: the lift wall, its doors, sills, hall ceiling and returns, and the shaft walls.
    LiftLobby,
    /// The reception desk, floating seating groups, planted trees and the stadium sign's pylon.
    Fitout,
    /// The below-street heads: the stair well's guard and the service lift's shaft and door.
    Heads,
}

/// What a row carries besides its part, as the page's per-part tables hold it.
#[derive(Clone, Debug, PartialEq)]
pub enum Extra {
    /// Nothing.
    None,
    /// An interior zone (`Interiors`): the zone's entry.
    Interior(String),
    /// A light on the row (`Lights`); its `part` is set when the row is placed.
    Light(GameLight),
    /// A sign (`Signs`): its face, text, font, colour and style.
    Sign {
        /// The face it is on.
        face: String,
        /// The text.
        text: String,
        /// The font's Kit name.
        font: String,
        /// The plate's colour (a finish key).
        colour: String,
        /// The style.
        style: String,
    },
}

/// One of today's rows: its sub-model, centre (plan, z above the street), sizes, angles (yaw, pitch, roll), finish,
/// flags, part name and extra.
#[derive(Clone, Debug, PartialEq)]
pub struct TodayRow {
    /// The sub-model.
    pub sub: Sub,
    /// The centre.
    pub centre: [f64; 3],
    /// The sizes (sx, sy, sz; sz up when unturned).
    pub size: [f64; 3],
    /// The row angles, degrees.
    pub angles: [f64; 3],
    /// The finish.
    pub finish: FinishKey,
    /// The flags.
    pub flags: RowFlags,
    /// The part name a reader looks for.
    pub name: Option<PartName>,
    /// What else the page holds for it.
    pub extra: Extra,
}

impl TodayRow {
    /// Its foot and top, for a row standing upright (no pitch or roll).
    pub fn span(&self) -> [f64; 2] {
        [self.centre[2] - self.size[2] / 2.0, self.centre[2] + self.size[2] / 2.0]
    }

    /// Whether it stands upright: no pitch or roll, so its sz is its height.
    pub fn upright(&self) -> bool {
        self.angles[1] == 0.0 && self.angles[2] == 0.0
    }

    /// The row with its foot and top at `z0` and `z1`.
    #[must_use]
    pub fn with_span(mut self, z0: f64, z1: f64) -> Self {
        self.centre[2] = (z0 + z1) / 2.0;
        self.size[2] = z1 - z0;
        self
    }

    /// The row moved by `d` in plan and `dz` up.
    #[must_use]
    pub fn moved(mut self, d: [f64; 2], dz: f64) -> Self {
        self.centre = [self.centre[0] + d[0], self.centre[1] + d[1], self.centre[2] + dz];
        self
    }

    /// Its plan footprint's corners (an upright row's outline in plan).
    pub fn footprint(&self) -> [Vec2; 4] {
        let [yaw, pitch, roll] = self.angles;
        let [cx, cy, cz] = self.centre;
        let f = Frame::from_row(Vec3::new(cx, cy, cz), RowAngles { yaw, pitch, roll });
        let (hx, hy) = (self.size[0] / 2.0, self.size[1] / 2.0);
        [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
            .map(|[a, b]| f.point_to_world(Vec3::new(a * hx, b * hy, 0.0)).plan())
    }
}

/// The lobby lift row's wall today (`Lifts[tower].Lobby`): plan x of the wall's hall face, the hall's side along plan
/// x, the first door's middle (plan y), the doors' pitch and count, the shaft's depth, the cladding's depth and the
/// directory bay's width, framed doors or not, and the call panel's, directory's and staff teleport's points.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct LiftWall {
    /// `faceX`.
    pub face_x: f64,
    /// `inward`, +1 or -1.
    pub inward: f64,
    /// `door1Y`.
    pub door1_y: f64,
    /// `pitch`.
    pub pitch: f64,
    /// `depth`.
    pub depth: f64,
    /// `panelD`.
    pub panel_d: f64,
    /// `bayWidth`.
    pub bay_width: f64,
    /// `doors`.
    pub doors: u32,
    /// `framed`.
    pub framed: bool,
    /// `callPanel` (x, y, z).
    pub call_panel: [f64; 3],
    /// `directory` (x, y, z).
    pub directory: [f64; 3],
    /// `teleport` (x, y, z).
    pub teleport: [f64; 3],
}

/// One tower's lobby today.
#[derive(Clone, Debug, PartialEq)]
pub struct Today {
    /// The lobby lift row's wall.
    pub lift: LiftWall,
    /// The below-street stair's opening in the floor (`BelowHeads.stair.open`), plan.
    pub stair_open: Vec<Vec2>,
    /// The service lift's shaft (`BelowHeads.shaft.poly`), plan.
    pub shaft: Vec<Vec2>,
    /// The street entrance's keep-clear (`LobbyOpenings` "entrance": the canopy's 30-wide plan), plan.
    pub entrance: Vec<Vec2>,
    /// The rows, in page order.
    pub rows: Vec<TodayRow>,
}

/// `row` re-laid in a hall whose ceiling's underside is `ceiling`: a row reaching today's ceiling (or past it, the
/// shaft walls that ran to today's terrace) rises to the new ceiling when it starts at or under `hall_top` (a wall),
/// and moves up with the ceiling when it starts above (a trim under the ceiling); every other row stays.
pub fn relay(row: TodayRow, hall_top: f64, ceiling: f64) -> TodayRow {
    let [z0, z1] = row.span();
    if !row.upright() || z1 < TODAY_CEILING - SAME_Z {
        return row;
    }
    if z0 <= hall_top + SAME_Z {
        row.with_span(z0, ceiling)
    } else {
        row.moved([0.0, 0.0], ceiling - TODAY_CEILING)
    }
}
