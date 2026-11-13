//! SKY GATE's leg stops (brief 64 items 21 and 22): a bank per leg (`wall` `LegA` on the study's -x leg, `LegB` on its
//! +x leg), each stopping at the park's level (`LegPark1`, `LegPark2`) and at its leg's three sky terraces
//! (`LegTerrace1` to `LegTerrace6`, numbered lowest first, the odd ones on the -x leg; html lines 1044 and 1075).
//!
//! Each stop is a shell inside the leg behind the study's lift-stop portal (html line 1076) on the leg's inner face, laid
//! out in the face's frame (along it `u`, out from it `d`): the house lift lobby on a local wall across x (G5's rule),
//! turned square to the tower ([`Turn`]) so its mouth faces the face straight, about the middle [`set_back`] gives it
//! (so it stands behind the face's glass, which is checked); round it a floor (at
//! the park the study's own), a ceiling over the portal's head and the lobby's, and a wall outside each side but the
//! front, which is open. A threshold level with the stop's floor runs from the shell's front through the face (an
//! opening recorded for the face's owner; the lowering cuts the face's glass at a terrace stop's portal and at a park
//! stop's door, its lobby's mouth to the shell's head, `lower::opening`) out onto the terrace's deck, or at the park onto the park's nearest walk
//! ([`crate::game::park`]'s walk surfaces, read, not changed), where no study piece holds that level already.

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;

use super::check::{RISER, StudySolid, study_solids};
use super::geo::{self, plan, plan2, slab, upright};
use super::hall::AISLE;
use super::stops::{self, F_LIFT, F_SHELL, Place, Stop, StopRole, StopVolume};
use super::{Acc, Ctx, M_LIFT, SOLID, StoreyRule, StudyChange, StudyFloor, StudyWall, Walk};
use crate::Result;
use crate::game::park::lobby::{SQUARE, Turn, in_floor};
use crate::game::park::pieces::ParkBox;
use crate::game::park::{WALK_SITES, park_boxes};
use crate::lower::LowerError;
use crate::lower::limits::{COINCIDENT, EPS, MIN_THICKNESS, PANEL_DEPTH};
use crate::lower::opening::Door;
use crate::lower::section::hull;
use crate::names::{ElementId, ElementKind, Helper, Mat};
use crate::study::park::PY;
use crate::study::poly::{Edge, EdgeTag, fpt};

/// The legs' inner faces (html lines 1032 and 1033, `clipX(Bp, -/+162.5)`), their length (`Bp`'s depth, html line 1028),
/// and each leg's first terrace over the legs' foot (`ty`, 150 and 255) at 1,700.
const LEG_X: f64 = 162.5;
const FACE_L: f64 = 375.0;
const LEG_FOOT: f64 = 1700.0;
const FIRST: [f64; 2] = [150.0, 255.0];
/// The terraces' step, and how far under the legs' top (2,560) the last stops (html line 1044).
const STEP: f64 = 215.0;
const LEG_TOP: f64 = 2560.0;
const TOP_CLEAR: f64 = 90.0;
/// The stop's floor over the terrace's slab (html line 1075, `vy = ty + 2.6`).
const FLOOR_RISE: f64 = 2.6;
/// The portal (html line 1076): its width, height, and its front (0.6 out, 1.2 deep).
const PORTAL_W: f64 = 46.0;
const PORTAL_H: f64 = 21.0;
const PORTAL_FRONT: f64 = 1.2;
/// The inner face's glass's set-in (html line 1037, `-1.5` on an `i` face).
const GLASS_IN: f64 = 1.5;
/// The terrace's deck (html line 1048): its width short of the face's less 110 (html line 1045), its depth out.
const DECK: [f64; 2] = [4.0, 100.0];
const TERRACE_SHORT: f64 = 110.0;
/// The terrace slab's depth (html line 1046, `fbox(T, 'soffit', f, um, ty, P / 2, W, 4, P)`).
const SLAB_H: f64 = 4.0;
/// The side screens' place from the stop's middle and their reach out (html lines 1081 and 1082).
const SCREEN_U: f64 = 24.0;
const SCREEN_OUT: [f64; 2] = [1.5, 15.5];
/// The html lines the leg stops stand behind: the terrace stop's portal.
const SITE_PORTAL: u32 = 1076;
/// Half: a middle.
const HALF: f64 = 2.0;
/// The banks' walls and their stops.
const WALLS: [&str; 2] = ["LegA", "LegB"];
const PARKS: [&str; 2] = ["LegPark1", "LegPark2"];
const TERRACES: [&str; 6] = [
    "LegTerrace1",
    "LegTerrace2",
    "LegTerrace3",
    "LegTerrace4",
    "LegTerrace5",
    "LegTerrace6",
];
/// The walk out of each terrace stop.
pub const WALK_LEG: &str = "a leg stop's lift to its terrace";
/// The walk out of each park stop.
pub const WALK_PARK: &str = "a leg's park stop's lift to the park's walk";
/// The opening the walks need.
const OPENING: &str = "a leg's inner-face glass and its lift stop's portal, leaves and their light lines (html lines 847 to 851), where the stop's threshold crosses them";
/// Why no park walk is found.
const NO_PARK_WALK: &str = "no park walk surface at the park's level outside a leg's inner face";
/// Why a leg's lobby can't be laid.
const NOT_SQUARE: &str = "the tower's turn doesn't bring a leg's lift lobby square to its face";
const PAST_GLASS: &str = "a leg's turned lift lobby reaches past the face's glass";

/// The inner face of leg `k` (0 the -x leg, 1 the +x leg) as an edge, its normal into the opening.
fn face(k: usize) -> Edge {
    let s = if k == 0 { -1.0 } else { 1.0 };
    // n = (-e.z, e.x): the -x leg's face looks +x along -z, the +x leg's looks -x along +z.
    let a = [s * LEG_X, -s * FACE_L / HALF];
    Edge {
        i: k,
        a,
        b: [a[0], -a[1]],
        e: [0.0, s],
        n: [-s, 0.0],
        l: FACE_L,
        tag: EdgeTag::Inner,
        prev: k,
        next: k,
    }
}

/// One leg stop: its leg, floor key, level and whether it is the park's (its floor the study's).
struct LegStop {
    /// The leg.
    leg: usize,
    /// The floor key.
    key: &'static str,
    /// The level.
    z: f64,
    /// At the park.
    park: bool,
}

/// The stops, the park's first.
fn stops() -> Vec<LegStop> {
    let mut terr: Vec<(usize, f64)> = Vec::new();
    for (k, first) in FIRST.iter().enumerate() {
        let mut ty = LEG_FOOT + first;
        while ty < LEG_TOP - TOP_CLEAR {
            terr.push((k, ty + FLOOR_RISE));
            ty += STEP;
        }
    }
    terr.sort_by(|a, b| a.1.total_cmp(&b.1));
    let mut out: Vec<LegStop> = (0..WALLS.len())
        .map(|leg| LegStop {
            leg,
            key: PARKS[leg],
            z: PY,
            park: true,
        })
        .collect();
    out.extend(terr.into_iter().zip(TERRACES).map(|((leg, z), key)| LegStop {
        leg,
        key,
        z,
        park: false,
    }));
    out
}

/// A face's frame in plan: along it from its start (`u`) and out from it (`d`).
struct FaceFrame {
    /// The face's start.
    o: Vec2,
    /// Along it.
    e: Vec2,
    /// Out from it.
    n: Vec2,
}

impl FaceFrame {
    /// The frame of `f`.
    fn of(ctx: &Ctx, f: &Edge) -> Self {
        Self {
            o: plan2(ctx.place, f.a),
            e: geo::dir2(ctx.place, f.e),
            n: geo::dir2(ctx.place, f.n),
        }
    }

    /// `(u, d)` of a plan point.
    fn ud(&self, p: Vec2) -> [f64; 2] {
        [(p - self.o).dot(self.e), (p - self.o).dot(self.n)]
    }

    /// The plan point at `(u, d)`.
    fn at(&self, u: f64, d: f64) -> Vec2 {
        self.o + self.e * u + self.n * d
    }

    /// The plan rectangle `[u0, u1] x [d0, d1]`.
    fn rect(&self, u: [f64; 2], d: [f64; 2]) -> Vec<Vec2> {
        geo::ccw(vec![
            self.at(u[0], d[0]),
            self.at(u[1], d[0]),
            self.at(u[1], d[1]),
            self.at(u[0], d[1]),
        ])
    }

    /// The door across `span` on the face from `z[0]` to `z[1]`, facing out of the face (`lower::opening`).
    fn door(&self, span: [f64; 2], z: [f64; 2]) -> Door {
        let flat = |v: Vec2| Vec3::new(v.x, v.y, 0.0);
        Door {
            centre: self.at((span[0] + span[1]) / HALF, 0.0).at_z((z[0] + z[1]) / HALF),
            axes: [flat(self.e), Vec3::new(0.0, 0.0, 1.0)],
            half: [(span[1] - span[0]) / HALF, (z[1] - z[0]) / HALF],
            out: flat(self.n),
        }
    }

    /// The `u` and `d` extent of plan points.
    fn extent(&self, pts: impl Iterator<Item = Vec2>) -> [[f64; 2]; 2] {
        let mut out = [[f64::INFINITY, f64::NEG_INFINITY]; 2];
        for p in pts {
            for (k, v) in self.ud(p).into_iter().enumerate() {
                out[k] = [out[k][0].min(v), out[k][1].max(v)];
            }
        }
        out
    }
}

/// The middle of a leg's lobby: behind the face's middle `p0` so that all of the lobby laid unturned, opening to `side`,
/// stands `clear` behind the face (behind the glass's back). Turned square to the face about it, the lobby reaches no
/// further out (checked in [`build`]).
fn set_back(ctx: &Ctx, frame: &FaceFrame, p0: Vec2, side: f64, clear: f64) -> Vec2 {
    let (f, lay) = stops::frame(ctx, side, p0);
    let laid_at = |u: f64, v: f64| f.at(u, v, 0.0).plan();
    let out = [
        laid_at(lay.ub, lay.vb0),
        laid_at(lay.um, lay.vb0),
        laid_at(lay.um, lay.vb1),
        laid_at(lay.ub, lay.vb1),
    ]
    .iter()
    .map(|c| frame.ud(*c)[1] - frame.ud(p0)[1])
    .fold(f64::NEG_INFINITY, f64::max);
    p0 - frame.n * (clear + out)
}

/// Builds the leg stops and their lift rows.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, storey: &StoreyRule) -> Result<()> {
    if ctx.tower != TowerKey::SkyGate {
        return Ok(());
    }
    let walks: Vec<ParkBox> = park_boxes(ctx.study)
        .into_iter()
        .filter(|b| WALK_SITES.contains(&b.site()))
        .collect();
    park_floors(ctx, acc, &walks);
    let head = PORTAL_H.max(ctx.lobby.lobby_h + ctx.lobby.car_slab);
    for (b, s) in stops().into_iter().enumerate() {
        let f = face(s.leg);
        let frame = FaceFrame::of(ctx, &f);
        let p0 = frame.at(f.l / HALF, 0.0);
        // The hall opens out of the leg, to the side along plan x of the face's outward normal.
        let side = frame.n.x.signum();
        let clear = GLASS_IN + PANEL_DEPTH;
        let tag = crate::study::PieceTag {
            builder: acc.builder,
            helper: Helper::Inline,
            site: SITE_PORTAL,
            call: 0,
        };
        let error = |why| LowerError::Unmapped { tag, why };
        let turn = Turn::square(ctx.place.yaw_deg, set_back(ctx, &frame, p0, side, clear), tag)?;
        if (turn.dir(Vec3::X * side).plan() - frame.n).length() > SQUARE {
            return Err(error(NOT_SQUARE).into());
        }
        let stop = Stop {
            floor: s.key,
            wall: Some(WALLS[s.leg]),
            model: s.key,
            storey: Some(storey.storey(s.z)),
        };
        let index = stops::B_SKY + 1 + u32::try_from(b).unwrap_or(u32::MAX);
        let lift = ctx.id(ElementKind::Lobby, index, F_LIFT);
        let shell_id = ctx.id(ElementKind::Lobby, index, F_SHELL);
        acc.model(lift, &[s.key, M_LIFT]);
        acc.model(shell_id, &[s.key]);
        let laid = stops::lay_lobby(
            ctx,
            acc,
            lift,
            stops::turned(ctx, Place { side, turn }),
            s.z,
            (SITE_PORTAL, s.park, stops::NO_PIT),
        )?;
        if !s.park {
            // The shell's floor is the lobby's: its sills, wholly in it, end a set under its top.
            for r in acc.g.out.rows.get_mut(&lift).into_iter().flatten() {
                in_floor(&mut r.part, s.z, ctx.lobby.set);
            }
        }
        let um = f.l / HALF;
        let [ru, rd] = frame.extent(laid.footprint().into_iter());
        if rd[1] > -clear + EPS {
            return Err(error(PAST_GLASS).into());
        }
        let ud = [
            [ru[0].min(um - PORTAL_W / HALF), ru[1].max(um + PORTAL_W / HALF)],
            [rd[0], -clear],
        ];
        shell(ctx, acc, shell_id, &frame, ud, [s.z, s.z + head], s.park)?;
        let poly = frame.rect(ud[0], ud[1]);
        acc.g.stops.push(StopVolume {
            floor: s.key,
            role: StopRole::Shell,
            poly: poly.clone(),
            z: [s.z, s.z + head],
        });
        let span = frame.extent(laid.zone().into_iter())[0];
        if s.park {
            acc.g.doors.push(frame.door(span, [s.z, s.z + head]));
        }
        let out = if s.park {
            park_walk(ctx, &walks, &frame, span, s.z)?
        } else {
            DECK[1] / HALF
        };
        threshold(ctx, acc, shell_id, &frame, span, [clear, out], s.z, s.park)?;
        let tp = laid.teleport();
        acc.g.walks.push(Walk {
            name: if s.park { WALK_PARK } else { WALK_LEG },
            from: Vec3::new(tp.x, tp.y, s.z),
            to: frame.at((span[0] + span[1]) / HALF, out).at_z(s.z),
            width: AISLE,
        });
        study(ctx, acc, &f, span, s.z, &poly);
        if s.park {
            // The study's floor (segment 1's soffit) runs on from the shell's front to the face.
            acc.g.floors.push(StudyFloor {
                poly: frame.rect(span, [-clear, 0.0]),
                z: s.z,
            });
        } else {
            terrace(ctx, acc, &f, s.z);
        }
        acc.g.lifts.push(stops::row(ctx, stop, &laid));
    }
    Ok(())
}

/// A park box's plan outline.
fn outline(ctx: &Ctx, b: &ParkBox) -> Vec<Vec2> {
    let pts = [
        [b.lo[0], b.lo[2]],
        [b.hi[0], b.lo[2]],
        [b.hi[0], b.hi[2]],
        [b.lo[0], b.hi[2]],
    ];
    geo::ccw(pts.iter().map(|p| plan2(ctx.place, *p)).collect())
}

/// How far out from the face the walk onto the park ends: on the park's nearest walk surface at the stop's level `z`
/// that spans an aisle about the middle of the opening `span`, half an aisle in from its near edge.
fn park_walk(ctx: &Ctx, walks: &[ParkBox], frame: &FaceFrame, span: [f64; 2], z: f64) -> Result<f64> {
    let mid = (span[0] + span[1]) / HALF;
    let mut best: Option<f64> = None;
    for b in walks.iter().filter(|b| (b.top() - z).abs() <= super::check::RISER) {
        let [bu, bd] = frame.extent(outline(ctx, b).into_iter());
        if bu[0] > mid - AISLE / HALF || bu[1] < mid + AISLE / HALF || bd[1] <= 0.0 {
            continue;
        }
        let near = bd[0].max(0.0) + AISLE / HALF;
        if near <= bd[1] && best.is_none_or(|d| near < d) {
            best = Some(near);
        }
    }
    best.ok_or_else(|| {
        LowerError::Unmapped {
            tag: crate::game::park::pieces::tag(SITE_PORTAL, 0),
            why: NO_PARK_WALK,
        }
        .into()
    })
}

/// The threshold across the opening `span`, level with the stop's floor at `z`, as deep as the lobby's floor: on a
/// terrace from a set (`Kit.Detail.COPLANAR_SET`) inside the shell's floor, behind the face glass's back at `d[0]`, out
/// to the face, then on the terrace's slab to the deck's start; at the park from the face out to `d[1]` on the park's
/// walk, its top a set under the study floor's. It fills only what no study piece already holds ([`open_floor`]): it
/// stops at the study's floors, slabs, frames and glass that reach its level, and stands on those under it. On a
/// terrace the face's glass is cut at the stop's portal (`lower::opening`), so the glass under the doorway tops at the
/// stop's floor and holds that strip of it. No face of it lies in the glass's back or the study floor's top ("No
/// z-fighting").
#[allow(clippy::too_many_arguments)]
fn threshold(
    ctx: &Ctx,
    acc: &mut Acc,
    id: ElementId,
    frame: &FaceFrame,
    span: [f64; 2],
    d: [f64; 2],
    z: f64,
    park: bool,
) -> Result<()> {
    let stone = ctx.finish(Mat::Stone);
    let set = ctx.lobby.set;
    let floor = z - ctx.lobby.car_slab;
    let slab_top = z - (FLOOR_RISE - SLAB_H / HALF);
    let parts: Vec<([f64; 2], [f64; 2])> = if park {
        vec![([0.0, d[1]], [floor, z - set])]
    } else {
        vec![([-d[0] - set, 0.0], [floor, z]), ([0.0, DECK[0] / HALF], [slab_top, z])]
    };
    let solids = study_solids(ctx.study, ctx.place, &acc.g.doors, set)?;
    for (dd, [z0, z1]) in parts {
        let tag = acc.tag(Helper::Inline, SITE_PORTAL);
        let (pieces, met) = open_floor(frame.rect(span, dd), [z0, z1], &solids);
        for (piece, foot) in pieces {
            for row in slab(&piece, foot, z1, &stone, tag)? {
                acc.push(id, row, SOLID, None);
            }
        }
        acc.g.floors.extend(met.floors);
        acc.g.walls.extend(met.walls);
    }
    Ok(())
}

/// What a threshold's walk meets of the study where the threshold stops: its floors and the walls of what stands up
/// through it.
#[derive(Default)]
struct Met {
    /// The study floors at the threshold's level.
    floors: Vec<StudyFloor>,
    /// The sides of the study solids standing up through it.
    walls: Vec<StudyWall>,
}

/// The convex `poly` from `z[0]` to `z[1]` less what the study's solids hold there, as convex pieces each with its foot: a solid reaching the top (within [`MIN_THICKNESS`]) takes its plan footprint out, and within `poly`
/// its top is the study floor the walk meets there (within a riser of the threshold's) or its sides are walls (a solid
/// standing up through it); a lower one raises the piece's foot over it to its top.
fn open_floor(poly: Vec<Vec2>, z: [f64; 2], solids: &[StudySolid]) -> (Vec<(Vec<Vec2>, f64)>, Met) {
    let (lo, hi) = box2(&poly);
    let rect = geo::ccw(poly.clone());
    let apart = |a: (Vec2, Vec2), b: (Vec2, Vec2)| a.0.x >= b.1.x || a.1.x <= b.0.x || a.0.y >= b.1.y || a.1.y <= b.0.y;
    let mut pieces = vec![(poly, z[0])];
    let mut met = Met::default();
    for s in solids {
        if s.lo.z >= z[1] - COINCIDENT || s.hi.z <= z[0] + COINCIDENT {
            continue;
        }
        let foot = geo::ccw(hull(&s.pts.iter().map(|p| p.plan()).collect::<Vec<_>>()));
        // A footprint with no area (an upright panel seen edge on) holds no floor and splits nothing.
        if foot.len() < 3 || geo::area(&foot) <= MIN_THICKNESS * MIN_THICKNESS || apart(box2(&foot), (lo, hi)) {
            continue;
        }
        // A solid whose top is within a part's least thickness of the threshold's holds its level (a thinner piece over
        // it couldn't be built).
        let through = s.hi.z >= z[1] - MIN_THICKNESS;
        if through {
            let within = inside(&foot, &rect);
            if within.len() >= 3 && geo::area(&within) > MIN_THICKNESS * MIN_THICKNESS {
                if s.hi.z <= z[1] + RISER {
                    met.floors.push(StudyFloor {
                        poly: within,
                        z: s.hi.z,
                    });
                } else {
                    for i in 0..within.len() {
                        met.walls.push(StudyWall {
                            at: [within[i], within[(i + 1) % within.len()]],
                            z: [s.lo.z, s.hi.z],
                        });
                    }
                }
            }
        }
        let fb = box2(&foot);
        pieces = pieces
            .into_iter()
            .flat_map(|(p, foot_z)| {
                if apart(fb, box2(&p)) || foot_z >= s.hi.z {
                    return vec![(p, foot_z)];
                }
                let mut out: Vec<(Vec<Vec2>, f64)> =
                    geo::subtract(&p, &foot).into_iter().map(|q| (q, foot_z)).collect();
                if !through {
                    let over = inside(&p, &foot);
                    if over.len() >= 3 {
                        out.push((over, s.hi.z));
                    }
                }
                out
            })
            .collect();
    }
    (pieces, met)
}

/// The part of the convex `poly` inside the convex counter-clockwise `within`.
fn inside(poly: &[Vec2], within: &[Vec2]) -> Vec<Vec2> {
    let mut out = poly.to_vec();
    for i in 0..within.len() {
        let (a, b) = (within[i], within[(i + 1) % within.len()]);
        // The outward normal of a counter-clockwise edge.
        out = geo::clip(&out, a, Vec2::new(b.y - a.y, a.x - b.x));
    }
    out
}

/// A plan polygon's bounds.
fn box2(p: &[Vec2]) -> (Vec2, Vec2) {
    p.iter().fold(
        (
            Vec2::new(f64::INFINITY, f64::INFINITY),
            Vec2::new(f64::NEG_INFINITY, f64::NEG_INFINITY),
        ),
        |(lo, hi), q| {
            (
                Vec2::new(lo.x.min(q.x), lo.y.min(q.y)),
                Vec2::new(hi.x.max(q.x), hi.y.max(q.y)),
            )
        },
    )
}

/// The shell: its floor (unless the study's, at the park), a ceiling over its head and a wall outside each side of the
/// rectangle `ud` (in the face's frame) but its front, toward the face, which is open; each of the study's stone and the
/// house's core wall thick. The floor is the lobby's floor deep and a set (`Kit.Detail.COPLANAR_SET`) more, so the
/// lobby's feet (its lift wall, sills and shafts, a floor deep) end inside it rather than in its underside; the sills,
/// wholly in it, end a set under its top (`game::park::lobby::in_floor`). It runs on under the walls, so its edges lie
/// in the walls' outer faces, never in the square lobby's back or sides ("No z-fighting").
fn shell(
    ctx: &Ctx,
    acc: &mut Acc,
    id: ElementId,
    frame: &FaceFrame,
    ud: [[f64; 2]; 2],
    z: [f64; 2],
    park: bool,
) -> Result<()> {
    let t = ctx.lobby.core_wall;
    let stone = ctx.finish(Mat::Stone);
    let [u, d] = ud;
    let poly = frame.rect(u, d);
    if !park {
        let tag = acc.tag(Helper::Inline, SITE_PORTAL);
        let under = frame.rect([u[0] - t, u[1] + t], [d[0] - t, d[1]]);
        for row in slab(&under, z[0] - ctx.lobby.car_slab - ctx.lobby.set, z[0], &stone, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    let tag = acc.tag(Helper::Inline, SITE_PORTAL);
    for row in slab(&poly, z[1], z[1] + t, &stone, tag)? {
        acc.push(id, row, SOLID, None);
    }
    let walls = [
        ([u[0] - t, u[1] + t], [d[0] - t, d[0]]),
        ([u[0] - t, u[0]], [d[0], d[1]]),
        ([u[1], u[1] + t], [d[0], d[1]]),
    ];
    for (wu, wd) in walls {
        let c = frame.at((wu[0] + wu[1]) / HALF, (wd[0] + wd[1]) / HALF);
        let wall = upright(
            c.at_z((z[0] + z[1]) / HALF),
            frame.e,
            [wu[1] - wu[0], wd[1] - wd[0], z[1] - z[0]],
        );
        let tag = acc.tag(Helper::Inline, SITE_PORTAL);
        acc.push(id, geo::row(&wall, &stone, tag)?, SOLID, None);
    }
    Ok(())
}

/// The study pieces round a leg stop the walks meet: the face's glass and the portal less the opening (recorded) and
/// the side screens; the shell's floor `poly` at the stop's level.
fn study(ctx: &Ctx, acc: &mut Acc, f: &Edge, span: [f64; 2], z: f64, poly: &[Vec2]) {
    let um = f.l / HALF;
    let wall = |u: [f64; 2], d: f64| [plan2(ctx.place, fpt(f, u[0], d)), plan2(ctx.place, fpt(f, u[1], d))];
    let zs = [z, z + PORTAL_H];
    for (u, d) in [
        ([0.0, span[0]], -GLASS_IN),
        ([span[1], f.l], -GLASS_IN),
        ([um - PORTAL_W / HALF, span[0]], PORTAL_FRONT / HALF),
        ([span[1], um + PORTAL_W / HALF], PORTAL_FRONT / HALF),
    ] {
        if u[1] > u[0] {
            acc.g.walls.push(StudyWall { at: wall(u, d), z: zs });
        }
    }
    for s in [-1.0, 1.0] {
        let u = um + s * SCREEN_U;
        let at = [
            plan2(ctx.place, fpt(f, u, SCREEN_OUT[0])),
            plan2(ctx.place, fpt(f, u, SCREEN_OUT[1])),
        ];
        acc.g.walls.push(StudyWall { at, z: zs });
    }
    acc.g.changes.push(StudyChange::Opening {
        what: OPENING,
        at: [
            plan2(ctx.place, fpt(f, span[0], 0.0)),
            plan2(ctx.place, fpt(f, span[1], 0.0)),
        ],
        z: zs,
    });
    acc.g.floors.push(StudyFloor { poly: poly.to_vec(), z });
}

/// The park's walk surfaces as the walks' floors (each box's top) and ways (the park guards their edges).
fn park_floors(ctx: &Ctx, acc: &mut Acc, walks: &[ParkBox]) {
    for b in walks {
        let poly = outline(ctx, b);
        acc.g.ways.push(poly.clone());
        acc.g.floors.push(StudyFloor { poly, z: b.top() });
    }
}

/// A terrace's slab, deck and balustrades (html lines 1046, 1048, 1050 and 1052: along its front and its two sides) at the
/// stop's level `z`.
fn terrace(ctx: &Ctx, acc: &mut Acc, f: &Edge, z: f64) {
    let um = f.l / HALF;
    let zs = [z, z + PORTAL_H];
    let wt = (f.l - TERRACE_SHORT) / HALF;
    let p = DECK[1];
    for (a, b) in [
        ([um - wt, p], [um + wt, p]),
        ([um - wt, 0.0], [um - wt, p]),
        ([um + wt, 0.0], [um + wt, p]),
    ] {
        let at = [
            plan2(ctx.place, fpt(f, a[0], a[1])),
            plan2(ctx.place, fpt(f, b[0], b[1])),
        ];
        acc.g.walls.push(StudyWall { at, z: zs });
    }
    let w = (f.l - TERRACE_SHORT - DECK[0]) / HALF;
    let deck: Vec<Vec2> = [
        [um - w, DECK[0] / HALF],
        [um + w, DECK[0] / HALF],
        [um + w, DECK[1] - DECK[0] / HALF],
        [um - w, DECK[1] - DECK[0] / HALF],
    ]
    .iter()
    .map(|q| plan(ctx.place, fpt(f, q[0], q[1]), z).plan())
    .collect();
    acc.g.floors.push(StudyFloor {
        poly: geo::ccw(deck),
        z,
    });
    // The terrace's slab round the deck (html line 1046), its top under the deck's.
    let slab: Vec<Vec2> = [[um - wt, 0.0], [um + wt, 0.0], [um + wt, p], [um - wt, p]]
        .iter()
        .map(|q| plan2(ctx.place, fpt(f, q[0], q[1])))
        .collect();
    acc.g.floors.push(StudyFloor {
        poly: geo::ccw(slab),
        z: z - (FLOOR_RISE - SLAB_H / HALF),
    });
}
