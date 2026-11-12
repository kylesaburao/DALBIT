//! The sky stops (the plan's section 8 item 6; brief 64 items 21 and 22) and the lift rows.
//!
//! A stop's `LiftLobby` is today's lift hall (the tower's own lobby's rows) moved to the stop: on the core, at its
//! place, for GUST's junction storey (on block 2's soffit at 2,001, under the junction's roof at 2,092) and NEEDLE's
//! first crown tier (on its stone at 3,010, under its stone at 3,066); for SKY GATE's legs, inside each leg behind the
//! study's lift-stop portals ([`super::legs`]). Its rows stop at the stop's floor and head. Every stop's lift wall
//! stands across plan x (G5's rule), so the lift rows are today's lobby row's, moved.
//!
//! The core bank's rows are each tower's `Lobby` and its `SkyFloor` (SKY GATE's sky floor is the park's lift lobby,
//! L5's, so this gives SKY GATE's `Lobby` only); the legs' banks are [`super::legs`]'.
//!
//! Each stop's shell reserves its volume ([`StopVolume`]): the lit rooms behind a stop's glass keep out of it.

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;

use super::check::is_junction_glow;
use super::geo::{self, offset_pts, plan2};
use super::hall::{AISLE, put};
use super::today::{PartName, Sub, TodayRow};
use super::{Acc, Ctx, M_LIFT, StoreyRule, StudyChange, StudyFloor, StudyWall, Walk};
use crate::Result;
use crate::lower::error::LowerError;
use crate::lower::limits::PANEL_DEPTH;
use crate::names::{ElementKind, Helper};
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

/// One lift row (`SeoulPlan.Towers.Lifts[tower][floor]`, G5's `LiftTowerRows` contract).
#[derive(Clone, Debug, PartialEq)]
pub struct LiftRow {
    /// The floor key.
    pub floor: &'static str,
    /// `wall`: the bank's wall name, `None` for the core's bank.
    pub wall: Option<&'static str>,
    /// `z`: the finished floor's level.
    pub z: f64,
    /// `storey`, every stop but the lobby.
    pub storey: Option<u32>,
    /// `path`: the `LiftLobby` model's dotted path.
    pub path: String,
    /// `faceX`.
    pub face_x: f64,
    /// `inward`, +1 or -1.
    pub inward: f64,
    /// `door1Y`.
    pub door1_y: f64,
    /// `pitch`.
    pub pitch: f64,
    /// `doors`.
    pub doors: u32,
    /// `depth`.
    pub depth: f64,
    /// `panelD`.
    pub panel_d: f64,
    /// `bayWidth`.
    pub bay_width: f64,
    /// `framed`.
    pub framed: bool,
    /// `callPanel` (x, y, z).
    pub call_panel: [f64; 3],
    /// `directory` (x, y, z).
    pub directory: [f64; 3],
    /// `teleport` (x, y, z).
    pub teleport: [f64; 3],
}

/// Today's lift hall as a template: its rows, the mouth's middle (plan), and the side along plan x it
/// opens to.
pub(crate) struct Template {
    /// The rows (`Sub::LiftLobby`).
    pub rows: Vec<TodayRow>,
    /// The mouth's middle.
    pub mouth: Vec2,
    /// The hall's side along plan x (`inward`).
    pub inward: f64,
}

impl Template {
    /// The tower's lift hall today.
    pub fn of(ctx: &Ctx) -> Result<Self> {
        let rows: Vec<TodayRow> = ctx
            .today
            .rows
            .iter()
            .filter(|r| r.sub == Sub::LiftLobby)
            .cloned()
            .collect();
        let inward = ctx.today.lift.inward;
        let zone = rows
            .iter()
            .find(|r| r.name == Some(PartName::LiftHallZone))
            .ok_or(LowerError::Unmapped {
                tag: tag0(),
                why: "today's lift lobby has no LiftHallZone row",
            })?;
        Ok(Self {
            mouth: Vec2::new(zone.centre[0] + inward * zone.size[0] / 2.0, zone.centre[1]),
            inward,
            rows,
        })
    }

    /// The template's plan point `p` at a stop whose mouth is at `mouth`, mirrored across plan x when `mirror`.
    pub fn map(&self, p: Vec2, mouth: Vec2, mirror: bool) -> Vec2 {
        let d = p - self.mouth;
        mouth + Vec2::new(if mirror { -d.x } else { d.x }, d.y)
    }

    /// Its rows at a stop: moved so the mouth is at `mouth`, mirrored when `mirror`, raised to `z`, cut to stand from
    /// the floor to `head` over it (the rows under the floor dropped when the floor is the study's, `study_floor`).
    pub fn rows_at(&self, mouth: Vec2, mirror: bool, z: f64, head: f64, study_floor: bool) -> Result<Vec<TodayRow>> {
        let mut out = Vec::new();
        for r in &self.rows {
            if mirror && r.angles != [0.0; 3] {
                return Err(LowerError::Unmapped {
                    tag: tag0(),
                    why: "a turned lift lobby row can't be mirrored",
                }
                .into());
            }
            let [z0, z1] = r.span();
            let foot = if study_floor { z0.max(0.0) } else { z0 };
            if z1 <= foot || foot >= head {
                continue;
            }
            let p = self.map(Vec2::new(r.centre[0], r.centre[1]), mouth, mirror);
            let mut m = r.clone().with_span(foot, z1.min(head));
            m.centre = [p.x, p.y, m.centre[2] + z];
            out.push(m);
        }
        Ok(out)
    }

    /// Today's lobby row moved to a stop as [`Template::rows_at`] moves the rows.
    pub fn row_at(&self, ctx: &Ctx, stop: Stop<'_>, mouth: Vec2, mirror: bool) -> LiftRow {
        let l = &ctx.today.lift;
        let pt = |p: [f64; 3]| {
            let q = self.map(Vec2::new(p[0], p[1]), mouth, mirror);
            [q.x, q.y, stop.z + p[2]]
        };
        let face = self.map(Vec2::new(l.face_x, l.door1_y), mouth, mirror);
        LiftRow {
            floor: stop.floor,
            wall: stop.wall,
            z: stop.z,
            storey: stop.storey,
            path: path(ctx.tower, stop.model),
            face_x: face.x,
            inward: if mirror { -l.inward } else { l.inward },
            door1_y: face.y,
            pitch: l.pitch,
            doors: l.doors,
            depth: l.depth,
            panel_d: l.panel_d,
            bay_width: l.bay_width,
            framed: l.framed,
            call_panel: pt(l.call_panel),
            directory: pt(l.directory),
            teleport: pt(l.teleport),
        }
    }
}

/// A stop's names: its floor key, bank wall, model, level and storey.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Stop<'a> {
    /// The floor key.
    pub floor: &'static str,
    /// The bank's wall.
    pub wall: Option<&'static str>,
    /// The stop's model under the tower.
    pub model: &'a str,
    /// The floor's level.
    pub z: f64,
    /// Its storey.
    pub storey: Option<u32>,
}

/// A tag for an error raised before any row: the ground level's first.
fn tag0() -> PieceTag {
    PieceTag {
        builder: crate::names::Builder::Gust,
        helper: Helper::Inline,
        site: 0,
        call: 0,
    }
}

/// The dotted path of the stop `model`'s `LiftLobby` in `tower`.
pub fn path(tower: TowerKey, model: &str) -> String {
    [PATH_ROOT, tower.key(), model, M_LIFT].join(PATH_SEP)
}

/// The core's sky stop: its level, head over it, floor outline (plan), the html line it stands in, and the study prism
/// it stands in that is lowered hollow.
type SkyStop = (f64, f64, Vec<Vec2>, u32, Option<PieceTag>);

/// The core's sky stop ([`SkyStop`]; GUST's in its junction storey, [`is_junction_glow`]).
fn sky(ctx: &Ctx) -> Result<Option<SkyStop>> {
    let plan = |pts: &[[f64; 2]]| geo::ccw(pts.iter().map(|p| plan2(ctx.place, *p)).collect());
    match ctx.tower {
        TowerKey::Gust => {
            let glow = ctx.study.prims.iter().find(|p| is_junction_glow(p));
            let Some(Prim::Prism { pb, y0, y1, tag, .. }) = glow else {
                return Err(LowerError::Unmapped {
                    tag: tag0(),
                    why: "GUST's study has no junction storey prism for its sky stop",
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

/// Builds the core's sky stop (GUST, NEEDLE) and the core bank's rows; then the legs' stops.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, tpl: &Template, storey: &StoreyRule) -> Result<()> {
    let lobby = Stop {
        floor: LOBBY,
        wall: None,
        model: super::M_LOBBY,
        z: 0.0,
        storey: None,
    };
    acc.g.lifts.push(tpl.row_at(ctx, lobby, tpl.mouth, false));
    if let Some((z, head, poly, site, hollow)) = sky(ctx)? {
        let stop = Stop {
            floor: SKY_FLOOR,
            wall: None,
            model: SKY_FLOOR,
            z,
            storey: Some(storey.storey(z)),
        };
        let id = ctx.id(ElementKind::Lobby, B_SKY, F_LIFT);
        acc.model(id, &[SKY_FLOOR, M_LIFT]);
        for r in tpl.rows_at(tpl.mouth, false, z, head, true)? {
            let tag = acc.tag(Helper::Inline, site);
            put(acc, id, &r, tag);
        }
        let row = tpl.row_at(ctx, stop, tpl.mouth, false);
        let out = Vec2::new(tpl.inward * AISLE, 0.0);
        acc.g.walks.push(Walk {
            name: WALK_STOP,
            from: Vec3::new(row.teleport[0], row.teleport[1], z),
            to: (tpl.mouth + out).at_z(z),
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
        acc.g.lifts.push(row);
        if let Some(study) = hollow {
            acc.g.changes.push(StudyChange::Hollow {
                study,
                why: JUNCTION_WHY,
            });
        }
    }
    super::legs::build(ctx, acc, tpl, storey)
}
