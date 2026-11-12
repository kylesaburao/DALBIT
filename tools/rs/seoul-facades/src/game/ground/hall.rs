//! The lobby hall (the plan's section 8 items 1 and 7), fresh and minimal: inside block 0's glass a floor at the street
//! (open over the below-street heads and round the lift shafts), under the collar's slab, which is its ceiling; the core
//! bank's `LiftLobby` (the house lift lobby, [`super::stops::lay_lobby`]); and the heads Below lands in the hall,
//! under `Lobby.Heads` at today's places ([`super::places`]): a guard round the stair's opening but over the edge it
//! arrives at, and the service lift's shaft walled to the slab but for its door.

use geom::{Vec2, Vec3};

use super::band::{Entrance, PROUD, collar_site};
use super::check::STEP;
use super::geo::{self, slab, subtract, upright};
use super::places::Places;
use super::stops::{self, LOBBY, Stop};
use super::{Acc, Ctx, M_HEADS, M_LIFT, M_LOBBY, M_SHELL, SOLID, Walk};
use crate::Result;
use crate::lower::limits::EPS;
use crate::names::{ElementKind, Helper, Mat};
use crate::study::poly::fpt;

/// The collar's slab's foot (html line 456): the hall's head, the slab its ceiling.
pub(crate) const SLAB_FOOT: f64 = 88.0;
/// The hall's element (`towers.<tower>.lobby.1.<f>.0`; `lobby.0` is SKY GATE's park lobby, L5's): the shell, the lift
/// hall and the heads by face.
pub(crate) const B_HALL: u32 = 1;
const F_SHELL: u32 = 0;
const F_LIFT: u32 = 2;
const F_HEADS: u32 = 4;
/// The study's balustrade (html lines 821 and 823): the glass's centre over the terrace's slab, its height and depth;
/// the rail's centre, height and depth; the deck's top over the slab. The heads' guard stands on the hall's floor.
const GUARD_Y: f64 = 5.0;
const GUARD_H: f64 = 5.6;
const GUARD_T: f64 = 0.5;
const RAIL_Y: f64 = 8.0;
const RAIL_H: f64 = 0.7;
const RAIL_T: f64 = 1.0;
const DECK_TOP: f64 = 2.6;
/// The walks into the hall.
const WALK_CORE: &str = "the street through the entrance's cut to the lift hall's mouth (the primary route)";
const WALK_LIFT: &str = "the lift hall's mouth to the lift";
/// The clearance standard's widths (README section 4): a primary route and an aisle.
pub(crate) const PRIMARY: f64 = 12.0;
pub(crate) const AISLE: f64 = 6.0;
/// Half: a middle.
const HALF: f64 = 2.0;

/// A clear width's reserve: the width and the walk check's grid step each side, so the flood's grid finds the width at
/// any turn of the tower.
pub(crate) fn reserve(width: f64) -> f64 {
    width + 2.0 * STEP
}

/// The parts of the segment `a` to `b` off the segment `gap` when `gap` lies along it.
fn less(a: Vec2, b: Vec2, gap: [Vec2; 2]) -> Vec<[Vec2; 2]> {
    let d = b - a;
    let len2 = d.dot(d);
    let on = |p: Vec2| d.cross(p - a).abs() <= EPS * len2.sqrt();
    if len2 <= 0.0 || !on(gap[0]) || !on(gap[1]) {
        return vec![[a, b]];
    }
    let t = |p: Vec2| ((p - a).dot(d) / len2).clamp(0.0, 1.0);
    let (t0, t1) = (t(gap[0]).min(t(gap[1])), t(gap[0]).max(t(gap[1])));
    [[0.0, t0], [t1, 1.0]]
        .into_iter()
        .filter(|s| s[1] - s[0] > EPS)
        .map(|s| [a + d * s[0], a + d * s[1]])
        .collect()
}

/// An upright wall from `a` to `b` (plan), `t` thick on its left (inside a counter-clockwise outline), from `z0` to
/// `z1`.
fn wall(a: Vec2, b: Vec2, t: f64, z: [f64; 2]) -> Option<crate::lower::solid::Solid> {
    let dir = (b - a).normalise().ok()?;
    let mid = (a + b) * (1.0 / HALF) + dir.perp() * (t / HALF);
    Some(upright(
        mid.at_z((z[0] + z[1]) / HALF),
        dir,
        [(b - a).length(), t, z[1] - z[0]],
    ))
}

/// The heads: the stair's guard round its opening (outside it, on the floor) but over its arrival edge, and the shaft's
/// walls inside its outline from under the floor to the slab, the door's span open to the lift door's head.
fn heads(ctx: &Ctx, acc: &mut Acc, h: &Places, floor_t: f64) -> Result<()> {
    let site = collar_site(ctx.tower);
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_HEADS);
    acc.model(id, &[M_LOBBY, M_HEADS]);
    let (glass, rail, stone) = (ctx.finish(Mat::Bglass), ctx.finish(Mat::Rail), ctx.finish(Mat::Stone));
    let stair = geo::ccw(h.stair.clone());
    let glass_h = GUARD_Y + GUARD_H / HALF - DECK_TOP;
    for i in 0..stair.len() {
        // Clockwise round the opening, so each guard stands on the floor's side of its edge.
        let (a, b) = (stair[(i + 1) % stair.len()], stair[i]);
        for [p, q] in less(a, b, h.arrival) {
            for (t, z, fin) in [
                (GUARD_T, [0.0, glass_h], &glass),
                (
                    RAIL_T,
                    [RAIL_Y - DECK_TOP - RAIL_H / HALF, RAIL_Y - DECK_TOP + RAIL_H / HALF],
                    &rail,
                ),
            ] {
                if let Some(s) = wall(p, q, t, z) {
                    let tag = acc.tag(Helper::Collar, site);
                    acc.push(id, geo::row(&s, fin, tag)?, SOLID, None);
                }
            }
        }
    }
    let shaft = geo::ccw(h.shaft.clone());
    for i in 0..shaft.len() {
        let (a, b) = (shaft[i], shaft[(i + 1) % shaft.len()]);
        let walls = less(a, b, h.door);
        let door = walls.len() > 1 || walls.first().is_some_and(|w| w != &[a, b]);
        for [p, q] in walls {
            if let Some(s) = wall(p, q, h.wall_t, [-floor_t, SLAB_FOOT]) {
                let tag = acc.tag(Helper::Collar, site);
                acc.push(id, geo::row(&s, &stone, tag)?, SOLID, None);
            }
        }
        let head = || wall(h.door[0], h.door[1], h.wall_t, [ctx.lobby.lift_door_h, SLAB_FOOT]);
        if let Some(s) = head().filter(|_| door) {
            let tag = acc.tag(Helper::Collar, site);
            acc.push(id, geo::row(&s, &stone, tag)?, SOLID, None);
        }
    }
    acc.g.ways.push(stair);
    acc.g.ways.push(shaft);
    Ok(())
}

/// Builds the hall: the core bank's lobby at `core` and its lift row, the heads `h`, the floor round them, and the
/// walks in from the street.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, ent: &Entrance, core: (f64, Vec2), h: &Places) -> Result<()> {
    let site = collar_site(ctx.tower);
    let floor_t = ctx.lobby.car_slab;
    let lift = ctx.id(ElementKind::Lobby, B_HALL, F_LIFT);
    acc.model(lift, &[M_LOBBY, M_LIFT]);
    let laid = stops::lay_lobby(ctx, acc, lift, stops::frame(ctx, core.0, core.1), 0.0, (site, false))?;
    let stop = Stop {
        floor: LOBBY,
        wall: None,
        model: M_LOBBY,
        storey: None,
    };
    acc.g.lifts.push(stops::row(ctx, stop, &laid));
    heads(ctx, acc, h, floor_t)?;
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_SHELL);
    acc.model(id, &[M_LOBBY, M_SHELL]);
    let holes = [
        geo::ccw(h.stair.clone()),
        geo::ccw(h.shaft.clone()),
        stops::under(acc, lift, 0.0),
    ];
    let mut floor = vec![geo::ccw(ctx.outline())];
    for hole in holes.iter().filter(|p| p.len() >= 3) {
        floor = floor.iter().flat_map(|p| subtract(p, hole)).collect();
    }
    let pave = ctx.finish(Mat::Pave);
    for p in floor {
        let tag = acc.tag(Helper::Collar, site);
        for row in slab(&p, -floor_t, 0.0, &pave, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    let f = ctx.edges[ent.edge];
    let street = geo::plan(ctx.place, fpt(&f, ent.uc, PROUD + reserve(PRIMARY) / HALF), 0.0);
    let stand = laid.mouth() + laid.out() * (PRIMARY / HALF);
    acc.g.walks.push(Walk {
        name: WALK_CORE,
        from: street,
        to: stand.at_z(0.0),
        width: PRIMARY,
    });
    let tp = laid.stop.teleport;
    acc.g.walks.push(Walk {
        name: WALK_LIFT,
        from: stand.at_z(0.0),
        to: Vec3::new(tp.x, tp.y, 0.0),
        width: AISLE,
    });
    Ok(())
}
