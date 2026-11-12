//! Each tower's lobby as built today, the data the ground level re-lays (the plan's section 8 item 1): the lobby's
//! lift row (the core's lift wall), the below-street heads' openings in the floor, the street entrance's keep-clear and
//! the rows of the `Lobby` model's Core, LiftLobby, Fitout and Heads, cut whole from the committed Towers page
//! ([`PAGE_COMMIT`]; one generated file per tower).
//!
//! Today's hall is one storey under a ceiling slab from [`TODAY_CEILING`] to [`TODAY_CEILING_TOP`]
//! (`studio/context/seoul_towers_layout.py` `ZC` and `TOP_GLASS`); the new hall rises to the collar's slab, so rows
//! that reach today's ceiling are re-laid to the new one ([`relay`]).

mod gust;
mod needle;
mod sky_gate;

use seoul_core::facts::tower_key::TowerKey;

/// The main commit whose `studio/context/SeoulPlanTowers*.luau` the data is cut from.
pub const PAGE_COMMIT: &str = "05da309b8";
/// Today's hall ceiling's underside (`seoul_towers_layout.py` `ZC`).
pub const TODAY_CEILING: f64 = 37.6;
/// Today's hall ceiling slab's top (`seoul_towers_layout.py` `TOP_GLASS`): the slab is the top less [`TODAY_CEILING`]
/// thick.
pub const TODAY_CEILING_TOP: f64 = 39.6;
/// Today's hall ceiling's finish (the `lobby_ceiling` rows').
pub const TODAY_CEILING_FINISH: &str = "P:Oak";
/// Today's hall floor's finish (the `lobby_floor` rows').
pub const TODAY_FLOOR_FINISH: &str = "P:Stone";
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

/// What a row carries besides its part, as the page's tables hold it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Extra {
    /// Nothing.
    None,
    /// An interior zone (`Interiors`): the zone's name.
    Interior(&'static str),
    /// A lift door's spot (`Lights`, class `kit:LiftDoorSpot`, its values Kit's): its face, shadows and whether it is on.
    DoorSpot {
        /// The face it shines from.
        face: &'static str,
        /// It casts shadows.
        shadows: bool,
        /// It is on at build.
        enabled: bool,
    },
    /// A sign (`Signs`): its face, text, font, plate finish and kind.
    Sign {
        /// The face it is on.
        face: &'static str,
        /// The text.
        text: &'static str,
        /// The font's Kit name.
        font: &'static str,
        /// The plate's finish.
        finish: &'static str,
        /// The kind.
        kind: &'static str,
    },
}

/// One of today's rows: its sub-model, centre (plan, z above the street), sizes, angles (yaw, pitch, roll), finish,
/// flags (`seoul_rows`' letters), part name and extra.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TodayRow {
    /// The sub-model.
    pub sub: Sub,
    /// The centre.
    pub centre: [f64; 3],
    /// The sizes (sx, sy, sz; sz up when unturned).
    pub size: [f64; 3],
    /// The row angles, degrees.
    pub angles: [f64; 3],
    /// The finish key.
    pub finish: &'static str,
    /// The flag letters.
    pub flags: &'static str,
    /// The part name a reader looks for.
    pub name: Option<&'static str>,
    /// What else the page holds for it.
    pub extra: Extra,
}

impl TodayRow {
    /// A row, in the generated files' argument order.
    #[allow(clippy::too_many_arguments)]
    pub(crate) const fn new(
        sub: Sub,
        centre: [f64; 3],
        size: [f64; 3],
        angles: [f64; 3],
        finish: &'static str,
        flags: &'static str,
        name: Option<&'static str>,
        extra: Extra,
    ) -> Self {
        Self {
            sub,
            centre,
            size,
            angles,
            finish,
            flags,
            name,
            extra,
        }
    }

    /// Its foot and top, for a row standing upright (no pitch or roll).
    pub fn span(&self) -> [f64; 2] {
        [self.centre[2] - self.size[2] / 2.0, self.centre[2] + self.size[2] / 2.0]
    }

    /// Whether it stands upright: no pitch or roll, so its sz is its height.
    pub fn upright(&self) -> bool {
        self.angles[1] == 0.0 && self.angles[2] == 0.0
    }

    /// The row with its foot and top at `z0` and `z1`.
    pub fn with_span(mut self, z0: f64, z1: f64) -> Self {
        self.centre[2] = (z0 + z1) / 2.0;
        self.size[2] = z1 - z0;
        self
    }

    /// The row moved by `d` in plan and `dz` up.
    pub fn moved(mut self, d: [f64; 2], dz: f64) -> Self {
        self.centre = [self.centre[0] + d[0], self.centre[1] + d[1], self.centre[2] + dz];
        self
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
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Today {
    /// The lobby lift row's wall.
    pub lift: LiftWall,
    /// The below-street stair's opening in the floor (`BelowHeads.stair.open`), plan.
    pub stair_open: [[f64; 2]; 4],
    /// The service lift's shaft (`BelowHeads.shaft.poly`), plan.
    pub shaft: [[f64; 2]; 4],
    /// The street entrance's keep-clear (`LobbyOpenings` "entrance": the canopy's 30-wide plan), plan.
    pub entrance: [[f64; 2]; 4],
    /// The drum-side passage (`LobbyOpenings` "joint"), plan.
    pub passage: [[f64; 2]; 4],
    /// The passage's head.
    pub passage_top: f64,
    /// The rows.
    pub rows: &'static [TodayRow],
}

/// The tower's lobby today.
pub fn today(tower: TowerKey) -> &'static Today {
    match tower {
        TowerKey::Gust => &gust::TODAY,
        TowerKey::Needle => &needle::TODAY,
        TowerKey::SkyGate => &sky_gate::TODAY,
    }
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
