//! L5: SKY GATE's park as a place (the plan's section 6 items 4 and 7, section 8 item 6), laid on the study's park
//! (`study::park`, read from the built [`Tower`] by its sites, [`pieces`]). No study piece moves or changes size; the
//! package adds what the study's pieces stand in for:
//!
//! - **Collision** ([`study_flags`]): the flags of the park's own study pieces, for the element rule (L7) to apply to
//!   their lowered rows: every walk surface the study draws ([`WALK_SITES`]: the forecourts, paths, deck, stairs, pool
//!   landing and rims, stepping stones, the jeongja's plinth and floor) and the glass guards collide; the water and
//!   the lobby's glass front don't, so players wade the pool and walk into the lobby.
//! - **Treads and cheeks** ([`stairs`]): the flights' upper steps, so no step is over a riser, and the stone cheeks
//!   beside them the study leaves out.
//! - **Seats** ([`seats`]): the benches' Seats.
//! - **Lights** ([`lights`]): the 15 bollards and 4 uplights, each on a carrier of its own.
//! - **The lift lobby** ([`lobby`]): the core block replaced by a shell with today's `LiftLobby` inside, and the
//!   `SkyFloor` stop's fields.
//! - **Guards** ([`guards`]): the study's glass guards along both open edges stop short of the legs, so the game
//!   closes each end to the leg. Inside them no drop beside a walk reaches two risers (the garden plan's rule,
//!   `studio/context/skygarden_plan.py`'s `check_drops`), so no other guard is needed (`tests/game_park_walk.rs`).
//! - **Pieces built properly** ([`REBUILT_SITES`], brief 64 item 31.3): the study pieces at these sites ship as no
//!   lowered rows ([`ParkOut::replaced`]); `game::planting` writes the rows that replace them into the pieces' own
//!   elements.
//!
//! Elements: the treads, cheeks, guard ends, Seats and light carriers are `towers.<tower>.garden.0.0.0` ([`GARDEN`]);
//! the lobby is the `SkyFloor` stop's lobby element ([`LOBBY`], `Floor::SkyFloor`'s slot), its model the stop's
//! `LiftLobby`.
//!
//! The house's values ([`ParkValues`]) are Plan's and Kit's, which this crate doesn't read: the caller passes them.

pub mod guards;
pub mod jeongja;
pub mod lights;
pub mod lobby;
pub mod pieces;
pub mod seats;
pub mod solids;
pub mod stairs;
pub mod stones;

use super::elements::Floor;
use super::{GameOut, RowFlags};
use crate::Result;
use crate::lower::Placement;
use crate::names::{Builder, ElementId, ElementKind};
use crate::study::park::site;
use crate::study::{PieceTag, Tower};
pub use lobby::LiftStop;
pub use pieces::{ParkBox, park_boxes};

/// The study's walk surfaces (`study::park::site`): what players stand on.
pub const WALK_SITES: [u32; 10] = [
    site::FORECOURT,
    site::PAVING,
    site::STAIRS,
    site::DECK,
    site::LANDING,
    site::RIMS_ALONG_X,
    site::RIMS_ALONG_Y,
    site::STONES,
    site::PLINTH,
    site::FLOOR,
];
/// The study's pieces players pass through: the pool's water and the lift lobby's glass front.
pub const OPEN_SITES: [u32; 2] = [site::WATER, site::CORE_GLASS];

/// The study sites whose pieces the game builds properly in place of their lowered rows.
pub const REBUILT_SITES: [u32; 9] = [
    site::PINE_TRUNKS,
    site::CULMS,
    site::STONES,
    site::POSTS,
    site::ROOF_CEILING,
    site::EAVE,
    site::EAVE_LINE,
    site::ROOF,
    site::FINIAL,
];

/// A walk surface or a guard: it collides and casts its shadow.
pub const WALK_FLAGS: RowFlags = RowFlags {
    collide: true,
    seat: false,
    shadow: true,
};
/// Structure (`seoul_rows`' `S`): it collides and casts its shadow.
pub const STRUCTURE: RowFlags = WALK_FLAGS;
/// A door leaf (no flag in `seoul_towers_lift.py`): it collides.
pub const DOOR: RowFlags = WALK_FLAGS;
/// Decor (`D`): no collision.
pub const DECOR: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: true,
};
/// Decor without a shadow (`DN`).
pub const DECOR_DARK: RowFlags = RowFlags {
    collide: false,
    seat: false,
    shadow: false,
};

/// The house's values the park is built with, each read by the caller from its home.
#[derive(Clone, Debug, PartialEq)]
pub struct ParkValues {
    /// Plan.STAIR_RISER: the most one step rises (`studio/Workspace.README.lua` section 2).
    pub riser: f64,
    /// Plan.SEAT_PITCH: one sitter's width along a bench.
    pub seat_pitch: f64,
    /// Kit.Detail.SEAT_T: a Seat's thickness.
    pub seat_t: f64,
    /// A stair cheek's width in the garden plan's studs (`studio/context/skygarden_plan.py` CHEEK).
    pub cheek: f64,
    /// The lift lobby's.
    pub lobby: LobbyValues,
}

/// The lift lobby's values, as `studio/context/seoul_towers_lift.py` and `seoul_towers_layout.py` read them.
#[derive(Clone, Debug, PartialEq)]
pub struct LobbyValues {
    /// Plan.LIFT_DOOR.
    pub lift_door: f64,
    /// Plan.LIFT_DOOR_H.
    pub lift_door_h: f64,
    /// Plan.LIFT_SIZE.
    pub lift_size: f64,
    /// Plan.LIFT_PITCH.
    pub lift_pitch: f64,
    /// Plan.LOBBY_WALL.
    pub lobby_wall: f64,
    /// The shaft's depth: (Plan.LOBBY[1] - Plan.LOBBY_WALL) - (Plan.CORE[1] + Plan.CORE_WALL) (`SHAFT_D`).
    pub shaft_d: f64,
    /// Plan.CORE_WALL.
    pub core_wall: f64,
    /// Plan.LOBBY_H.
    pub lobby_h: f64,
    /// Plan.DOOR_H.
    pub door_h: f64,
    /// Kit.Detail.FINISH_T: a floor finish's thickness on its slab (the house's lift lobby floor's).
    pub finish_t: f64,
    /// Kit.Detail.LOBBY_CEILING_T (`CAR_SLAB`).
    pub car_slab: f64,
    /// Kit.Detail.LEAF_T.
    pub leaf_t: f64,
    /// Kit.Detail.SEAM_W.
    pub seam_w: f64,
    /// Kit.Detail.RECESS.
    pub recess: f64,
    /// Kit.Detail.PANELLING_D (`PANEL_D`).
    pub panel_d: f64,
    /// Kit.Detail.UMBRA_POT_H (`WAINSCOT_H`, Kit.LiftHall.WAINSCOT_H).
    pub wainscot_h: f64,
    /// Kit.LiftHall.GLOW_SLOTS.
    pub glow_slots: usize,
    /// Twice Kit.Detail.MULLION (`DOWNLIGHT`).
    pub downlight: f64,
    /// Kit.Detail.COPLANAR_SET (`SET`).
    pub set: f64,
    /// b3's clear floor before the doors (`seoul_towers_lift.FRONT_CLEAR`).
    pub front_clear: f64,
    /// The bank's cars (answer 52, `seoul_towers_lift.LIFTS`).
    pub lifts: usize,
}

/// The park's game side: its rows and lights, the stop, and the study pieces the package replaces.
#[derive(Clone, Debug, PartialEq)]
pub struct ParkOut {
    /// The rows and lights by element.
    pub out: GameOut,
    /// The `SkyFloor` stop, when the park has a core.
    pub stop: Option<LiftStop>,
    /// The lobby element's rows in its `LiftLobby` model: from this index on (the shell's come first), when the park
    /// has a core.
    pub lobby_model: Option<usize>,
    /// The study pieces game rows replace (the core block, then the pieces at [`REBUILT_SITES`]): the run passes them
    /// to `lower` as its `core`, which reports each `Replaced` by its object (`lower::replaced_object`) with no rows.
    pub replaced: Vec<PieceTag>,
}

/// The garden's element: treads, cheeks, guard ends, Seats and light carriers.
pub fn garden(place: &Placement) -> ElementId {
    element(place, ElementKind::Garden)
}

/// The lift lobby's element.
pub fn lobby_element(place: &Placement) -> ElementId {
    element(place, ElementKind::Lobby)
}

/// The garden's element index (`b`, `f`, `t`).
pub const GARDEN: [u32; 3] = [0, 0, 0];
/// The lobby's element index: the `SkyFloor` stop's lobby slot, `b` its floor's place in [`Floor::ALL`].
pub const LOBBY: [u32; 3] = [Floor::SkyFloor as u32, 0, 0];

fn element(place: &Placement, kind: ElementKind) -> ElementId {
    let [b, f, t] = if kind == ElementKind::Lobby { LOBBY } else { GARDEN };
    ElementId::new(place.tower, kind, b, f, t)
}

/// The park's game side, laid on the park `t` holds (SKY GATE's sink after `build_park`; the guards' ends reach to its
/// legs), placed by `place`.
pub fn park(t: &Tower, place: &Placement, values: &ParkValues) -> Result<ParkOut> {
    let boxes = park_boxes(t);
    let mut rows = stairs::treads(place, &boxes, values)?;
    rows.extend(guards::closers(place, t, &boxes, values)?);
    rows.extend(seats::seats(place, &boxes, values)?);
    let (carriers, lit) = lights::lights(place, &boxes, rows.len())?;
    rows.extend(carriers);
    let mut out = GameOut::default();
    let id = garden(place);
    out.rows.insert(id, rows);
    out.lights.insert(id, lit);
    let lobby = lobby::lobby(place, &boxes, &values.lobby)?;
    let (stop, lobby_model, mut replaced) = match lobby {
        Some(l) => {
            let id = lobby_element(place);
            out.rows.insert(id, l.rows);
            out.lights.insert(id, l.lights);
            (Some(l.stop), Some(l.shell), vec![l.replaced])
        }
        None => (None, None, Vec::new()),
    };
    replaced.extend(rebuilt_tags(t));
    Ok(ParkOut {
        out,
        stop,
        lobby_model,
        replaced,
    })
}

/// The tags of the park's study pieces at [`REBUILT_SITES`]: its boxes, then its primitives, in the sink's order.
pub fn rebuilt_tags(t: &Tower) -> Vec<PieceTag> {
    let rebuilt = |tag: &PieceTag| tag.builder == Builder::Park && REBUILT_SITES.contains(&tag.site);
    let boxes = park_boxes(t).into_iter().map(|b| b.tag);
    let prims = t.prims.iter().map(crate::study::Prim::tag);
    boxes.chain(prims).filter(rebuilt).collect()
}

/// The flags of one of the park's own study pieces, for its lowered row: [`WALK_FLAGS`] on a walk surface and a
/// guard, no collision on [`OPEN_SITES`]; `None` for any other piece (the element rule's).
pub fn study_flags(tag: &PieceTag) -> Option<RowFlags> {
    if tag.builder != Builder::Park {
        None
    } else if WALK_SITES.contains(&tag.site) || tag.site == site::GUARDS {
        Some(WALK_FLAGS)
    } else if OPEN_SITES.contains(&tag.site) {
        Some(DECOR)
    } else {
        None
    }
}
