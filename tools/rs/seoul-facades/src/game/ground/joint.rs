//! The junction seat's game side (brief 64 items 30.1 and 34): what the ground level adds to the study's `collarSeat`
//! ([`CollarSeat`], drawn last in each build).
//!
//! - **The tower doors:** each of the seat's three doors is a [`Door`] the lowering cuts through the hall's glass
//!   (`collarGlass`'s junction bay, at the bay glass's depth), its clear width across from the street to its head, so
//!   the bay glass is the panels round each door. The study draws two glass leaves closed in each door; the game stands
//!   them open: each leaf swung a quarter turn about its post, in the post's line, so the door's whole
//!   clear width is walkable; into the hall behind the bay glass's panel unless that meets a keep-out (Below's heads,
//!   the seat's stone), else into the passage in front of the frame ([`swing`]); a leaf with no clear side at its own
//!   post stands open stacked inside its partner at the other post; each pull goes with its leaf. The
//!   leaves are glass and collide, as the hall's glass does.
//! - **The hall's floor:** the seat draws the passage's floor from the drum seam into the hall, to the floor's edge
//!   behind the bay glass; the hall's floor keeps out of it across the passage ([`floor_holes`]); the seat's floor is
//!   the walks' study floor there, and the stadium past the seam their way on.
//! - **The walls the walks meet:** the bay glass's run less the doors ([`door_spans`]), and the seat's standing stone.

use geom::{Vec2, Vec3};

use super::geo::{self, plan2, upright};
use super::{Acc, Ctx, M_JOINT, M_LOBBY, SOLID, StudyChange, StudyFloor, StudyWall};
use crate::lower::boxes::corners;
use crate::lower::limits::EPS;
use crate::lower::section::hull;
use crate::Result;
use crate::lower::limits::PANEL_DEPTH;
use crate::lower::opening::Door;
use crate::names::{ElementKind, Helper, Mat};
use crate::study::Prim;
use crate::study::pieces::seat::CollarSeat;
use crate::study::poly::fpt;

/// The hall's element (`hall::B_HALL`) and the doors' face in it.
const B_HALL: u32 = super::hall::B_HALL;
const F_DOORS: u32 = 6;
/// A tower door's kind in the facts.
pub const DOOR_STADIUM: &str = "stadium";
/// The street entrance's kind in the facts.
pub const DOOR_STREET: &str = "street";
/// Why a door's leaf can't stand open.
const NO_SWING: &str = "a tower door's leaf meets a keep-out standing open into the hall and into the passage";
/// Why a tower has no seat to read.
const NO_SEAT: &str = "the tower's build drew no junction seat (collarSeat)";
/// A leaf's glass thickness and a pull's size (the study's, html lines 726 and 727): leaf thickness; pull width,
/// height and thickness; the pull's distance from the leaf's free edge and out from its face.
const LEAF_T: f64 = 0.4;
const PULL: [f64; 3] = [0.4, 5.0, 0.4];
const PULL_IN: f64 = 1.1;
const PULL_OUT: f64 = 0.5;
/// The leaf's width short of half the door (html line 726, `DW / 2 - 0.2`).
const LEAF_SHORT: f64 = 0.2;
/// The floor's edge behind the bay glass (the seat's `dB = -rec - 0.5`).
const FLOOR_BEHIND: f64 = 0.5;
/// How near a hole's edge a floor piece's corner lies to border it.
const ON_EDGE: f64 = 1e-6;
/// The stadium's floor past the seam the walks go on to: its depth inside the seam and its steps across the passage.
const WAY_DEPTH: f64 = 2.0;
const WAY_STEPS: u32 = 12;
/// The door leaves' sides.
const SIDES: [f64; 2] = [-1.0, 1.0];
/// The halving divisor.
const HALF: f64 = 2.0;

/// The tower's junction seat.
pub(crate) fn seat<'a>(ctx: &Ctx<'a>) -> Result<&'a CollarSeat> {
    ctx.study.collar_seat.as_ref().ok_or(crate::FacadeError::UnknownKey {
        table: NO_SEAT,
        key: String::new(),
    })
}

/// The html line of the builder's `collarSeat` call, from the seat's own pieces.
fn seat_site(ctx: &Ctx<'_>) -> Option<u32> {
    ctx.study
        .prims
        .iter()
        .map(Prim::tag)
        .find(|tag| tag.helper == Helper::CollarSeat)
        .map(|tag| tag.site)
}

/// The hall's floor's holes at the seat, where the seat's floor lies (plan, counter-clockwise): the passage between its
/// jambs from the floor's edge behind the bay glass, and, where the seat's face stands back of the face line, the
/// passage with its jambs from the seat's face, each out to the face line, where the hall's floor ends.
pub(crate) fn floor_holes(ctx: &Ctx<'_>) -> Result<Vec<Vec<Vec2>>> {
    let s = seat(ctx)?;
    let f = &ctx.edges[ctx.bay.i];
    let d_b = s.glass - FLOOR_BEHIND;
    let [pl, pr] = s.passage;
    let rect = |u: [f64; 2], d: f64| {
        let corners = [[u[0], d], [u[1], d], [u[1], 0.0], [u[0], 0.0]];
        geo::ccw(corners.iter().map(|q| plan2(ctx.place, fpt(f, q[0], q[1]))).collect())
    };
    let mut holes = vec![rect([pl, pr], d_b)];
    if s.face < -EPS {
        holes.push(rect([pl - s.jamb, pr + s.jamb], s.face));
    }
    Ok(holes)
}

/// The drum face's direction in plan.
pub(crate) fn face_dir(ctx: &Ctx<'_>) -> Vec2 {
    geo::dir2(ctx.place, ctx.edges[ctx.bay.i].e)
}

/// Whether the floor piece `p` has a corner on an edge of one of the seat's floor holes `holes`.
pub(crate) fn borders(p: &[Vec2], holes: &[Vec<Vec2>]) -> bool {
    holes.iter().any(|h| {
        (0..h.len()).any(|i| {
            let (a, b) = (h[i], h[(i + 1) % h.len()]);
            let e = b - a;
            let l = e.length();
            l > EPS
                && p.iter().any(|q| {
                    let t = (*q - a).dot(e) / (l * l);
                    (-EPS..=1.0 + EPS).contains(&t) && (*q - a).cross(e).abs() / l <= ON_EDGE
                })
        })
    })
}

/// The bay glass's run `u` (along the drum face) less the seat's doors.
pub(crate) fn door_spans(ctx: &Ctx<'_>, u: [f64; 2]) -> Result<Vec<[f64; 2]>> {
    let s = seat(ctx)?;
    let half = s.door[0] / HALF;
    let mut runs = vec![u];
    for uc in &s.doors {
        runs = runs
            .into_iter()
            .flat_map(|r| {
                let (a, b) = (uc - half, uc + half);
                if b <= r[0] || a >= r[1] {
                    return vec![r];
                }
                [[r[0], a], [b, r[1]]].into_iter().filter(|q| q[1] > q[0]).collect()
            })
            .collect();
    }
    Ok(runs)
}

/// The seat's floor as the walks' study floors: each floor prism of the seat whose top is the street (its outline's
/// fan from point 0 in triangles, each convex) and each floor box (its plan rectangle), at the street.
fn study_floors(ctx: &Ctx<'_>, acc: &mut Acc) {
    for prim in &ctx.study.prims {
        let Prim::Prism { pb, y1, .. } = prim else { continue };
        if prim.tag().helper != Helper::CollarSeat || y1.abs() > EPS {
            continue;
        }
        let poly: Vec<Vec2> = pb.iter().map(|p| plan2(ctx.place, *p)).collect();
        for i in 1..poly.len().saturating_sub(1) {
            acc.g.floors.push(StudyFloor {
                poly: geo::ccw(vec![poly[0], poly[i], poly[i + 1]]),
                z: 0.0,
            });
        }
    }
    for (mat, values) in ctx.study.boxes.iter() {
        for b in values.iter().filter(|b| b.tag.helper == Helper::CollarSeat && mat == Mat::Stone) {
            let corners: Vec<Vec3> = corners(&b.piece).iter().map(|p| ctx.place.point(*p)).collect();
            let top = corners.iter().map(|p| p.z).fold(f64::NEG_INFINITY, f64::max);
            let foot = corners.iter().map(|p| p.z).fold(f64::INFINITY, f64::min);
            if top.abs() > EPS || foot >= 0.0 {
                continue;
            }
            let plan: Vec<Vec2> = corners.iter().filter(|p| (p.z - top).abs() <= EPS).map(|p| Vec2::new(p.x, p.y)).collect();
            acc.g.floors.push(StudyFloor {
                poly: geo::ccw(hull(&plan)),
                z: 0.0,
            });
        }
    }
}

/// The seat's standing stone (its masses, jambs and casings, each from the street up): each piece's plan outline and
/// its foot and top.
fn standing_stone(ctx: &Ctx<'_>) -> Vec<(Vec<Vec2>, [f64; 2])> {
    let mut out = Vec::new();
    for prim in &ctx.study.prims {
        let Prim::Prism { mat, pb, y0, y1, .. } = prim else { continue };
        if prim.tag().helper == Helper::CollarSeat && *mat == Mat::Stone && *y0 >= -EPS {
            out.push((pb.iter().map(|p| plan2(ctx.place, *p)).collect(), [*y0, *y1]));
        }
    }
    for (mat, values) in ctx.study.boxes.iter() {
        for b in values.iter().filter(|b| b.tag.helper == Helper::CollarSeat && mat == Mat::Stone) {
            let pts: Vec<Vec3> = corners(&b.piece).iter().map(|p| ctx.place.point(*p)).collect();
            let foot = pts.iter().map(|p| p.z).fold(f64::INFINITY, f64::min);
            let top = pts.iter().map(|p| p.z).fold(f64::NEG_INFINITY, f64::max);
            if foot >= -EPS {
                out.push((hull(&pts.iter().map(|p| Vec2::new(p.x, p.y)).collect::<Vec<_>>()), [foot, top]));
            }
        }
    }
    out
}

/// The seat's standing stone as the walls the walks meet: each piece's plan outline's sides over its height.
fn study_walls(acc: &mut Acc, stone: &[(Vec<Vec2>, [f64; 2])]) {
    for (poly, z) in stone {
        for i in 0..poly.len() {
            acc.g.walls.push(StudyWall {
                at: [poly[i], poly[(i + 1) % poly.len()]],
                z: *z,
            });
        }
    }
}

/// The sides a door's leaf may stand open on, as the sign of its run off the glass line: into the hall first, then
/// into the passage.
const SWINGS: [f64; 2] = [-1.0, 1.0];

/// The first side a leaf `leaf_l` long can stand open on at `u` along the face, from the glass line, clear of the
/// keep-outs `keep` (Below's stair and shaft heads in the hall, the seat's standing stone): into the hall, else into
/// the passage. Returns the leaf's middle's distance off the face (d) and the sign it runs toward; an error when
/// neither side is clear.
fn swing(ctx: &Ctx<'_>, s: &CollarSeat, u: f64, leaf_l: f64, keep: &[Vec<Vec2>]) -> Result<(f64, f64)> {
    let f = &ctx.edges[ctx.bay.i];
    let fr = s.door[1];
    let set = ctx.lobby.set;
    for sign in SWINGS {
        // From the back of the glass's panel into the hall, or from the frame's face into the passage.
        let from = if sign < 0.0 { s.glass - PANEL_DEPTH - set } else { s.glass + fr + set };
        let to = from + sign * leaf_l;
        let half = LEAF_T / HALF;
        let foot: Vec<Vec2> = [[u - half, from], [u + half, from], [u + half, to], [u - half, to]]
            .iter()
            .map(|q| plan2(ctx.place, fpt(f, q[0], q[1])))
            .collect();
        let foot = geo::ccw(foot);
        if !keep.iter().any(|k| k.len() >= 3 && geo::shares_area(&foot, k)) {
            return Ok(((from + to) / HALF, sign));
        }
    }
    Err(crate::FacadeError::UnknownKey {
        table: NO_SWING,
        key: format!("{:?} at {u:.3} along the drum face", ctx.tower),
    })
}

/// Where the passage's floor goes on into the stadium past the drum seam (the Stadium's floor, whose edges it guards):
/// a ring band a [`WAY_DEPTH`] deep inside the seam across the passage and its jambs, in convex steps, as the walks'
/// ways.
fn stadium_way(ctx: &Ctx<'_>, acc: &mut Acc, s: &CollarSeat) {
    let f = &ctx.edges[ctx.bay.i];
    let [pl, pr] = s.passage;
    let (u0, u1) = (pl - s.jamb, pr + s.jamb);
    let ring = |u: f64, r: f64| {
        let du = u - s.root[0];
        plan2(ctx.place, fpt(f, u, s.root[1] - (r * r - du * du).max(0.0).sqrt()))
    };
    for k in 0..WAY_STEPS {
        let (a, b) = (
            u0 + (u1 - u0) * f64::from(k) / f64::from(WAY_STEPS),
            u0 + (u1 - u0) * f64::from(k + 1) / f64::from(WAY_STEPS),
        );
        let inner = s.seam - WAY_DEPTH;
        acc.g.ways.push(geo::ccw(vec![ring(a, s.seam), ring(b, s.seam), ring(b, inner), ring(a, inner)]));
    }
}

/// The tower doors: each a doorway through the bay glass, and its leaves and pulls standing open; the seat's floor as
/// the walks' study floors, and the stadium past its seam as their way on.
pub(crate) fn build(ctx: &Ctx<'_>, acc: &mut Acc) -> Result<()> {
    study_floors(ctx, acc);
    let stone = standing_stone(ctx);
    study_walls(acc, &stone);
    let s = seat(ctx)?;
    // The leaves' keep-outs: the seat's stone up to the leaves' height and Below's heads in the hall.
    let mut keep: Vec<Vec<Vec2>> = stone
        .iter()
        .filter(|(_, z)| z[0] < s.door[2])
        .map(|(p, _)| p.clone())
        .collect();
    keep.push(geo::ccw(ctx.places.stair.clone()));
    keep.push(geo::ccw(ctx.places.shaft.clone()));
    stadium_way(ctx, acc, s);
    let f = &ctx.edges[ctx.bay.i];
    let [dw, fr, _, head] = s.door;
    let tr = s.door[2];
    let along = geo::dir2(ctx.place, f.e);
    let out = geo::dir2(ctx.place, f.n);
    let flat = |v: Vec2| Vec3::new(v.x, v.y, 0.0);
    let id = ctx.id(ElementKind::Lobby, B_HALL, F_DOORS);
    acc.model(id, &[M_LOBBY, M_JOINT]);
    let site = seat_site(ctx).unwrap_or_default();
    let glass = ctx.finish(Mat::GlassBox);
    let rail = ctx.finish(Mat::Rail);
    let leaf_l = dw / HALF - LEAF_SHORT;
    for &uc in &s.doors {
        let inner = s.glass - PANEL_DEPTH;
        acc.g.changes.push(StudyChange::Doorway {
            kind: DOOR_STADIUM,
            centre: plan2(ctx.place, fpt(f, uc, s.glass)),
            clear: dw,
            frame: fr,
            head,
            glass: [
                plan2(ctx.place, fpt(f, uc - dw / HALF, inner)),
                plan2(ctx.place, fpt(f, uc + dw / HALF, inner)),
            ],
        });
        acc.g.doors.push(Door {
            centre: plan2(ctx.place, fpt(f, uc, s.glass + fr)).at_z(head / HALF),
            axes: [flat(along), Vec3::Z],
            half: [dw / HALF, head / HALF],
            out: flat(out),
        });
        for k in SIDES {
            // Its own post, else stacked inside its partner's at the other post (its pull's clearance past the
            // partner's pull), its pull toward the door's middle either way.
            let own = uc + k * (dw + fr) / HALF;
            let stacked = uc - k * (dw + fr) / HALF + k * (LEAF_T + PULL_OUT + PULL[0] + ctx.lobby.set);
            let (u, (mid, sign), toward) = match swing(ctx, s, own, leaf_l, &keep) {
                Ok(at) => (own, at, -k),
                Err(_) => (stacked, swing(ctx, s, stacked, leaf_l, &keep)?, k),
            };
            let leaf_c = plan2(ctx.place, fpt(f, u, mid)).at_z(tr / HALF);
            let leaf = upright(leaf_c, out, [leaf_l, LEAF_T, tr]);
            let tag = acc.tag(Helper::CollarSeat, site);
            acc.push(id, geo::row(&leaf, &glass, tag)?, SOLID, None);
            let [pw, ph, pt] = PULL;
            let pu = u + toward * PULL_OUT;
            let free = mid + sign * leaf_l / HALF;
            let pull_c = plan2(ctx.place, fpt(f, pu, free - sign * PULL_IN)).at_z(tr / HALF);
            let pull = upright(pull_c, out, [pt, pw, ph]);
            let tag = acc.tag(Helper::CollarSeat, site);
            acc.push(id, geo::row(&pull, &rail, tag)?, SOLID, None);
        }
    }
    Ok(())
}
