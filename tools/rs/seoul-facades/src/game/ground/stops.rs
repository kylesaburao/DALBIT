//! The stops (the plan's section 8 items 1 and 6; brief 64 items 21 and 22) and the lift rows.
//!
//! Every stop's `LiftLobby` is the house lift lobby (`studio/context/seoul_towers_lift.py`'s, ported by L5 in
//! [`crate::game::park::lobby`] and shared): its lift wall across plan x (G5's rule), laid by [`lay_lobby`]. The core
//! bank's lobbies stand at one plan place at each of their floors, so the bank keeps one wall: in the hall at the
//! street (`Lobby`), and in GUST's junction storey (inside its warm prism, lowered hollow; on block 2's soffit at 2,001,
//! under the junction's roof at 2,092) and NEEDLE's first crown tier (on its stone at 3,010) as `SkyFloor`. SKY GATE's
//! sky floor is the park's lift lobby (L5's), so its core bank's `Lobby` takes the park lobby's place; its legs' banks
//! are [`super::legs`]'. Where the stop's floor is the study's, the lobby's rows stop at it.
//!
//! Each stop reserves its volume ([`StopVolume`]): the lit rooms behind a stop's glass keep out of it.

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;

use super::check::{corners, is_junction_glow};
use super::geo::{self, offset_pts, plan2};
use super::hall::AISLE;
use super::{Acc, Ctx, M_LIFT, StoreyRule, StudyChange, StudyFloor, StudyWall, Walk};
use crate::Result;
use crate::game::park::lobby::hall;
use crate::game::park::lobby::layout::Layout;
use crate::game::park::lobby::{Frame, Out};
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
/// A stop's element: `towers.<tower>.lobby.<b>.<f>.0`, the core's sky stop at [`B_SKY`], its lift hall at [`F_LIFT`].
pub(crate) const B_SKY: u32 = 2;
pub(crate) const F_SHELL: u32 = 0;
pub(crate) const F_LIFT: u32 = 2;
/// NEEDLE's first crown tier (html lines 770 to 773): its size, corner share, the glass's inset, its floor (`y0 + 10`)
/// and its head (`rt - 14`).
const CROWN: [f64; 2] = [470.0, 0.2929];
const CROWN_GLASS_IN: f64 = 8.0;
const CROWN_FLOOR: f64 = 3010.0;
const CROWN_HEAD: f64 = 3066.0;
/// The html line of NEEDLE's crown glass, the study piece its core stop stands in.
const SITE_CROWN: u32 = 772;
/// Why GUST's junction prism is lowered hollow.
const JUNCTION_WHY: &str = "GUST's sky stop's lift hall stands inside the junction storey: its warm prism (html line 609) is lowered as its side faces, the glow surface, and nothing solid fills the storey";
/// The walk from a stop's lift out onto its floor.
const WALK_STOP: &str = "a sky stop's lift to its floor";
/// Why a stop can't be laid.
const NO_JUNCTION: &str = "GUST's study has no junction storey prism for its sky stop";
const NO_PARK_LOBBY: &str = "SKY GATE's park has no lift lobby for its core bank";
/// Half: a middle.
const HALF: f64 = 2.0;

/// A stop's reserved volume: its plan outline (convex) from its floor to its head, keyed by its floor key.
#[derive(Clone, Debug, PartialEq)]
pub struct StopVolume {
    /// The stop's floor key.
    pub floor: &'static str,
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

/// A laid lobby: its frame and layout, and its stop.
pub(crate) struct Laid {
    /// The hall's frame.
    pub frame: Frame,
    /// Its layout.
    pub lay: Layout,
    /// The stop.
    pub stop: LiftStop,
}

impl Laid {
    /// The plan point at (`u`, `v`) in the hall's frame.
    pub fn at(&self, u: f64, v: f64) -> Vec2 {
        self.frame.at(u, v, 0.0).plan()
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

    /// The middle of the hall's mouth.
    pub fn mouth(&self) -> Vec2 {
        self.at(self.lay.um, (self.lay.v0 + self.lay.v1) / HALF)
    }

    /// The plan direction the hall opens to.
    pub fn out(&self) -> Vec2 {
        self.frame.u.plan()
    }
}

/// The frame and layout of a lobby whose footprint's middle is the plan point `centre`, opening to the `side` (+1 or
/// -1) of plan x.
pub(crate) fn frame(ctx: &Ctx, side: f64, centre: Vec2) -> (Frame, Layout) {
    let lay = Layout::new(ctx.lobby);
    (Frame::hall(&lay, side, centre.at_z(0.0)), lay)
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

/// Lays the house lift lobby in `frame` at the floor `z` into the element `id` (its rows' sources at the study's html
/// line `site`); when the floor is the study's (`study_floor`), the rows stop at it.
pub(crate) fn lay_lobby(
    ctx: &Ctx,
    acc: &mut Acc,
    id: ElementId,
    (frame, lay): (Frame, Layout),
    z: f64,
    (site, study_floor): (u32, bool),
) -> Result<Laid> {
    let source = PieceTag {
        builder: acc.builder,
        helper: Helper::Inline,
        site,
        call: 0,
    };
    let mut out = Out::new(frame, source);
    let stop = hall::build(&mut out, &lay, ctx.lobby, z)?;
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
    }
}

/// The core bank's place: the side its lobbies open to and their footprint's middle. SKY GATE's is its park lobby's
/// (L5's), so the bank keeps one wall; GUST's and NEEDLE's is the tower's axis, opening toward the street entrance.
pub(crate) fn core_place(ctx: &Ctx, entrance: Vec2) -> Result<(f64, Vec2)> {
    if ctx.tower == TowerKey::SkyGate {
        let park = crate::game::park::lobby::lobby(ctx.place, &park_boxes(ctx.study), ctx.lobby)?;
        let stop = park.map(|l| l.stop).ok_or_else(|| LowerError::Unmapped {
            tag: tag0(ctx),
            why: NO_PARK_LOBBY,
        })?;
        let lay = Layout::new(ctx.lobby);
        // The face is the lift wall's at the frame's v = 0; the footprint's middle is back from it by the layout.
        let mid = [(lay.um + lay.ub) / HALF, (lay.vb1 + lay.vb0) / HALF];
        let centre = stop.face - stop.inward * (lay.uf - mid[0]) + stop.along * mid[1];
        return Ok((stop.inward.x.signum(), centre.plan()));
    }
    let axis = Vec2::new(ctx.place.centre[0], ctx.place.centre[1]);
    let side = if entrance.x >= axis.x { 1.0 } else { -1.0 };
    Ok((side, axis))
}

/// The core's sky stop: its level, head over it, floor outline (plan), the html line it stands in, and the study prism
/// it stands in that is lowered hollow (GUST's junction storey, [`is_junction_glow`]).
type Sky = (f64, f64, Vec<Vec2>, u32, Option<PieceTag>);

/// The core's sky stop ([`Sky`]), if the tower's core has one.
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

/// Builds the core's sky stop (GUST, NEEDLE) at the core bank's place, its lift row, volume and walk.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, (side, centre): (f64, Vec2), storey: &StoreyRule) -> Result<()> {
    let Some((z, head, poly, site, hollow)) = sky(ctx)? else {
        return Ok(());
    };
    let stop = Stop {
        floor: SKY_FLOOR,
        wall: None,
        model: SKY_FLOOR,
        storey: Some(storey.storey(z)),
    };
    let id = ctx.id(ElementKind::Lobby, B_SKY, F_LIFT);
    acc.model(id, &[SKY_FLOOR, M_LIFT]);
    let laid = lay_lobby(ctx, acc, id, frame(ctx, side, centre), z, (site, true))?;
    let tp = laid.stop.teleport;
    acc.g.walks.push(Walk {
        name: WALK_STOP,
        from: Vec3::new(tp.x, tp.y, z),
        to: (laid.mouth() + laid.out() * AISLE).at_z(z),
        width: AISLE,
    });
    // The storey's glazing round its floor, as the walks' walls.
    for i in 0..poly.len() {
        acc.g.walls.push(StudyWall {
            at: [poly[i], poly[(i + 1) % poly.len()]],
            z: [z, z + head],
        });
    }
    acc.g.stops.push(StopVolume {
        floor: SKY_FLOOR,
        poly: poly.clone(),
        z: [z, z + head],
    });
    acc.g.floors.push(StudyFloor { poly, z });
    acc.g.lifts.push(row(ctx, stop, &laid));
    if let Some(study) = hollow {
        acc.g.changes.push(StudyChange::Hollow {
            study,
            why: JUNCTION_WHY,
        });
    }
    Ok(())
}
