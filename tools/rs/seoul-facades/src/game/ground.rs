//! G3: the towers' ground level and stops as game rows (the plan's section 8; brief 64 items 20 to 22).
//!
//! - [`band`]: the study's plinth lowered as its outer band only (the hall inside the glass), the one street entrance
//!   cut through it under a main-face bay's X with its paved forecourt and benches. The study's piers fill the band's
//!   whole depth, so each pier bay is a closed alcove on the plinth's top: seen, not walked (b6's call, which the
//!   director may revise), so the plinth's top carries no walk, stair or guard.
//! - [`hall`]: the lobby hall inside block 0's glass, its floor at the street (open over the below-street heads), its
//!   ceiling under the collar's slab, and today's core, lift lobby, fit-out and heads re-laid at their places, with a
//!   primary route kept clear from the entrance to the lift hall's mouth.
//! - [`stops`]: the sky stops' shells and `LiftLobby` models (GUST's junction, inside its warm prism lowered hollow;
//!   NEEDLE's first crown tier; SKY GATE's six leg terraces and its legs' park stops, [`legs`]), every lift row G5's
//!   banks read ([`LiftRow`]) and each stop's reserved volume ([`StopVolume`]).
//! - [`check`]: the walk and guard flood and the study-solid intrusion test the tests run, and the predicates that pick
//!   the study prisms the ground level replaces ([`check::is_plinth`], [`check::is_junction_glow`]).
//! - [`today`]: today's lobby, read from the committed Towers pages.
//!
//! [`layout`] gives the rows ([`GameOut`]) with what a `GameOut` can't carry: each element's model path, the lift rows,
//! the study pieces the ground level changes or needs changed ([`StudyChange`]), the rows' signs and zones, the stops'
//! volumes and the walks the tests check. [`ground`] is its rows alone.

mod band;
pub mod check;
mod geo;
mod hall;
mod legs;
mod stops;
pub mod today;

use std::collections::BTreeMap;

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

pub use stops::{LiftRow, StopVolume};

use crate::Result;
use crate::game::{GameOut, GameRow, RowFlags};
use crate::lower::place::Placement;
use crate::lower::row::PartRow;
use crate::lower::finish::finish;
use crate::names::{Builder, ElementId, ElementKind, Helper, Mat, StudyTower};
use crate::study::poly::{Edge, Offset, Poly, edges, offset};
use crate::study::site::StadiumBay;
use crate::study::{PieceTag, Tower};
use today::{Extra, Today};
/// The model a tower's lobby hall is (`seoul_towers_layout.py` `M_LOBBY`); Below lands its heads in it.
pub const M_LOBBY: &str = "Lobby";
/// The hall's floor and ceiling.
pub const M_SHELL: &str = "Shell";
/// The board-formed core (`M_CORE`).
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
    /// The plinth's prisms (`collar`, html line 455: stone, 0 to 12, the builder's collar call `site`) are lowered as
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
    /// The entrance's cut through the band: the edge, its span along it and its plan area.
    EntranceCut {
        /// Block 0's edge.
        edge: usize,
        /// Its span along the edge.
        u: [f64; 2],
        /// Its plan area.
        area: f64,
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
    /// The signs and interior zones on rows: the element, the row's index in it and what it carries.
    pub extras: Vec<(ElementId, usize, Extra)>,
    /// The walks.
    pub walks: Vec<Walk>,
    /// The study walls the walks meet, less the openings.
    pub walls: Vec<StudyWall>,
    /// The study floors the walks cross.
    pub floors: Vec<StudyFloor>,
    /// Block 0's outline in plan: outside it the street is at 0.
    pub outline: Vec<Vec2>,
    /// Where a walk goes on off the ground level's floors: Below's stair rising through the hall's floor (today's
    /// heads' stair opening). Its edges aren't drops.
    pub ways: Vec<Vec<Vec2>>,
    /// Each stop's reserved volume: what must keep out of it (the lit rooms behind its glass).
    pub stops: Vec<StopVolume>,
    /// Today's fit-out rows left out because their group meets the hall's primary route.
    pub cleared: Vec<today::TodayRow>,
}

/// What every part of the ground level reads.
pub(crate) struct Ctx<'a> {
    /// The tower.
    pub tower: TowerKey,
    /// Its placement.
    pub place: &'a Placement,
    /// Where its collar meets the stadium.
    pub bay: &'a StadiumBay,
    /// Block 0's outline, study frame.
    pub poly: Poly,
    /// Its edges.
    pub edges: Vec<Edge>,
    /// Today's lobby.
    pub today: &'a Today,
    /// The study's pieces.
    pub study: &'a Tower,
}

impl Ctx<'_> {
    /// An element of the ground level.
    pub fn id(&self, kind: ElementKind, b: u32, f: u32) -> ElementId {
        ElementId::new(self.tower, kind, b, f, 0)
    }

    /// Block 0's outline in plan, as drawn.
    pub fn outline(&self) -> Vec<Vec2> {
        self.edges.iter().map(|e| geo::plan2(self.place, e.a)).collect()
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
/// A seat.
pub(crate) const SEAT: RowFlags = RowFlags {
    collide: true,
    seat: true,
    shadow: true,
};

/// The study builder that draws `tower`.
fn builder_of(tower: TowerKey) -> Builder {
    match StudyTower::of_tower_key(tower) {
        StudyTower::Gust => Builder::Gust,
        StudyTower::Needle => Builder::Needle,
        StudyTower::Gate => Builder::Gate,
    }
}

/// Block 0's outline: the collar's outline (`bay.o`, block 0 moved [`band::PROUD`] out) moved back in.
fn block0(bay: &StadiumBay) -> Poly {
    offset(&bay.o, Offset::Uniform(-band::PROUD))
}

/// The ground level of the built tower `t` (its collar's `bay`, as its builder returns it, placed by `place`, its lobby
/// today `today`): its rows, models, lift rows (storeys by `storey`), study changes, stop volumes and walks. Its rows
/// are tested for intrusion into `t`'s pieces ([`check::intrusions`]); each is a [`StudyChange::Intrusion`].
pub fn layout(
    t: &Tower,
    bay: &StadiumBay,
    place: &Placement,
    today: &Today,
    storey: &StoreyRule,
) -> Result<Ground> {
    let tower = place.tower;
    let poly = block0(bay);
    let ctx = Ctx {
        tower,
        place,
        bay,
        edges: edges(&poly),
        poly,
        today,
        study: t,
    };
    let mut acc = Acc {
        g: Ground::default(),
        builder: builder_of(tower),
        calls: BTreeMap::new(),
    };
    let tpl = stops::Template::of(&ctx)?;
    let entrance = band::build(&ctx, &mut acc)?;
    hall::build(&ctx, &mut acc, &entrance, &tpl)?;
    stops::build(&ctx, &mut acc, &tpl, storey)?;
    let hits = check::intrusions(&acc.g.out, t, place);
    acc.g.changes.extend(hits);
    Ok(acc.g)
}

/// The ground level's rows and lights ([`layout`]'s).
pub fn ground(
    t: &Tower,
    bay: &StadiumBay,
    place: &Placement,
    today: &Today,
    storey: &StoreyRule,
) -> Result<GameOut> {
    Ok(layout(t, bay, place, today, storey)?.out)
}
