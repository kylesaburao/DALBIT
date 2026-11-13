//! The lobby hall (the plan's section 8 items 1 and 7), fresh and minimal: inside block 0's glass a floor at the street
//! (open over the below-street heads and round the lift shafts), under the collar's slab, which is its ceiling; on a
//! tower with a core bank ([`super::stops::has_core_bank`]) the bank's `LiftLobby` (the house lift lobby,
//! [`super::stops::lay_lobby`]) in its core, the house's core walls round it from the floor to the slab, open at its
//! mouth ([`super::stops::core`], in the `Lobby` Model), its feet reaching into the floor a set short of its foot and
//! its sills a set under its top ([`in_own_floor`]), its shafts floored by their pit under the parked car (the street
//! is the bank's lowest stop); on GUST, whose way up is the house's lifts, the core shell round the house elevator
//! hall's box with its landing ([`super::house_hall`]), the floor running on under them; and the heads Below lands in the hall,
//! open across the junction seat's passage, whose floor the seat draws ([`super::joint::floor_holes`]),
//! under `Lobby.Heads` at today's places ([`super::places`]): a guard round the stair's opening but over the edge it
//! arrives at, and the service lift's shaft walled to the slab but for its door, which the landing's leaves close
//! ([`service_door`]). Today's places reach past the study's junction-bay glass, so each heads wall stops at the glass
//! ([`Pane`]): its footprint is cut at the back of the glass's panel, where the lowering's panel ends.

use geom::{Vec2, Vec3};

use super::band::{Entrance, PROUD, collar_site};
use super::check::{STEP, corners};
use super::geo::{self, slab, subtract, upright};
use super::places::Places;
use super::stops::{self, F_CORE, LOBBY, Place, Stop};
use super::{Acc, Ctx, M_CORE, M_HEADS, M_LIFT, M_LOBBY, M_SHELL, SOLID, Walk, house_hall};
use crate::Result;
use crate::game::fitout;
use crate::game::park::lobby::hall::landing_door;
use crate::game::park::lobby::{Frame, Out, in_own_floor};
use crate::lower::error::LowerError;
use crate::lower::limits::{EPS, PANEL_DEPTH};
use crate::lower::solid::Plane;
use crate::names::{ElementKind, Helper, Mat};
use crate::study::Prim;
use crate::study::poly::fpt;

/// The study's glass materials a collar quad of the hall's glass takes (`collarGlass`'s faces).
const GLASS: [Mat; 3] = [Mat::Glass0, Mat::Glass1, Mat::Glass2];
/// The collar's slab's foot (html line 484): the hall's head, the slab its ceiling.
pub(crate) const SLAB_FOOT: f64 = 88.0;
/// The hall's element (`towers.<tower>.lobby.1.<f>.0`; `lobby.0` is SKY GATE's park lobby, L5's): the shell, the lift
/// hall and the heads by face.
pub(crate) const B_HALL: u32 = 1;
/// The tower's own x axis in the study's frame (x, z): the floor's pieces are laid square to it.
const TOWER_X: [f64; 2] = [1.0, 0.0];
const F_SHELL: u32 = 0;
const F_LIFT: u32 = 2;
pub(crate) const F_HEADS: u32 = 4;
/// The study's balustrade (html lines 1050 and 1052): the glass's centre over the terrace's slab, its height and depth;
/// the rail's centre, height and depth; the deck's top over the slab. The heads' guard stands on the hall's floor.
const GUARD_Y: f64 = 5.0;
const GUARD_H: f64 = 5.6;
const GUARD_T: f64 = 0.5;
const RAIL_Y: f64 = 8.0;
const RAIL_H: f64 = 0.7;
const RAIL_T: f64 = 1.0;
const DECK_TOP: f64 = 2.6;
/// The walks into the hall: the primary route is one walk per leg of its polyline.
pub const WALK_CORE: &str = "the street through the entrance's cut to the lift hall's mouth (the primary route)";
const WALK_LIFT: &str = "the lift hall's mouth to the lift";
/// The walk from the house hall's landing through its core door (GUST's, [`house_hall`]).
const WALK_DOOR: &str = "the house elevator hall's landing to its core door";
/// The clearance standard's widths (README section 4): a primary route and an aisle.
pub(crate) const PRIMARY: f64 = 12.0;
pub(crate) const AISLE: f64 = 6.0;
/// Half: a middle.
const HALF: f64 = 2.0;
/// Why the service lift's landing door can't be laid.
const NO_DOOR: &str = "the heads' service lift door, a span of no length";
const DOOR_AT_GLASS: &str = "the heads' service lift door meets the hall's glass, where its leaves couldn't slide";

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

/// A heads wall cut at a pane's back itself, none short of it ([`heads_wall`]).
const AT_BACK: f64 = 0.0;

/// One of the hall's glass panes (the collar's glass quads, html lines 448 to 468), as the lowering builds it: a panel
/// [`PANEL_DEPTH`] deep behind the quad's front, from its plan edge's `span` along `along` and its heights `z`.
struct Pane {
    /// A point on the quad's plane, plan.
    origin: Vec2,
    /// The plane's unit normal, plan (toward its front).
    normal: Vec2,
    /// The unit direction along the quad's plan edge.
    along: Vec2,
    /// The quad's extent along `along` from `origin`.
    span: [f64; 2],
    /// The quad's foot and head.
    z: [f64; 2],
}

impl Pane {
    /// The tower's glass panes: its collar's glass quads standing upright.
    fn of(ctx: &Ctx) -> Vec<Self> {
        let builder = super::builder_of(ctx.tower);
        let mut out = Vec::new();
        for prim in &ctx.study.prims {
            let Prim::Quad { mat, p, tag } = prim else {
                continue;
            };
            if tag.builder != builder || tag.helper != Helper::Collar || !GLASS.contains(mat) {
                continue;
            }
            let pts: Vec<Vec3> = p.iter().map(|c| ctx.place.point(*c)).collect();
            let Some(plane) = Plane::through(&pts) else {
                continue;
            };
            let normal = plane.normal.plan();
            let Ok(normal) = normal.normalise() else {
                continue;
            };
            let origin = pts[0].plan();
            let along = normal.perp();
            let s = pts.iter().map(|q| (q.plan() - origin).dot(along));
            let span = s.fold([f64::INFINITY, f64::NEG_INFINITY], |a, v| [a[0].min(v), a[1].max(v)]);
            let z = pts.iter().fold([f64::INFINITY, f64::NEG_INFINITY], |a, q| {
                [a[0].min(q.z), a[1].max(q.z)]
            });
            out.push(Self {
                origin,
                normal,
                along,
                span,
                z,
            });
        }
        out
    }

    /// Whether the footprint `poly` from `z[0]` to `z[1]` reaches into the panel or past it, or within `short` of its
    /// back, within its extent.
    fn meets(&self, poly: &[Vec2], z: [f64; 2], short: f64) -> bool {
        let along = poly.iter().map(|q| (*q - self.origin).dot(self.along));
        let [lo, hi] = along.fold([f64::INFINITY, f64::NEG_INFINITY], |a, v| [a[0].min(v), a[1].max(v)]);
        let height = poly.iter().map(|q| (*q - self.origin).dot(self.normal));
        let reach = height.fold(f64::NEG_INFINITY, f64::max);
        lo < self.span[1]
            && hi > self.span[0]
            && z[0] < self.z[1]
            && z[1] > self.z[0]
            && reach > -(PANEL_DEPTH + short) + EPS
    }

    /// `poly` cut `short` behind the back of the panel (the side away from the quad's front).
    fn cut(&self, poly: &[Vec2], short: f64) -> Vec<Vec2> {
        geo::clip(poly, self.origin - self.normal * (PANEL_DEPTH + short), self.normal)
    }
}

/// The plan footprint of [`wall`]: from `a` to `b`, `t` thick on its left.
fn footprint(a: Vec2, b: Vec2, t: f64) -> Option<Vec<Vec2>> {
    let side = (b - a).normalise().ok()?.perp() * t;
    Some(vec![a, b, b + side, a + side])
}

/// The rows of a heads wall from `a` to `b`, `t` thick, from `z[0]` to `z[1]`: [`wall`]'s box, or where it meets the
/// glass ([`Pane::meets`]) its footprint cut `short` behind each pane's back, as a slab.
fn heads_wall(
    panes: &[Pane],
    (a, b, t, z): (Vec2, Vec2, f64, [f64; 2]),
    short: f64,
    finish: &seoul_core::finishes::FinishKey,
    tag: crate::study::PieceTag,
) -> Result<Vec<crate::lower::row::PartRow>> {
    let Some(mut poly) = footprint(a, b, t) else {
        return Ok(Vec::new());
    };
    let mut cut = false;
    for pane in panes {
        if pane.meets(&poly, z, short) {
            poly = pane.cut(&poly, short);
            cut = true;
        }
    }
    if cut {
        return slab(&poly, z[0], z[1], finish, tag);
    }
    match wall(a, b, t, z) {
        Some(s) => Ok(vec![geo::row(&s, finish, tag)?]),
        None => Ok(Vec::new()),
    }
}

/// The heads: the stair's guard round its opening (outside it, on the floor) but over its arrival edge, and the shaft's
/// walls inside its outline from under the floor to the slab, the door's span open to the lift door's head. The guard's
/// glass yields a set (`Kit.Detail.COPLANAR_SET`) to the planes it would share: it stands a set in from the edge's line,
/// where its rail's face lies, stops a set short of each end of its rail (and a set short of where the junction-bay
/// glass cuts the rail) and stands a set over the floor, where the collar's glass foot lies ("No z-fighting").
fn heads(ctx: &Ctx, acc: &mut Acc, h: &Places, floor_t: f64) -> Result<()> {
    let site = collar_site(ctx.tower);
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_HEADS);
    acc.model(id, &[M_LOBBY, M_HEADS]);
    let (glass, rail, stone) = (ctx.finish(Mat::Bglass), ctx.finish(Mat::Rail), ctx.finish(Mat::Stone));
    let panes = Pane::of(ctx);
    let stair = geo::ccw(h.stair.clone());
    let glass_h = GUARD_Y + GUARD_H / HALF - DECK_TOP;
    let set = ctx.lobby.set;
    for i in 0..stair.len() {
        // Clockwise round the opening, so each guard stands on the floor's side of its edge.
        let (a, b) = (stair[(i + 1) % stair.len()], stair[i]);
        for [p, q] in less(a, b, h.arrival) {
            let Ok(along) = (q - p).normalise() else {
                continue;
            };
            let inset = along.perp() * set;
            for (ends, t, z, short, fin) in [
                (
                    [p + inset + along * set, q + inset - along * set],
                    GUARD_T,
                    [set, glass_h],
                    set,
                    &glass,
                ),
                (
                    [p, q],
                    RAIL_T,
                    [RAIL_Y - DECK_TOP - RAIL_H / HALF, RAIL_Y - DECK_TOP + RAIL_H / HALF],
                    AT_BACK,
                    &rail,
                ),
            ] {
                let tag = acc.tag(Helper::Collar, site);
                for row in heads_wall(&panes, (ends[0], ends[1], t, z), short, fin, tag)? {
                    acc.push(id, row, SOLID, None);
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
            let tag = acc.tag(Helper::Collar, site);
            for row in heads_wall(&panes, (p, q, h.wall_t, [-floor_t, SLAB_FOOT]), AT_BACK, &stone, tag)? {
                acc.push(id, row, SOLID, None);
            }
        }
        if door {
            let tag = acc.tag(Helper::Collar, site);
            let head = (h.door[0], h.door[1], h.wall_t, [ctx.lobby.lift_door_h, SLAB_FOOT]);
            for row in heads_wall(&panes, head, AT_BACK, &stone, tag)? {
                acc.push(id, row, SOLID, None);
            }
        }
    }
    service_door(ctx, acc, h, &panes, floor_t)?;
    acc.g.ways.push(stair);
    acc.g.ways.push(shaft);
    Ok(())
}

/// The service lift's landing door in the heads' shaft wall, at its door's span ([`landing_door`]: the sill through
/// the wall's depth and the two leaves with their seam, door high), in `Lobby.Heads`, where Below's service lift's
/// tower bank finds and slides them. The sill keeps the lobby's rule in the hall's floor (`floor_t` deep): its top a set
/// under the floor's, its foot a set over the floor's ([`in_own_floor`]). The door stands clear of the
/// junction-bay glass, or it is an error: a leaf cut at a pane couldn't slide.
fn service_door(ctx: &Ctx, acc: &mut Acc, h: &Places, panes: &[Pane], floor_t: f64) -> Result<()> {
    let site = collar_site(ctx.tower);
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_HEADS);
    // The source the door's errors name; each row takes its own call.
    let tag = crate::study::PieceTag {
        builder: acc.builder,
        helper: Helper::Collar,
        site,
        call: 0,
    };
    let [a, b] = h.door;
    let n = h.shaft.len().max(1) as f64;
    let middle = h.shaft.iter().fold(Vec2::ZERO, |s, p| s + *p) * (1.0 / n);
    let (Ok(v), mid) = ((b - a).normalise(), (a + b) * (1.0 / HALF)) else {
        return Err(LowerError::Degenerate { tag, what: NO_DOOR }.into());
    };
    // The frame's u from the shaft's face into its wall (the walls stand inside the shaft's outline).
    let u = if v.perp().dot(middle - mid) >= 0.0 {
        v.perp()
    } else {
        -v.perp()
    };
    let frame = Frame {
        origin: mid.at_z(0.0),
        u: u.at_z(0.0),
        v: v.at_z(0.0),
    };
    let half = (b - a).length() / HALF;
    let mut out = Out::new(frame, tag);
    landing_door(&mut out, [0.0, h.wall_t], [-half, half], [-floor_t, 0.0], ctx.lobby)?;
    for row in out.rows {
        let mut part = row.part;
        in_own_floor(&mut part, [-floor_t, 0.0], ctx.lobby.set);
        let foot = corners(&part).iter().map(|p| p.plan()).collect::<Vec<_>>();
        let z = [part.centre.z - part.size.z / HALF, part.centre.z + part.size.z / HALF];
        if panes.iter().any(|pane| pane.meets(&foot, z, AT_BACK)) {
            return Err(LowerError::Unmapped {
                tag,
                why: DOOR_AT_GLASS,
            }
            .into());
        }
        part.tag = acc.tag(Helper::Collar, site);
        acc.push(id, part, row.flags, row.name);
    }
    Ok(())
}

/// Builds the hall: the core bank's lobby at `core` and its lift row (on a tower with one, [`stops::has_core_bank`]),
/// the heads `h`, the floor round them, the core shell (round the core bank's lobby, or round GUST's house elevator
/// hall, [`house_hall`]), and the walks in from the street: the primary route from the entrance through the street
/// lobby package's waypoints ([`fitout::hall_via`], the tower's study frame, on the hall's floor) to the stand before
/// the lift hall's mouth (the house hall's landing), one walk per leg (the straight line with none), then on to the
/// lift (the house hall's core door).
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, ent: &Entrance, core: Place, h: &Places) -> Result<()> {
    let site = collar_site(ctx.tower);
    let floor_t = ctx.lobby.car_slab;
    let lift = ctx.id(ElementKind::Lobby, B_HALL, F_LIFT);
    let laid = if stops::has_core_bank(ctx.tower) {
        Some(street_lobby(ctx, acc, core, site, floor_t)?)
    } else {
        None
    };
    heads(ctx, acc, h, floor_t)?;
    let lift_hole = laid.as_ref().map(|_| {
        geo::square_within(
            &stops::under(acc, lift, 0.0),
            geo::dir2(ctx.place, TOWER_X),
            ctx.lobby.set,
        )
    });
    floor(ctx, acc, h, lift_hole, floor_t)?;
    let (stand, inner) = match &laid {
        Some(l) => {
            let stand = l.mouth() + l.out() * (PRIMARY / HALF);
            let tp = l.teleport();
            (stand, (WALK_LIFT, Vec2::new(tp.x, tp.y)))
        }
        None => {
            let a = house_hall::arrival(ctx);
            (a.stand, (WALK_DOOR, a.door))
        }
    };
    walks(ctx, acc, ent, stand, inner);
    let walls = ctx.id(ElementKind::Lobby, B_HALL, F_CORE);
    acc.model(walls, &[M_LOBBY, M_CORE]);
    match &laid {
        Some(l) => stops::core(ctx, acc, walls, l, [0.0, SLAB_FOOT], site)?,
        None => house_hall::shell(ctx, acc, walls, site)?,
    }
    let core: Vec<Vec2> = [walls, lift]
        .iter()
        .flat_map(|id| acc.g.out.rows.get(id).into_iter().flatten())
        .flat_map(|r| corners(&r.part))
        .map(|p| p.plan())
        .collect();
    let (columns, jambs) = super::joint::standing(ctx)?;
    acc.g.changes.push(super::StudyChange::HallFacts {
        outline: geo::ccw(ctx.outline()),
        floor: 0.0,
        ceiling: SLAB_FOOT,
        core: geo::ccw(crate::lower::section::hull(&core)),
        columns,
        jambs,
    });
    Ok(())
}

/// The core bank's street lobby at `core`, set in the hall's floor (`floor_t` deep), and its lift row.
fn street_lobby(ctx: &Ctx, acc: &mut Acc, core: Place, site: u32, floor_t: f64) -> Result<stops::Laid> {
    let lift = ctx.id(ElementKind::Lobby, B_HALL, F_LIFT);
    acc.model(lift, &[M_LOBBY, M_LIFT]);
    // The street is the core bank's lowest stop and the hall's floor is open round its shafts: their pit floors them,
    // a car slab deep under the parked car's floor.
    let pit = ctx.lobby.car_slab;
    let laid = stops::lay_lobby(ctx, acc, lift, stops::turned(ctx, core), 0.0, (site, false, pit))?;
    for r in acc.g.out.rows.get_mut(&lift).into_iter().flatten() {
        in_own_floor(&mut r.part, [-floor_t, 0.0], ctx.lobby.set);
    }
    let stop = Stop {
        floor: LOBBY,
        wall: None,
        model: M_LOBBY,
        storey: None,
    };
    acc.g.lifts.push(stops::row(ctx, stop, &laid));
    Ok(laid)
}

/// The hall's floor (`floor_t` deep, its top at 0): block 0's outline less the junction seat's holes, the heads' (`h`)
/// and the core bank's lobby's (`lift_hole`, none for the house hall, which stands on the floor).
fn floor(ctx: &Ctx, acc: &mut Acc, h: &Places, lift_hole: Option<Vec<Vec2>>, floor_t: f64) -> Result<()> {
    let site = collar_site(ctx.tower);
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_SHELL);
    acc.model(id, &[M_LOBBY, M_SHELL]);
    let seat_holes = super::joint::floor_holes(ctx)?;
    // The lobby's opening in the floor: round its rows reaching under it (its shafts down to their pit), square to the
    // tower as the floor's pieces are laid, its sides a set inside the lobby's: the floor runs that far into the lobby's
    // walls and sills, so no side of the floor lies in a face of the lobby's ("No z-fighting") and no seam opens
    // between them, and the cut lines run on the tower's axes, so the pieces meet without slivers.
    let holes: Vec<Vec<Vec2>> = [geo::ccw(h.stair.clone()), geo::ccw(h.shaft.clone())]
        .into_iter()
        .chain(lift_hole)
        .collect();
    // The seat's holes first (they notch the outline's drum face), then the others; each hole cuts only the pieces it
    // meets (or touches), so its sides' lines don't split the rest of the hall into slivers too thin to build.
    let mut floor = vec![geo::ccw(ctx.outline())];
    for hole in seat_holes.iter().chain(holes.iter()).filter(|p| p.len() >= 3) {
        floor = floor
            .iter()
            .flat_map(|p| {
                if geo::meets(p, hole) {
                    subtract(p, hole)
                } else {
                    vec![p.clone()]
                }
            })
            .collect();
    }
    let pave = ctx.finish(Mat::Pave);
    let along = super::joint::face_dir(ctx);
    for p in floor {
        let tag = acc.tag(Helper::Collar, site);
        // A piece beside the seat's floor keeps its edge there exact: the seat's floor is the study's.
        let rows = if super::joint::borders(&p, &seat_holes) {
            geo::slab_along(&p, -floor_t, 0.0, &pave, tag, along)?
        } else {
            slab(&p, -floor_t, 0.0, &pave, tag)?
        };
        for row in rows {
            acc.push(id, row, SOLID, None);
        }
    }
    Ok(())
}

/// The walks in: the primary route from the street entrance `ent` through the lobby package's waypoints to `stand`,
/// one walk per leg, then the aisle walk `inner` (its name and end) from `stand`.
fn walks(ctx: &Ctx, acc: &mut Acc, ent: &Entrance, stand: Vec2, (name, end): (&'static str, Vec2)) {
    let f = ctx.edges[ent.edge];
    let street = geo::plan(ctx.place, fpt(&f, ent.uc, PROUD + reserve(PRIMARY) / HALF), 0.0);
    let via = fitout::hall_via(ctx.tower)
        .iter()
        .map(|p| geo::plan(ctx.place, *p, 0.0));
    let route: Vec<Vec3> = std::iter::once(street)
        .chain(via)
        .chain(std::iter::once(stand.at_z(0.0)))
        .collect();
    for leg in route.windows(2) {
        acc.g.walks.push(Walk {
            name: WALK_CORE,
            from: leg[0],
            to: leg[1],
            width: PRIMARY,
        });
    }
    acc.g.walks.push(Walk {
        name,
        from: stand.at_z(0.0),
        to: end.at_z(0.0),
        width: AISLE,
    });
}
