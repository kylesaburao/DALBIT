//! The stops (the plan's section 8 items 1 and 6; brief 64 items 21 and 22) and the lift rows.
//!
//! Every stop's `LiftLobby` is the house lift lobby (`studio/context/seoul_towers_lift.py`'s, ported by L5 in
//! [`crate::game::park::lobby`] and shared): laid in its local frame, its lift wall across local x (G5's rule), then
//! turned square to its tower about its footprint's middle ([`Turn`], brief 64 item 30.3), by [`lay_lobby`]; its lift
//! row carries the same turn and pivot. A tower's core bank ([`has_core_bank`]: NEEDLE's and SKY GATE's; GUST's way up
//! is the house's lifts, [`super::house_hall`]) stands at one place at each of its floors with one turn, so the bank
//! keeps one wall: in the hall at the street (`Lobby`), and in NEEDLE's first crown tier (on its stone at 3,010) as
//! `SkyFloor`. SKY GATE's sky floor is the park's lift lobby (L5's), so its core bank's `Lobby` takes the park lobby's
//! place and turn; its legs' banks are [`super::legs`]'. Where the stop's floor is the study's, the lobby's rows stop
//! at it. GUST's junction storey (block 2's soffit at 2,001 to the junction's roof at 2,092) holds no stop: it is
//! reserved for MOONLIGHT's building (inside its warm prism, lowered hollow; with the move's junction on, inside the
//! junction's glazing, `game::junction`, which replaces the prism).
//!
//! The core bank's sky stop and its street lobby stand in a core shell of the house's core walls round the lobby, open
//! at its mouth, turned with it ([`core`], the park's [`Shell::round`]): the sky stop's from its floor to its storey's
//! head, the street lobby's from the hall's floor to its ceiling, the collar's slab; each in its floor's Model
//! (`SkyFloor`, `Lobby`: the core's model path `Lobby.Core` names its element, whose rows `run::floors` merges into
//! `Lobby`).
//!
//! Each stop reserves its volume ([`StopVolume`]): the lit rooms behind a stop's glass keep out of it; so does GUST's
//! junction storey, the building's ([`JUNCTION`]).

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;

use super::check::{corners, is_junction_glow};
use super::geo::{self, offset_pts, plan2};
use super::hall::AISLE;
use super::{Acc, Ctx, M_LIFT, StoreyRule, StudyChange, StudyFloor, StudyWall, Walk};
use crate::Result;
use crate::game::park::lobby::hall;
use crate::game::park::lobby::layout::Layout;
use crate::game::park::lobby::{Frame, Out, Shell, Turn};
use crate::game::park::{LiftStop, park_boxes};
use crate::lower::error::LowerError;
use crate::lower::limits::PANEL_DEPTH;
use crate::lower::row::PartRow;
use crate::names::{ElementId, ElementKind, Helper};
use crate::study::poly::chamfer_rect;
use crate::study::{PieceTag, Prim};

/// The lift rows' path root (`Workspace.DalbitSeoul.Towers`) and the separator between its names.
const PATH_ROOT: &str = "Workspace.DalbitSeoul.Towers";
const PATH_SEP: &str = ".";
/// The lift rows' floor keys (`Kit.Lifts.TowerFloors`).
pub const LOBBY: &str = "Lobby";
/// The core bank's sky stop.
pub const SKY_FLOOR: &str = "SkyFloor";
/// The role SKY GATE's park stop names (its core bank's `SkyFloor` row's `role`, `Kit.Lifts.TowerFloors.SkyGarden`):
/// the Sky Garden's names, as its legs' park stops read (brief 67 answer 2). Every other row's role is its floor key.
pub const SKY_GARDEN: &str = "SkyGarden";
/// The key of GUST's junction storey's reserved volume: MOONLIGHT's building's, no stop's.
pub const JUNCTION: &str = "Junction";
/// A stop's element: `towers.<tower>.lobby.<b>.<f>.0`, the core's sky stop at [`B_SKY`], its lift hall at [`F_LIFT`].
pub(crate) const B_SKY: u32 = 2;
pub(crate) const F_SHELL: u32 = 0;
pub(crate) const F_LIFT: u32 = 2;
/// A core bank stop's core shell: after its lift hall and the street hall's heads, so their rows keep their places in
/// the floor's element.
pub(crate) const F_CORE: u32 = 5;
/// NEEDLE's first crown tier (html lines 998 to 1001): its size, corner share, the glass's inset, its floor (`y0 + 10`)
/// and its head (`rt - 14`).
const CROWN: [f64; 2] = [470.0, 0.2929];
const CROWN_GLASS_IN: f64 = 8.0;
const CROWN_FLOOR: f64 = 3010.0;
const CROWN_HEAD: f64 = 3066.0;
/// The html line of NEEDLE's crown glass, the study piece its core stop stands in.
const SITE_CROWN: u32 = 1000;
/// Why GUST's junction prism is lowered hollow.
const JUNCTION_WHY: &str = "MOONLIGHT's building stands inside GUST's junction storey: its warm prism (html line 609) is lowered as its side faces, the glow surface, and nothing solid fills the storey";
/// The walk from a stop's lift out onto its floor.
const WALK_STOP: &str = "a sky stop's lift to its floor";
/// Why a stop can't be laid.
const NO_JUNCTION: &str = "GUST's study has no junction storey prism";
const NO_PARK_LOBBY: &str = "SKY GATE's park has no lift lobby for its core bank";
/// A stop that isn't its bank's lowest, or whose shafts a floor runs under, has no pit.
pub(crate) const NO_PIT: f64 = 0.0;
/// Half: a middle.
const HALF: f64 = 2.0;

/// What a reserved volume is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum StopRole {
    /// A whole storey's floor, from it to the storey's head: NEEDLE's crown tier round its sky stop, GUST's junction
    /// storey (MOONLIGHT's building's).
    Storey,
    /// A core shell's outline round a stop's lift hall, from its floor to its head: SKY GATE's leg stops', GUST's round
    /// the house elevator hall.
    Shell,
    /// The clear landing in front of a core door, from its floor to the hall's ceiling: GUST's house elevator hall's.
    Landing,
}

/// A stop's reserved volume: its plan outline (convex) from its floor to its head, keyed by its floor key, and what it
/// is.
#[derive(Clone, Debug, PartialEq)]
pub struct StopVolume {
    /// The stop's floor key.
    pub floor: &'static str,
    /// What it is.
    pub role: StopRole,
    /// Its plan outline.
    pub poly: Vec<Vec2>,
    /// Its floor and head.
    pub z: [f64; 2],
}

impl StopVolume {
    /// Whether the point `p` (plan, z up) is inside.
    pub fn holds(&self, p: Vec3) -> bool {
        p.z >= self.z[0] && p.z <= self.z[1] && super::check::distance(p.plan(), &self.poly) <= 0.0
    }
}

/// One lift row (`SeoulPlan.Towers.Lifts[tower][floor]`, G5's `LiftTowerRows` contract): its floor key, its bank's wall
/// (`None` for the core's bank), its storey (every stop but the lobby), its `LiftLobby` model's dotted path, and the
/// stop's fields as the house lobby gives them ([`LiftStop`], its points at the floor: the page writer adds
/// `Kit.Lifts.CallPanel.z` and `Directory.z` and writes `framed` as `seoul_towers_lift.FRAMED`, as for the park's stop).
#[derive(Clone, Debug, PartialEq)]
pub struct LiftRow {
    /// The floor key.
    pub floor: &'static str,
    /// The bank's wall.
    pub wall: Option<&'static str>,
    /// The storey.
    pub storey: Option<u32>,
    /// The `LiftLobby` model's path.
    pub path: String,
    /// The stop.
    pub stop: LiftStop,
    /// Each car's shaft's plan outline (from the shafts' back to the lift wall's back, across the car), turned.
    pub shafts: Vec<Vec<Vec2>>,
}

/// A stop's names: its floor key, bank wall, model and storey.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Stop<'a> {
    /// The floor key.
    pub floor: &'static str,
    /// The bank's wall.
    pub wall: Option<&'static str>,
    /// The stop's model under the tower.
    pub model: &'a str,
    /// Its storey.
    pub storey: Option<u32>,
}

/// A laid lobby: its local frame and layout, and its stop (whose turn places the frame in plan).
pub(crate) struct Laid {
    /// The hall's local frame.
    pub frame: Frame,
    /// Its layout.
    pub lay: Layout,
    /// The stop.
    pub stop: LiftStop,
}

impl Laid {
    /// The plan point at (`u`, `v`) in the hall's frame, turned.
    pub fn at(&self, u: f64, v: f64) -> Vec2 {
        self.stop.turn.plan(self.frame.at(u, v, 0.0).plan())
    }

    /// The lobby's footprint's corners (`ub` to `um` by `vb0` to `vb1`).
    pub fn footprint(&self) -> [Vec2; 4] {
        let l = &self.lay;
        [
            self.at(l.ub, l.vb0),
            self.at(l.um, l.vb0),
            self.at(l.um, l.vb1),
            self.at(l.ub, l.vb1),
        ]
    }

    /// The hall's zone's corners: from the lift wall's face to the mouth, across the hall.
    pub fn zone(&self) -> [Vec2; 4] {
        let l = &self.lay;
        [
            self.at(l.uf, l.v0),
            self.at(l.um, l.v0),
            self.at(l.um, l.v1),
            self.at(l.uf, l.v1),
        ]
    }

    /// Each car's shaft's plan outline: from the shafts' back to the lift wall's back, across the shaft.
    pub fn shafts(&self) -> Vec<Vec<Vec2>> {
        let l = &self.lay;
        l.shafts
            .iter()
            .map(|v| {
                vec![
                    self.at(l.u_shaft, v[0]),
                    self.at(l.u_back, v[0]),
                    self.at(l.u_back, v[1]),
                    self.at(l.u_shaft, v[1]),
                ]
            })
            .collect()
    }

    /// The middle of the hall's mouth.
    pub fn mouth(&self) -> Vec2 {
        self.at(self.lay.um, (self.lay.v0 + self.lay.v1) / HALF)
    }

    /// The plan direction the hall opens to.
    pub fn out(&self) -> Vec2 {
        self.stop.turn.dir(self.frame.u).plan()
    }

    /// The plan point of the stop's staff teleport, at its floor.
    pub fn teleport(&self) -> Vec3 {
        self.stop.world(self.stop.teleport)
    }
}

/// A lobby's place: the side (+1 or -1) of local x its hall opens to, and its turn, about its footprint's middle.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Place {
    /// The side.
    pub side: f64,
    /// The turn; its pivot is the footprint's middle.
    pub turn: Turn,
}

/// The local frame and layout of a lobby whose footprint's middle is the plan point `centre`, opening to the `side`
/// (+1 or -1) of local x, unturned.
pub(crate) fn frame(ctx: &Ctx, side: f64, centre: Vec2) -> (Frame, Layout) {
    let lay = Layout::new(ctx.lobby);
    (Frame::hall(&lay, side, centre.at_z(0.0)), lay)
}

/// The local frame, layout and turn of a lobby at `place` ([`frame`] about its turn's pivot).
pub(crate) fn turned(ctx: &Ctx, place: Place) -> (Frame, Layout, Turn) {
    let (f, lay) = frame(ctx, place.side, place.turn.pivot);
    (f, lay, place.turn)
}

/// A row with its foot raised to `floor` (an upright box, its height its z size); `None` when it stands under it.
fn from_floor(mut part: PartRow, floor: f64) -> Option<PartRow> {
    let (z0, z1) = (part.centre.z - part.size.z / HALF, part.centre.z + part.size.z / HALF);
    if z1 <= floor {
        return None;
    }
    if z0 < floor {
        part.size.z = z1 - floor;
        part.centre.z = (z1 + floor) / HALF;
    }
    Some(part)
}

/// Lays the house lift lobby in its local `frame` at the floor `z`, turned by `turn`, into the element `id` (its rows'
/// sources at the study's html line `site`); when the floor is the study's (`study_floor`), the rows stop at it; `pit`
/// is its shafts' pit's depth under the parked car's floor slab ([`hall::build`]; [`NO_PIT`] for none).
pub(crate) fn lay_lobby(
    ctx: &Ctx,
    acc: &mut Acc,
    id: ElementId,
    (frame, lay, turn): (Frame, Layout, Turn),
    z: f64,
    (site, study_floor, pit): (u32, bool, f64),
) -> Result<Laid> {
    let source = PieceTag {
        builder: acc.builder,
        helper: Helper::Inline,
        site,
        call: 0,
    };
    let mut out = Out::new(frame, source);
    out.turn = turn;
    let stop = hall::build(&mut out, &lay, ctx.lobby, z, pit)?;
    out.turn_from(0);
    let Out {
        frame, rows, lights, ..
    } = out;
    let mut index = Vec::with_capacity(rows.len());
    for row in rows {
        let part = if study_floor {
            from_floor(row.part, z)
        } else {
            Some(row.part)
        };
        index.push(part.map(|mut part| {
            part.tag = acc.tag(Helper::Inline, site);
            acc.push(id, part, row.flags, row.name)
        }));
    }
    for mut light in lights {
        if let Some(Some(at)) = index.get(light.part) {
            light.part = *at;
            acc.g.out.lights.entry(id).or_default().push(light);
        }
    }
    Ok(Laid { frame, lay, stop })
}

/// The core shell round the laid lobby `laid` ([`Shell::round`]) from `y[0]` to `y[1]`, turned with it, into the
/// element `id` (its rows' sources at the study's html line `site`).
pub(crate) fn core(ctx: &Ctx, acc: &mut Acc, id: ElementId, laid: &Laid, y: [f64; 2], site: u32) -> Result<()> {
    let source = PieceTag {
        builder: acc.builder,
        helper: Helper::Inline,
        site,
        call: 0,
    };
    let mut out = Out::new(laid.frame, source);
    out.turn = laid.stop.turn;
    Shell::round(&laid.lay, ctx.lobby, y).build(&mut out, ctx.lobby)?;
    out.turn_from(0);
    for row in out.rows {
        let mut part = row.part;
        part.tag = acc.tag(Helper::Inline, site);
        acc.push(id, part, row.flags, row.name);
    }
    Ok(())
}

/// The plan outline round a lobby's rows that reach under its floor at `z` (the shafts and the lift wall's feet).
pub(crate) fn under(acc: &Acc, id: ElementId, z: f64) -> Vec<Vec2> {
    let pts: Vec<Vec2> = acc
        .g
        .out
        .rows
        .get(&id)
        .into_iter()
        .flatten()
        .map(|r| corners(&r.part))
        .filter(|c| c.iter().any(|p| p.z < z))
        .flatten()
        .map(|p| p.plan())
        .collect();
    crate::lower::section::hull(&pts)
}

/// A tag for an error raised before any row: the ground level's first.
fn tag0(ctx: &Ctx) -> PieceTag {
    PieceTag {
        builder: super::builder_of(ctx.tower),
        helper: Helper::Inline,
        site: 0,
        call: 0,
    }
}

/// The dotted path of the stop `model`'s `LiftLobby` in `tower`.
pub fn path(tower: TowerKey, model: &str) -> String {
    [PATH_ROOT, tower.key(), model, M_LIFT].join(PATH_SEP)
}

/// The lift row of `stop` at the laid lobby.
pub(crate) fn row(ctx: &Ctx, stop: Stop<'_>, laid: &Laid) -> LiftRow {
    LiftRow {
        floor: stop.floor,
        wall: stop.wall,
        storey: stop.storey,
        path: path(ctx.tower, stop.model),
        stop: laid.stop.clone(),
        shafts: laid.shafts(),
    }
}

/// Whether `tower` has a core bank: GUST's way up is the house's six lifts (brief 66, the user's answer 10: "Retire
/// it"), whose G elevator hall stands in its ground hall ([`super::house_hall`]).
pub(crate) fn has_core_bank(tower: TowerKey) -> bool {
    tower != TowerKey::Gust
}

/// The core bank's place ([`Place`]). SKY GATE's is its park lobby's (L5's), so the bank keeps one wall, turn and
/// pivot; GUST's and NEEDLE's is the tower's axis, opening toward the street entrance, turned square to the tower.
pub(crate) fn core_place(ctx: &Ctx, entrance: Vec2) -> Result<Place> {
    if ctx.tower == TowerKey::SkyGate {
        let park = crate::game::park::lobby::lobby(ctx.place, &park_boxes(ctx.study), ctx.lobby)?;
        let stop = park.map(|l| l.stop).ok_or_else(|| LowerError::Unmapped {
            tag: tag0(ctx),
            why: NO_PARK_LOBBY,
        })?;
        return Ok(Place {
            side: stop.inward.x.signum(),
            turn: stop.turn,
        });
    }
    let axis = Vec2::new(ctx.place.centre[0], ctx.place.centre[1]);
    let side = if entrance.x >= axis.x { 1.0 } else { -1.0 };
    Ok(Place {
        side,
        turn: Turn::square(ctx.place.yaw_deg, axis, tag0(ctx))?,
    })
}

/// A tower's sky storey: its level, head over it, floor outline (plan), the html line it stands in, and the study prism
/// it stands in (GUST's junction storey, [`is_junction_glow`]), lowered hollow unless the move's junction replaces it.
type Sky = (f64, f64, Vec<Vec2>, u32, Option<PieceTag>);

/// The tower's sky storey ([`Sky`]), if it has one: GUST's junction storey, NEEDLE's first crown tier.
fn sky(ctx: &Ctx) -> Result<Option<Sky>> {
    let plan = |pts: &[[f64; 2]]| geo::ccw(pts.iter().map(|p| plan2(ctx.place, *p)).collect());
    match ctx.tower {
        TowerKey::Gust => {
            let glow = ctx.study.prims.iter().find(|p| is_junction_glow(p));
            let Some(Prim::Prism { pb, y0, y1, tag, .. }) = glow else {
                return Err(LowerError::Unmapped {
                    tag: tag0(ctx),
                    why: NO_JUNCTION,
                }
                .into());
            };
            Ok(Some((*y0, y1 - y0, plan(pb), tag.site, Some(*tag))))
        }
        TowerKey::Needle => {
            let [s, share] = CROWN;
            let tier = chamfer_rect(s, s, share, 0.0);
            let floor = offset_pts(&tier, -(CROWN_GLASS_IN + PANEL_DEPTH));
            Ok(Some((
                CROWN_FLOOR,
                CROWN_HEAD - CROWN_FLOOR,
                plan(&floor),
                SITE_CROWN,
                None,
            )))
        }
        TowerKey::SkyGate => Ok(None),
    }
}

/// Builds the tower's sky storey: its reserved volume, the walks' walls round its floor and its floor, and the study
/// prism lowered hollow for it (none with the move's junction on: the junction's glazing replaces it, and the storey
/// keeps its reserved volume); on a tower with a core bank, the bank's sky stop at the bank's place, its core shell to
/// the storey's head, its lift row and walk.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, place: Place, storey: &StoreyRule) -> Result<()> {
    let Some((z, head, poly, site, hollow)) = sky(ctx)? else {
        return Ok(());
    };
    let bank = has_core_bank(ctx.tower);
    if bank {
        stop(ctx, acc, place, storey, (z, head, site))?;
    }
    // The storey's glazing round its floor, as the walks' walls.
    for i in 0..poly.len() {
        acc.g.walls.push(StudyWall {
            at: [poly[i], poly[(i + 1) % poly.len()]],
            z: [z, z + head],
        });
    }
    acc.g.stops.push(StopVolume {
        floor: if bank { SKY_FLOOR } else { JUNCTION },
        role: StopRole::Storey,
        poly: poly.clone(),
        z: [z, z + head],
    });
    acc.g.floors.push(StudyFloor { poly, z });
    if let Some(study) = hollow.filter(|_| !ctx.glazing.is_on()) {
        acc.g.changes.push(StudyChange::Hollow {
            study,
            why: JUNCTION_WHY,
        });
    }
    Ok(())
}

/// The core bank's sky stop at `place`, on the storey at `z` with `head` over it (its rows' sources at the study's
/// html line `site`): its lobby, its core shell to the storey's head, its walk and its lift row.
fn stop(ctx: &Ctx, acc: &mut Acc, place: Place, storey: &StoreyRule, (z, head, site): (f64, f64, u32)) -> Result<()> {
    let stop = Stop {
        floor: SKY_FLOOR,
        wall: None,
        model: SKY_FLOOR,
        storey: Some(storey.storey(z)),
    };
    let id = ctx.id(ElementKind::Lobby, B_SKY, F_LIFT);
    acc.model(id, &[SKY_FLOOR, M_LIFT]);
    let laid = lay_lobby(ctx, acc, id, turned(ctx, place), z, (site, true, NO_PIT))?;
    let shell = ctx.id(ElementKind::Lobby, B_SKY, F_CORE);
    acc.model(shell, &[SKY_FLOOR]);
    core(ctx, acc, shell, &laid, [z, z + head], site)?;
    let tp = laid.teleport();
    acc.g.walks.push(Walk {
        name: WALK_STOP,
        from: Vec3::new(tp.x, tp.y, z),
        to: (laid.mouth() + laid.out() * AISLE).at_z(z),
        width: AISLE,
    });
    acc.g.lifts.push(row(ctx, stop, &laid));
    Ok(())
}
