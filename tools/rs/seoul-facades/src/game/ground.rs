//! G3: the towers' ground level and stops as game rows (the plan's section 8; brief 64 items 20 to 22).
//!
//! - [`band`]: the study's plinth lowered as its outer band only (the hall inside the glass), the one street entrance
//!   cut through it under a main-face bay's X with its paved forecourt and benches. The study's piers fill the band's
//!   whole depth, so each pier bay is a closed alcove on the plinth's top: seen, not walked (b6's call, which the
//!   director may revise), so the plinth's top carries no walk, stair or guard.
//! - [`hall`]: the lobby hall inside block 0's glass, fresh and minimal: its floor at the street (open over the
//!   below-street heads and round the lift shafts) under the collar's slab, the core bank's `LiftLobby` (GUST's: the
//!   house elevator hall's place and core shell, [`house_hall`]) and the heads' guard and shaft walls under
//!   `Lobby.Heads`.
//! - [`stops`]: every stop's `LiftLobby`, the house lift lobby L5 ported ([`crate::game::park::lobby`], shared), laid
//!   locally and turned square to its tower: the hall's, NEEDLE's sky stop on its first crown tier, each of these in
//!   its core shell, and SKY GATE's six leg terraces and its legs' park stops ([`legs`]); every lift row G5's banks read
//!   ([`LiftRow`]) and each stop's reserved volume ([`StopVolume`]), GUST's junction storey's among them (MOONLIGHT's
//!   building's, inside its warm prism lowered hollow).
//! - [`check`]: the walk and guard flood and the study-solid intrusion test the tests run, and the predicates that pick
//!   the study prisms the ground level replaces ([`check::is_plinth`], [`check::is_junction_glow`]).
//! - [`joint`]: the junction seat's game side: the tower doors through the bay glass with their leaves standing open,
//!   the hall's floor clear of the seat's floor.
//! - [`places`]: the places kept from today's towers as values (the heads Below lands, the street entrance's side),
//!   read from the committed Towers pages.
//!
//! [`layout`] gives the rows ([`GameOut`]) with what a `GameOut` can't carry: each element's model path, the lift rows,
//! the study pieces the ground level changes or needs changed ([`StudyChange`]), the rows' signs and zones, the stops'
//! volumes and the walks the tests check. [`ground`] is its rows alone.

mod band;
pub mod check;
mod geo;
mod hall;
pub mod house_hall;
pub mod joint;
mod legs;
pub mod places;
mod stops;

pub use hall::WALK_CORE;
pub use joint::WALK_EXIT;
pub use legs::{WALK_LEG, WALK_PARK};

use std::collections::BTreeMap;

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

pub use stops::{JUNCTION, LOBBY, LiftRow, SKY_FLOOR, SKY_GARDEN, StopRole, StopVolume};

use crate::Result;
use crate::game::junction::{GLAZING, Switch};
use crate::game::park::LobbyValues;
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::finish::finish;
use crate::lower::opening::Door;
use crate::lower::place::Placement;
use crate::lower::row::PartRow;
use crate::names::{Builder, ElementId, ElementKind, Helper, Mat, StudyTower};
use crate::study::poly::{Edge, Offset, Poly, edges, offset};
use crate::study::site::StadiumBay;
use crate::study::{PieceTag, Tower};
use places::Places;
/// The model a tower's lobby hall is (`seoul_towers_layout.py` `M_LOBBY`); Below lands its heads in it.
pub const M_LOBBY: &str = "Lobby";
/// The hall's floor and ceiling.
pub const M_SHELL: &str = "Shell";
/// The street lobby's core: the house's core walls round its `LiftLobby` (`M_CORE`); its element's rows go into the
/// `Lobby` Model (`run::floors`).
pub const M_CORE: &str = "Core";
/// A stop's lift hall, the model a lift row's path names (`M_LIFT`).
pub const M_LIFT: &str = "LiftLobby";
/// The hall's fit-out (`M_FITOUT`).
pub const M_FITOUT: &str = "Fitout";
/// The below-street heads (`seoul_towers_lobby_design_plan.py` `M_HEADS`): Below builds its landing door at this path.
pub const M_HEADS: &str = "Heads";
/// The plinth's band.
pub const M_PLINTH: &str = "Plinth";
/// The colonnade's guards and stairs.
pub const M_COLONNADE: &str = "Colonnade";
/// The street entrance's cut, forecourt and benches.
pub const M_ENTRANCE: &str = "Entrance";
/// The tower doors' open leaves at the junction seat ([`joint`]).
pub const M_JOINT: &str = "Joint";

/// A landing's storey figure (`seoul_towers_lift.py` `storey`, the user's answer 67): its height in metres scaled so
/// the junction's altitude is the lower floor's key. The caller gives the values from their homes: `M_PER_STUD` and
/// `ALTITUDE_M` (`context_plan.py`) and `Kit.Lifts.LOWER`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct StoreyRule {
    /// Metres per stud.
    pub m_per_stud: f64,
    /// The lower floor's key.
    pub lower_storey: f64,
    /// The junction's altitude in metres.
    pub altitude_m: f64,
}

impl StoreyRule {
    /// The figure of a landing at `z` above the street.
    pub fn storey(&self, z: f64) -> u32 {
        // A storey figure is a small whole number (the towers run to a few hundred).
        (z * self.m_per_stud * self.lower_storey / self.altitude_m)
            .round()
            .max(0.0) as u32
    }
}

/// A study piece the ground level changes, or needs changed by its owner, and a conflict it leaves.
#[derive(Clone, Debug, PartialEq)]
pub enum StudyChange {
    /// The plinth's prisms (`collar`, html line 483: stone, 0 to 12, the builder's collar call `site`) are lowered as
    /// the band outside block 0's glass: their plan area and the band's (the entrance's cut taken out).
    PlinthBand {
        /// The collar call's tag fields: the builder and the html line of its call.
        builder: Builder,
        /// The html line of the builder's `collar` call.
        site: u32,
        /// The study prisms' plan area.
        study_area: f64,
        /// The band's.
        band_area: f64,
    },
    /// The entrance's cut through the band: the edge, its span along it, its plan outline and area, and the foot and
    /// head of the opening it needs in the hall's glass.
    EntranceCut {
        /// Block 0's edge.
        edge: usize,
        /// Its span along the edge.
        u: [f64; 2],
        /// Its plan outline (counter-clockwise).
        poly: Vec<Vec2>,
        /// Its plan area.
        area: f64,
        /// The glass opening's foot and head.
        z: [f64; 2],
    },
    /// An opening the walk needs through a study piece the ground level doesn't own (made by the piece's owner): what
    /// it is, its plan span and its height span.
    Opening {
        /// What it opens.
        what: &'static str,
        /// Its plan span.
        at: [Vec2; 2],
        /// Its foot and head.
        z: [f64; 2],
    },
    /// A row of the ground level entering a study solid deeper than the check's tolerance: the study piece, the row
    /// and the depth.
    Intrusion {
        /// The study piece.
        study: PieceTag,
        /// The ground level's row.
        row: PieceTag,
        /// How deep.
        depth: f64,
    },
    /// A doorway into the hall (the facts' `doors`): a tower door at the junction seat or the street entrance, its
    /// middle on the hall's glass line, its clear width, frame and head, and the glass line's inner face across it.
    Doorway {
        /// `stadium` (a tower door behind a Stadium entrance) or `street`.
        kind: &'static str,
        /// Its middle on the glass line, in plan.
        centre: Vec2,
        /// Its clear width.
        clear: f64,
        /// Its frame's width (none at the street entrance).
        frame: f64,
        /// Its head.
        head: f64,
        /// The glass line's inner face across it, in plan.
        glass: [Vec2; 2],
    },
    /// The hall and the junction seat as the facts give them: the hall floor's outline (block 0's) and its floor and
    /// ceiling, the ground lift core's outline, the column casings, piers and jambs standing in or bounding the hall
    /// and the passage (plan outlines with their foot and top).
    HallFacts {
        /// The hall floor's outline.
        outline: Vec<Vec2>,
        /// Its floor.
        floor: f64,
        /// Its ceiling.
        ceiling: f64,
        /// The ground lift core's outline.
        core: Vec<Vec2>,
        /// The columns' casings and the piers.
        columns: Vec<(Vec<Vec2>, [f64; 2])>,
        /// The passage's jambs.
        jambs: Vec<(Vec<Vec2>, [f64; 2])>,
    },
    /// A study prism the lowering makes hollow, its side faces only, so a stop stands inside it
    /// ([`check::is_junction_glow`]): the prism and why.
    Hollow {
        /// The prism.
        study: PieceTag,
        /// Why.
        why: &'static str,
    },
}

/// A walk the tests check: from a point to a point (z the floor's level), at a clear width.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Walk {
    /// What it is.
    pub name: &'static str,
    /// Where it starts.
    pub from: Vec3,
    /// Where it ends.
    pub to: Vec3,
    /// The clear width it needs.
    pub width: f64,
}

/// A study wall the walks meet (the hall's glass, a leg's inner face): a plan segment from `z[0]` to `z[1]`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct StudyWall {
    /// Its plan ends.
    pub at: [Vec2; 2],
    /// Its foot and head.
    pub z: [f64; 2],
}

/// A study floor the walks cross (a slab the study draws under a stop): its plan outline and its top.
#[derive(Clone, Debug, PartialEq)]
pub struct StudyFloor {
    /// Its plan outline (convex).
    pub poly: Vec<Vec2>,
    /// Its top.
    pub z: f64,
}

/// The ground level of one tower.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Ground {
    /// The rows and lights.
    pub out: GameOut,
    /// Each element's model path under the tower's model.
    pub models: BTreeMap<ElementId, Vec<&'static str>>,
    /// The lift rows, one per stop.
    pub lifts: Vec<LiftRow>,
    /// The study pieces changed or to change.
    pub changes: Vec<StudyChange>,
    /// The stops' doors through the study's glass the lowering cuts (`lower::opening`): SKY GATE's park stops'.
    pub doors: Vec<Door>,
    /// The walks.
    pub walks: Vec<Walk>,
    /// The study walls the walks meet, less the openings.
    pub walls: Vec<StudyWall>,
    /// The study floors the walks cross.
    pub floors: Vec<StudyFloor>,
    /// Block 0's outline in plan: outside it the street is at 0.
    pub outline: Vec<Vec2>,
    /// Where a walk goes on off the ground level's floors, onto another owner's, whose edges that owner guards: Below's
    /// stair and service lift rising through the hall's floor, and the park's walks (L5's, checked by its own walk test).
    pub ways: Vec<Vec<Vec2>>,
    /// Each stop's reserved volume: what must keep out of it (the lit rooms behind its glass).
    pub stops: Vec<StopVolume>,
    /// The passage floor's samples the checks stand on a floor (`joint`: from the drum seam to the hall's floor).
    pub passage: Vec<Vec2>,
    /// The tower doors' leaves (`joint`).
    pub leaves: Vec<DoorLeaf>,
}

/// A tower door's leaf for the stadium doors runtime (`names::doors`): its rows in its element (the leaf, then its
/// pull), its entrance's name, the side it shuts on (-1 or 1), its track, and its open and closed poses (a row's centre
/// and angles: x, y, z, yaw, pitch, roll).
#[derive(Clone, Debug, PartialEq)]
pub struct DoorLeaf {
    /// Its element.
    pub element: ElementId,
    /// Its rows there.
    pub rows: Vec<usize>,
    /// Its entrance.
    pub entrance: String,
    /// The side it shuts on.
    pub side: i8,
    /// Its track.
    pub track: u8,
    /// Its open pose, as built.
    pub open: [f64; 6],
    /// Its closed pose.
    pub closed: [f64; 6],
}

/// What every part of the ground level reads.
pub(crate) struct Ctx<'a> {
    /// The tower.
    pub tower: TowerKey,
    /// Its placement.
    pub place: &'a Placement,
    /// Where its collar meets the stadium.
    pub bay: &'a StadiumBay,
    /// Block 0's edges, study frame.
    pub edges: Vec<Edge>,
    /// The places kept from today's tower.
    pub places: &'a Places,
    /// The house lift lobby's values.
    pub lobby: &'a LobbyValues,
    /// The study's pieces.
    pub study: &'a Tower,
    /// The move's junction switch (`game::junction`): on, GUST's warm junction prism is the junction's glazing, not a
    /// hollow study prism.
    pub glazing: Switch,
}

impl Ctx<'_> {
    /// An element of the ground level.
    pub fn id(&self, kind: ElementKind, b: u32, f: u32) -> ElementId {
        ElementId::new(self.tower, kind, b, f, 0)
    }

    /// Block 0's outline in plan, as drawn.
    pub fn outline(&self) -> Vec<Vec2> {
        hall_outline(self.bay, self.place)
    }

    /// The tower's finish of study material `mat` (`lower::finish`).
    pub fn finish(&self, mat: Mat) -> FinishKey {
        finish(mat, self.tower)
    }
}

/// The ground level as it is built: the rows and the tags they take.
pub(crate) struct Acc {
    /// What is built.
    pub g: Ground,
    /// The tower's builder.
    pub builder: Builder,
    /// Each site's next call.
    calls: BTreeMap<u32, u32>,
}

impl Acc {
    /// The next tag of a row standing for the study's call at html line `site` through `helper`.
    pub fn tag(&mut self, helper: Helper, site: u32) -> PieceTag {
        let call = self.calls.entry(site).or_insert(0);
        let tag = PieceTag {
            builder: self.builder,
            helper,
            site,
            call: *call,
        };
        *call += 1;
        tag
    }

    /// Adds a row to `id` in the model `path`; its index in the element.
    pub fn push(&mut self, id: ElementId, part: PartRow, flags: RowFlags, name: Option<&'static str>) -> usize {
        let rows = self.g.out.rows.entry(id).or_default();
        rows.push(GameRow { part, flags, name });
        rows.len() - 1
    }

    /// Names `id`'s model path.
    pub fn model(&mut self, id: ElementId, path: &[&'static str]) {
        self.g.models.insert(id, path.to_vec());
    }
}

/// A part players and the updraft meet.
pub(crate) const SOLID: RowFlags = RowFlags {
    collide: true,
    seat: false,
    shadow: true,
};

/// The study builder that draws `tower`.
pub(crate) fn builder_of(tower: TowerKey) -> Builder {
    match StudyTower::of_tower_key(tower) {
        StudyTower::Gust => Builder::Gust,
        StudyTower::Needle => Builder::Needle,
        StudyTower::Gate => Builder::Gate,
    }
}

/// The hall's floor's outline in plan: block 0's outline ([`block0`]) as drawn, its edges' starts in order.
pub fn hall_outline(bay: &StadiumBay, place: &Placement) -> Vec<Vec2> {
    edges(&block0(bay)).iter().map(|e| geo::plan2(place, e.a)).collect()
}

/// Block 0's outline: the collar's outline (`bay.o`, block 0 moved [`band::PROUD`] out) moved back in.
fn block0(bay: &StadiumBay) -> Poly {
    offset(&bay.o, Offset::Uniform(-band::PROUD))
}

/// What the ground level reads besides the tower: the places kept from today's tower, the house lift lobby's values and
/// the storey rule.
pub struct Inputs<'a> {
    /// The places.
    pub places: &'a Places,
    /// The lift lobby's values.
    pub lobby: &'a LobbyValues,
    /// The storey rule.
    pub storey: &'a StoreyRule,
}

/// The ground level of the built tower `t` (its collar's `bay`, as its builder returns it, placed by `place`): its
/// rows, models, lift rows, study changes, stop volumes and walks. Its rows are tested for intrusion into `t`'s pieces
/// ([`check::intrusions`]); each is a [`StudyChange::Intrusion`]. The move's junction is the run's ([`GLAZING`]).
pub fn layout(t: &Tower, bay: &StadiumBay, place: &Placement, inputs: &Inputs<'_>) -> Result<Ground> {
    layout_switched(t, bay, place, inputs, GLAZING)
}

/// [`layout`] with the move's junction `glazing` given: on, GUST's warm junction prism is the junction's glazing, so
/// it is no hollow study prism ([`StudyChange::Hollow`]) and no study solid the checks read; the junction storey keeps
/// its reserved volume ([`stops::JUNCTION`]).
pub fn layout_switched(
    t: &Tower,
    bay: &StadiumBay,
    place: &Placement,
    inputs: &Inputs<'_>,
    glazing: Switch,
) -> Result<Ground> {
    let tower = place.tower;
    let poly = block0(bay);
    let ctx = Ctx {
        tower,
        place,
        bay,
        edges: edges(&poly),
        places: inputs.places,
        lobby: inputs.lobby,
        study: t,
        glazing,
    };
    let mut acc = Acc {
        g: Ground::default(),
        builder: builder_of(tower),
        calls: BTreeMap::new(),
    };
    let entrance = band::build(&ctx, &mut acc)?;
    let f = ctx.edges[entrance.edge];
    let door = geo::plan2(ctx.place, crate::study::poly::fpt(&f, entrance.uc, 0.0));
    let core = stops::core_place(&ctx, door)?;
    hall::build(&ctx, &mut acc, &entrance, core, inputs.places)?;
    joint::build(&ctx, &mut acc)?;
    stops::build(&ctx, &mut acc, core, inputs.storey)?;
    legs::build(&ctx, &mut acc, inputs.storey)?;
    let band: Vec<ElementId> = acc
        .g
        .models
        .iter()
        .filter(|(_, path)| path.as_slice() == [M_PLINTH])
        .map(|(id, _)| *id)
        .collect();
    let hits = check::intrusions_switched(&acc.g.out, t, place, &band, &acc.g.doors, inputs.lobby.set, glazing)?;
    acc.g.changes.extend(hits);
    Ok(acc.g)
}

/// The element holding the hall's heads (`Lobby.Heads`): Below's stair guard, the service shaft's walls and its door.
pub fn heads_element(tower: TowerKey) -> ElementId {
    ElementId::new(tower, ElementKind::Lobby, hall::B_HALL, hall::F_HEADS, 0)
}

/// The ground level's rows and lights ([`layout`]'s).
pub fn ground(t: &Tower, bay: &StadiumBay, place: &Placement, inputs: &Inputs<'_>) -> Result<GameOut> {
    Ok(layout(t, bay, place, inputs)?.out)
}
