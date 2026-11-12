//! The lobby hall (the plan's section 8 items 1 and 7): inside block 0's glass, its floor's top at the street, its
//! ceiling under the collar's slab at 88 (today's oak slab, as deep as today's), and today's core and lift hall,
//! fit-out and below-street heads re-laid at their places in the taller hall ([`today::relay`]). The floor is open over
//! the heads' stair and service shaft (Below lands them in the hall under `Lobby.Heads`) and round the lift shafts.

use geom::{Vec2, Vec3};
use seoul_core::rows::Shape;

use super::band::{Entrance, PIER_HALF, collar_site};
use super::geo::{self, plan2, slab, subtract};
use super::today::{
    self, Extra, Sub, TODAY_CEILING, TODAY_CEILING_FINISH, TODAY_CEILING_TOP, TODAY_FLOOR_FINISH, TODAY_FLOOR_T,
    TodayRow,
};
use super::{Acc, Ctx, M_CORE, M_FITOUT, M_HEADS, M_LIFT, M_LOBBY, M_SHELL, SOLID, Walk};
use crate::game::{GameLight, RowFlags};
use crate::lower::error::Result;
use crate::lower::limits::PANEL_DEPTH;
use crate::lower::row::PartRow;
use crate::names::{ElementId, ElementKind, Helper};
use crate::study::PieceTag;

/// The collar's slab's foot (html line 456): the hall's ceiling stands under it.
const SLAB_FOOT: f64 = 88.0;
/// Block 0's recess, the junction bay's set-back (html lines 527, 644 and 801).
const REC: f64 = 18.0;
/// The hall's element (`towers.<tower>.lobby.1.<f>.0`; `lobby.0` is SKY GATE's park lobby, L5's).
pub(crate) const B_HALL: u32 = 1;
/// The hall's parts by element face index: the shell, then each of today's sub-models.
const F_SHELL: u32 = 0;
/// The name of the lift hall's ceiling row, whose top is the lift hall's head (`seoul_towers_layout.py` `N_CEILING`).
pub(crate) const N_LOBBY_CEILING: &str = "LobbyCeiling";
/// The class of a lift door's spot (`Lights`).
const SPOT_CLASS: &str = "kit:LiftDoorSpot";
/// The flag letters (`seoul_rows.py` `FLAG_DECOR`, `FLAG_NO_SHADOW`, `FLAG_SEAT`).
const FLAG_DECOR: char = 'd';
const FLAG_NO_SHADOW: char = 'n';
const FLAG_SEAT: char = 'S';
/// The walks into the hall.
const WALK_IN: &str = "the street entrance through the portal to the hall's glass line";
const WALK_CORE: &str = "the street entrance to the lift hall";
/// The clearance standard's widths (README section 4): a primary route and an aisle.
pub(crate) const PRIMARY: f64 = 12.0;
pub(crate) const AISLE: f64 = 6.0;
/// Half: a middle.
const HALF: f64 = 2.0;

/// The face index and model of a sub-model.
fn sub(s: Sub) -> (u32, &'static str) {
    match s {
        Sub::Core => (1, M_CORE),
        Sub::LiftLobby => (2, M_LIFT),
        Sub::Fitout => (3, M_FITOUT),
        Sub::Heads => (4, M_HEADS),
    }
}

/// A row's flags from its letters.
pub(crate) fn flags(letters: &str) -> RowFlags {
    RowFlags {
        collide: !letters.contains(FLAG_DECOR),
        seat: letters.contains(FLAG_SEAT),
        shadow: !letters.contains(FLAG_NO_SHADOW),
    }
}

/// The top of the lift hall's ceiling in today's rows (the lift hall's head).
pub(crate) fn lift_head(rows: &[TodayRow]) -> f64 {
    rows.iter()
        .filter(|r| r.name == Some(N_LOBBY_CEILING))
        .map(|r| r.span()[1])
        .fold(0.0, f64::max)
}

/// Adds one of today's rows to `id` with `tag`; the lift door's spot as its light, a sign or zone as an extra.
pub(crate) fn put(acc: &mut Acc, id: ElementId, row: &TodayRow, tag: PieceTag) -> Result<()> {
    let part = PartRow {
        shape: Shape::Box,
        centre: Vec3::new(row.centre[0], row.centre[1], row.centre[2]),
        size: Vec3::new(row.size[0], row.size[1], row.size[2]),
        angles: row.angles,
        finish: geo::finish(row.finish, tag)?,
        tag,
    };
    let at = acc.push(id, part, flags(row.flags), row.name);
    match row.extra {
        Extra::None => {}
        Extra::DoorSpot { face, shadows, enabled } => acc.g.out.lights.entry(id).or_default().push(GameLight {
            class: SPOT_CLASS.to_owned(),
            part: at,
            face: face.to_owned(),
            range: 0.0,
            angle: 0.0,
            brightness: 0.0,
            colour: String::new(),
            shadows,
            enabled,
            at: Vec3::new(row.centre[0], row.centre[1], row.centre[2]),
        }),
        extra @ (Extra::Interior(_) | Extra::Sign { .. }) => acc.g.extras.push((id, at, extra)),
    }
    Ok(())
}

/// A plan quadrilateral from its points.
fn poly(p: &[[f64; 2]; 4]) -> Vec<Vec2> {
    geo::ccw(p.iter().map(|q| Vec2::new(q[0], q[1])).collect())
}

/// The plan rectangle round today's lift lobby rows under the floor's top (the shafts and the lift wall's feet).
fn shafts(rows: &[TodayRow]) -> Vec<Vec2> {
    let (mut lo, mut hi) = (
        Vec2::new(f64::INFINITY, f64::INFINITY),
        Vec2::new(f64::NEG_INFINITY, f64::NEG_INFINITY),
    );
    for r in rows.iter().filter(|r| r.sub == Sub::LiftLobby && r.span()[0] < 0.0) {
        let h = Vec2::new(r.size[0] / HALF, r.size[1] / HALF);
        lo = Vec2::new(lo.x.min(r.centre[0] - h.x), lo.y.min(r.centre[1] - h.y));
        hi = Vec2::new(hi.x.max(r.centre[0] + h.x), hi.y.max(r.centre[1] + h.y));
    }
    vec![lo, Vec2::new(hi.x, lo.y), hi, Vec2::new(lo.x, hi.y)]
}

/// The hall's floor and ceiling: the floor block 0's outline less the heads' openings and the lift shafts; the ceiling
/// the outline inside the glass's panels, less the junction bay's set-back.
fn shell(ctx: &Ctx, acc: &mut Acc, ceiling: f64) -> Result<()> {
    let site = collar_site(ctx.tower);
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_SHELL);
    acc.model(id, &[M_LOBBY, M_SHELL]);
    let holes = [
        poly(&ctx.today.stair_open),
        poly(&ctx.today.shaft),
        shafts(ctx.today.rows),
    ];
    acc.g.ways.push(holes[0].clone());
    let mut floor = vec![geo::ccw(ctx.outline())];
    for h in &holes {
        floor = floor.iter().flat_map(|p| subtract(p, h)).collect();
    }
    for p in floor {
        let tag = acc.tag(Helper::Collar, site);
        for row in slab(&p, -TODAY_FLOOR_T, 0.0, TODAY_FLOOR_FINISH, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    let inner: Vec<Vec2> = geo::offset(&ctx.edges, -PANEL_DEPTH)
        .iter()
        .map(|p| plan2(ctx.place, *p))
        .collect();
    let f = ctx.edges[ctx.bay.i];
    let b = ctx.bay;
    let setback = super::band::quad(
        ctx,
        &f,
        [b.r0 - PIER_HALF, b.r1 + PIER_HALF],
        [-(REC + PANEL_DEPTH), 0.0],
    );
    for p in subtract(&geo::ccw(inner), &setback) {
        let tag = acc.tag(Helper::Collar, site);
        for row in slab(&p, ceiling, SLAB_FOOT, TODAY_CEILING_FINISH, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    Ok(())
}

/// Builds the hall: its shell, today's rows re-laid, and the walks in from the street.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, ent: &Entrance) -> Result<()> {
    let ceiling = SLAB_FOOT - (TODAY_CEILING_TOP - TODAY_CEILING);
    shell(ctx, acc, ceiling)?;
    let site = collar_site(ctx.tower);
    let head = lift_head(ctx.today.rows);
    for row in ctx.today.rows {
        let (f, model) = sub(row.sub);
        let id = ctx.id(ElementKind::Lobby, B_HALL, f);
        acc.model(id, &[M_LOBBY, model]);
        let tag = acc.tag(Helper::Collar, site);
        put(acc, id, &today::relay(*row, head, ceiling), tag)?;
    }
    let f = ctx.edges[ent.edge];
    let tp = ctx.today.lift.teleport;
    acc.g.walks.push(Walk {
        name: WALK_IN,
        from: ent.court,
        // Into the hall's glass line: the portal and the glass's opening are a primary route; past them today's
        // fit-out, re-laid, leaves the aisle (the next walk).
        to: geo::plan(ctx.place, f.at(ent.uc, 0.0), 0.0),
        width: PRIMARY,
    });
    acc.g.walks.push(Walk {
        name: WALK_CORE,
        from: ent.court,
        to: Vec3::new(tp[0], tp[1], tp[2]),
        width: AISLE,
    });
    Ok(())
}
