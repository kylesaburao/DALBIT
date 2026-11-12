//! The lobby hall (the plan's section 8 items 1 and 7): inside block 0's glass, its floor's top at the street, its
//! ceiling under the collar's slab at 88 (today's oak slab, as deep as today's), and today's core and lift hall,
//! fit-out and below-street heads re-laid at their places in the taller hall ([`today::relay`]). The floor is open over
//! the heads' stair and service shaft (Below lands them in the hall under `Lobby.Heads`) and round the lift shafts.
//!
//! The primary route (README section 4's 12-stud width) from the street entrance to the lift hall's mouth is reserved
//! before the fit-out is laid ([`route`]): a fit-out group (today's rows that touch each other, a planter's pot, soil
//! and tree or a seating group) that meets it is left out whole and listed ([`super::Ground::cleared`]).

use geom::{Vec2, Vec3};
use seoul_core::finishes::{FinishKey, FinishSource};
use seoul_core::rows::Shape;

use super::band::{Entrance, PIER_HALF, collar_site, quad};
use super::check::STEP;
use super::geo::{self, meets, offset_pts, plan2, slab, subtract};
use super::stops::Template;
use super::today::{
    self, Extra, Sub, TODAY_CEILING, TODAY_CEILING_FINISH, TODAY_CEILING_TOP, TODAY_FLOOR_FINISH, TODAY_FLOOR_T,
    TodayRow,
};
use super::{Acc, Ctx, M_CORE, M_FITOUT, M_HEADS, M_LIFT, M_LOBBY, M_SHELL, SOLID, Walk};
use crate::Result;
use crate::lower::limits::PANEL_DEPTH;
use crate::lower::row::PartRow;
use crate::names::{ElementId, ElementKind, Helper};
use crate::study::PieceTag;
use crate::study::poly::fpt;

/// The collar's slab's foot (html line 456): the hall's ceiling stands under it.
const SLAB_FOOT: f64 = 88.0;
/// Block 0's recess, the junction bay's set-back (html lines 527, 644 and 801).
const REC: f64 = 18.0;
/// The hall's element (`towers.<tower>.lobby.1.<f>.0`; `lobby.0` is SKY GATE's park lobby, L5's).
pub(crate) const B_HALL: u32 = 1;
/// The hall's parts by element face index: the shell, then each of today's sub-models.
const F_SHELL: u32 = 0;
/// The walks into the hall.
const WALK_CORE: &str = "the street entrance through the portal to the lift hall's mouth (the primary route)";
const WALK_LIFT: &str = "the lift hall's mouth to the lift";
/// The clearance standard's widths (README section 4): a primary route and an aisle.
pub(crate) const PRIMARY: f64 = 12.0;
pub(crate) const AISLE: f64 = 6.0;
/// A clear width's reserve: the width and the walk check's grid step each side, so the flood's grid finds the width at
/// any turn of the tower.
pub(crate) fn reserve(width: f64) -> f64 {
    width + 2.0 * STEP
}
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

/// A palette finish (`P:<entry>`).
pub(crate) fn palette(entry: &str) -> FinishKey {
    FinishKey {
        source: FinishSource::Palette(entry.to_owned()),
        tone: None,
    }
}

/// The top of the lift hall's ceiling in today's rows (the lift hall's head).
pub(crate) fn lift_head(rows: &[TodayRow]) -> f64 {
    rows.iter()
        .filter(|r| r.name == Some(today::PartName::LobbyCeiling))
        .map(|r| r.span()[1])
        .fold(0.0, f64::max)
}

/// Adds one of today's rows to `id` with `tag`; its light to the element's lights, a sign or zone as an extra.
pub(crate) fn put(acc: &mut Acc, id: ElementId, row: &TodayRow, tag: PieceTag) {
    let part = PartRow {
        shape: Shape::Box,
        centre: Vec3::new(row.centre[0], row.centre[1], row.centre[2]),
        size: Vec3::new(row.size[0], row.size[1], row.size[2]),
        angles: row.angles,
        finish: row.finish.clone(),
        tag,
    };
    let at = acc.push(id, part, row.flags, row.name.map(today::PartName::as_str));
    match &row.extra {
        Extra::None => {}
        Extra::Light(light) => {
            let mut light = light.clone();
            light.part = at;
            light.at = Vec3::new(row.centre[0], row.centre[1], row.centre[2]);
            acc.g.out.lights.entry(id).or_default().push(light);
        }
        extra @ (Extra::Interior(_) | Extra::Sign { .. }) => acc.g.extras.push((id, at, extra.clone())),
    }
}

/// The plan rectangle round today's lift lobby rows under the floor's top (the shafts and the lift wall's feet).
fn shafts(rows: &[TodayRow]) -> Vec<Vec2> {
    let pts: Vec<Vec2> = rows
        .iter()
        .filter(|r| r.sub == Sub::LiftLobby && r.span()[0] < 0.0)
        .flat_map(TodayRow::footprint)
        .collect();
    let lo = pts.iter().fold(Vec2::new(f64::INFINITY, f64::INFINITY), |a, p| {
        Vec2::new(a.x.min(p.x), a.y.min(p.y))
    });
    let hi = pts
        .iter()
        .fold(Vec2::new(f64::NEG_INFINITY, f64::NEG_INFINITY), |a, p| {
            Vec2::new(a.x.max(p.x), a.y.max(p.y))
        });
    vec![lo, Vec2::new(hi.x, lo.y), hi, Vec2::new(lo.x, hi.y)]
}

/// The hall's floor and ceiling: the floor block 0's outline less the heads' openings and the lift shafts; the ceiling
/// the outline inside the glass's panels, less the junction bay's set-back.
fn shell(ctx: &Ctx, acc: &mut Acc, ceiling: f64) -> Result<()> {
    let site = collar_site(ctx.tower);
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_SHELL);
    acc.model(id, &[M_LOBBY, M_SHELL]);
    let holes = [
        geo::ccw(ctx.today.stair_open.clone()),
        geo::ccw(ctx.today.shaft.clone()),
        shafts(&ctx.today.rows),
    ];
    acc.g.ways.push(holes[0].clone());
    let mut floor = vec![geo::ccw(ctx.outline())];
    for h in &holes {
        floor = floor.iter().flat_map(|p| subtract(p, h)).collect();
    }
    let (stone, oak) = (palette(TODAY_FLOOR_FINISH), palette(TODAY_CEILING_FINISH));
    for p in floor {
        let tag = acc.tag(Helper::Collar, site);
        for row in slab(&p, -TODAY_FLOOR_T, 0.0, &stone, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    let inner: Vec<Vec2> = offset_pts(&ctx.poly, -PANEL_DEPTH)
        .iter()
        .map(|p| plan2(ctx.place, *p))
        .collect();
    let f = ctx.edges[ctx.bay.i];
    let b = ctx.bay;
    let setback = quad(
        ctx,
        &f,
        [b.r0 - PIER_HALF, b.r1 + PIER_HALF],
        [-(REC + PANEL_DEPTH), 0.0],
    );
    for p in subtract(&geo::ccw(inner), &setback) {
        let tag = acc.tag(Helper::Collar, site);
        for row in slab(&p, ceiling, SLAB_FOOT, &oak, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    Ok(())
}

/// The primary route's reserve: from the entrance's opening in the glass to the stand before the lift hall's mouth,
/// [`reserve`]`(PRIMARY)` wide.
fn route(from: Vec2, to: Vec2) -> Vec<Vec2> {
    let Ok(d) = (to - from).normalise() else {
        return Vec::new();
    };
    let h = d.perp() * (reserve(PRIMARY) / HALF);
    let (a, b) = (from - d * (reserve(PRIMARY) / HALF), to + d * (reserve(PRIMARY) / HALF));
    geo::ccw(vec![a - h, b - h, b + h, a + h])
}

/// Today's fit-out rows in groups: rows whose footprints touch are one group.
fn groups(rows: &[&TodayRow]) -> Vec<usize> {
    let feet: Vec<Vec<Vec2>> = rows.iter().map(|r| geo::ccw(r.footprint().to_vec())).collect();
    let mut group: Vec<usize> = (0..rows.len()).collect();
    let root = |g: &Vec<usize>, mut k: usize| {
        while g[k] != k {
            k = g[k];
        }
        k
    };
    for i in 0..rows.len() {
        for j in i + 1..rows.len() {
            if meets(&feet[i], &feet[j]) {
                let (a, b) = (root(&group, i), root(&group, j));
                group[a.max(b)] = a.min(b);
            }
        }
    }
    (0..rows.len()).map(|k| root(&group, k)).collect()
}

/// Builds the hall: its shell, today's rows re-laid (the fit-out groups that meet the primary route left out), and the
/// walks in from the street.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, ent: &Entrance, tpl: &Template) -> Result<()> {
    let ceiling = SLAB_FOOT - (TODAY_CEILING_TOP - TODAY_CEILING);
    shell(ctx, acc, ceiling)?;
    let site = collar_site(ctx.tower);
    let head = lift_head(&ctx.today.rows);
    let f = ctx.edges[ent.edge];
    let door = geo::plan(ctx.place, fpt(&f, ent.uc, 0.0), 0.0);
    let stand = tpl.mouth + Vec2::new(tpl.inward * PRIMARY / HALF, 0.0);
    let reserved = route(door.plan(), stand);
    let fitout: Vec<&TodayRow> = ctx.today.rows.iter().filter(|r| r.sub == Sub::Fitout).collect();
    let group = groups(&fitout);
    let blocked: Vec<usize> = (0..fitout.len())
        .filter(|&k| meets(&geo::ccw(fitout[k].footprint().to_vec()), &reserved))
        .map(|k| group[k])
        .collect();
    for (k, row) in fitout.iter().enumerate() {
        if blocked.contains(&group[k]) {
            acc.g.cleared.push((*row).clone());
        }
    }
    for row in &ctx.today.rows {
        if acc.g.cleared.contains(row) {
            continue;
        }
        let (fi, model) = sub(row.sub);
        let id = ctx.id(ElementKind::Lobby, B_HALL, fi);
        acc.model(id, &[M_LOBBY, model]);
        let tag = acc.tag(Helper::Collar, site);
        put(acc, id, &today::relay(row.clone(), head, ceiling), tag);
    }
    acc.g.walks.push(Walk {
        name: WALK_CORE,
        from: ent.court,
        to: stand.at_z(0.0),
        width: PRIMARY,
    });
    let tp = ctx.today.lift.teleport;
    acc.g.walks.push(Walk {
        name: WALK_LIFT,
        from: stand.at_z(0.0),
        to: Vec3::new(tp[0], tp[1], tp[2]),
        width: AISLE,
    });
    Ok(())
}
