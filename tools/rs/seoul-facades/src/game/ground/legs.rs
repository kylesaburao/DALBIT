//! SKY GATE's leg stops (brief 64 items 21 and 22): a bank per leg (`wall` `LegA` on the study's -x leg, `LegB` on its
//! +x leg), each stopping at the park's level (`LegPark1`, `LegPark2`) and at its leg's three sky terraces
//! (`LegTerrace1` to `LegTerrace6`, numbered lowest first, the odd ones on the -x leg; html lines 815 and 846).
//!
//! Each stop is a shell inside the leg behind the study's lift-stop portal (html line 847) on the leg's inner face: its
//! floor level with the terrace's deck (the stop's `vy`), a ceiling at the portal's head and walls round it, open to the
//! face, with today's lift hall in it on a wall across plan x (G5's rule), its mouth facing the face and kept clear of
//! the face's glass. At the park the floor is the study's (segment 1's soffit to 1,701), so the shell has none. The walk
//! from each stop's lift to its terrace needs an opening through the face's glass and the portal: recorded.

use geom::{Vec2, Vec3};
use seoul_core::facts::tower_key::TowerKey;

use super::geo::{self, Edge, plan, plan2, slab, upright};
use super::hall::{AISLE, put};
use super::stops::{F_LIFT, F_SHELL, Stop, Template};
use super::today::{TODAY_CEILING, TODAY_CEILING_TOP, TODAY_FLOOR_FINISH, TODAY_FLOOR_T};
use super::{Acc, Ctx, M_LIFT, SOLID, StoreyRule, StudyChange, StudyFloor, StudyWall, Walk};
use crate::lower::error::Result;
use crate::lower::limits::PANEL_DEPTH;
use crate::lower::section::hull;
use crate::names::{ElementKind, Helper};

/// The legs' inner faces (html lines 803 and 804, `clipX(Bp, -/+162.5)`), their length (`Bp`'s depth, html line 799),
/// and each leg's first terrace over the legs' foot (`ty`, 150 and 255) at 1,700.
const LEG_X: f64 = 162.5;
const FACE_L: f64 = 375.0;
const LEG_FOOT: f64 = 1700.0;
const FIRST: [f64; 2] = [150.0, 255.0];
/// The terraces' step, and how far under the legs' top (2,560) the last stops (html line 815).
const STEP: f64 = 215.0;
const LEG_TOP: f64 = 2560.0;
const TOP_CLEAR: f64 = 90.0;
/// The stop's floor over the terrace's slab (html line 846, `vy = ty + 2.6`).
const FLOOR_RISE: f64 = 2.6;
/// The portal (html line 847): its width, height, and its front (0.6 out, 1.2 deep).
const PORTAL_W: f64 = 46.0;
const PORTAL_H: f64 = 21.0;
const PORTAL_FRONT: f64 = 1.2;
/// The inner face's glass's set-in (html line 808, `-1.5` on an `i` face).
const GLASS_IN: f64 = 1.5;
/// The terrace's deck (html line 819): its width short of the face's less 110 (html line 816), its depth out.
const DECK: [f64; 2] = [4.0, 100.0];
const TERRACE_SHORT: f64 = 110.0;
/// The side screens' place from the stop's middle and their reach out (html lines 852 and 853).
const SCREEN_U: f64 = 24.0;
const SCREEN_OUT: [f64; 2] = [1.5, 15.5];
/// The park's level (html line 930, `PY`).
const PARK_Y: f64 = 1701.0;
/// The html lines the leg stops stand behind: the terrace stop's portal.
const SITE_PORTAL: u32 = 847;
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
/// The walk out of each leg stop, and the opening it needs.
const WALK_LEG: &str = "a leg stop's lift to its terrace";
const OPENING: &str = "a leg's inner-face glass and its lift stop's portal, leaves and their light lines (html lines 847 to 851), where the stop's threshold crosses them";

/// The inner face of leg `k` (0 the -x leg, 1 the +x leg) as an edge, its normal into the opening.
fn face(k: usize) -> Edge {
    let s = if k == 0 { -1.0 } else { 1.0 };
    // n = (-e.z, e.x): the -x leg's face looks +x along -z, the +x leg's looks -x along +z.
    Edge {
        i: k,
        a: [s * LEG_X, -s * FACE_L / HALF],
        e: [0.0, s],
        n: [-s, 0.0],
        l: FACE_L,
        main: false,
    }
}

/// The stops: leg, floor key, level, whether the floor is the study's.
fn stops() -> Vec<(usize, &'static str, f64, bool)> {
    let mut terr: Vec<(usize, f64)> = Vec::new();
    for (k, first) in FIRST.iter().enumerate() {
        let mut ty = LEG_FOOT + first;
        while ty < LEG_TOP - TOP_CLEAR {
            terr.push((k, ty + FLOOR_RISE));
            ty += STEP;
        }
    }
    terr.sort_by(|a, b| a.1.total_cmp(&b.1));
    let mut out: Vec<(usize, &'static str, f64, bool)> =
        (0..WALLS.len()).map(|k| (k, PARKS[k], PARK_Y, true)).collect();
    out.extend(terr.into_iter().zip(TERRACES).map(|((k, z), key)| (k, key, z, false)));
    out
}

/// Builds the leg stops and their lift rows.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, tpl: &Template, storey: &StoreyRule) -> Result<()> {
    if ctx.tower != TowerKey::SkyGate {
        return Ok(());
    }
    for (b, (k, key, z, study_floor)) in stops().into_iter().enumerate() {
        let f = face(k);
        let um = f.l / HALF;
        let p0 = plan2(ctx.place, f.at(um, 0.0));
        let into = geo::dir2(ctx.place, [-f.n[0], -f.n[1]]);
        let along = geo::dir2(ctx.place, f.e);
        // The hall opens out of the leg: its side along plan x is the outward normal's.
        let mirror = (-into.x).signum() != tpl.inward.signum();
        let clear = GLASS_IN + PANEL_DEPTH;
        let mouth = p0 + into * (clear + tpl.half * into.y.abs());
        let stop = Stop {
            floor: key,
            wall: Some(WALLS[k]),
            model: key,
            z,
            storey: Some(storey.storey(z)),
        };
        let lift = ctx.id(ElementKind::Lobby, super::stops::B_SKY + 1 + b as u32, F_LIFT);
        let shell_id = ctx.id(ElementKind::Lobby, lift.b, F_SHELL);
        acc.model(lift, &[key, M_LIFT]);
        acc.model(shell_id, &[key]);
        let rows = tpl.rows_at(mouth, mirror, z, PORTAL_H, study_floor)?;
        let mut pts = vec![
            p0 + into * clear - along * (PORTAL_W / HALF),
            p0 + into * clear + along * (PORTAL_W / HALF),
        ];
        for r in &rows {
            let h = Vec2::new(r.size[0] / HALF, r.size[1] / HALF);
            for s in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]] {
                pts.push(Vec2::new(r.centre[0] + s[0] * h.x, r.centre[1] + s[1] * h.y));
            }
            let tag = acc.tag(Helper::Inline, SITE_PORTAL);
            put(acc, lift, r, tag)?;
        }
        let poly = hull(&pts);
        shell(acc, shell_id, &poly, [pts[0], pts[1]], z, study_floor)?;
        let row = tpl.row_at(ctx, stop, mouth, mirror);
        let span = opening(&f, ctx, &rows);
        if !study_floor {
            threshold(ctx, acc, shell_id, &f, span, z, clear)?;
        }
        // Out onto the terrace's deck; at the park, into the shell's front behind the glass (the park is L5's).
        let to = if study_floor {
            p0 + into * (GLASS_IN + AISLE)
        } else {
            p0 - into * (DECK[1] / HALF)
        };
        acc.g.walks.push(Walk {
            name: WALK_LEG,
            from: Vec3::new(row.teleport[0], row.teleport[1], z),
            to: to.at_z(z),
            width: AISLE,
        });
        study(ctx, acc, &f, span, z, study_floor, &poly);
        acc.g.lifts.push(row);
    }
    Ok(())
}

/// The terrace slab's depth (html line 817, `fbox(T, 'soffit', f, um, ty, P / 2, W, 4, P)`): its top is the stop's floor
/// less the floor's rise over the slab's middle and half the slab.
const SLAB_H: f64 = 4.0;

/// The threshold across the opening `span`, level with the stop's floor at `z`: from the shell's front `clear` behind
/// the face out to the face as deep as the shell's floor, and on from the face to the deck's start on the terrace's
/// slab. It crosses the face's glass and the portal where the opening (recorded) takes them out.
fn threshold(
    ctx: &Ctx,
    acc: &mut Acc,
    id: crate::names::ElementId,
    f: &Edge,
    span: [f64; 2],
    z: f64,
    clear: f64,
) -> Result<()> {
    let slab_top = z - (FLOOR_RISE - SLAB_H / HALF);
    for (d, z0) in [([-clear, 0.0], z - TODAY_FLOOR_T), ([0.0, DECK[0] / HALF], slab_top)] {
        let q = super::band::quad(ctx, f, span, d);
        let tag = acc.tag(Helper::Inline, SITE_PORTAL);
        for row in slab(&q, z0, z, TODAY_FLOOR_FINISH, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    Ok(())
}

/// The span along the face the walk needs open: the lift hall's mouth seen square to the face.
fn opening(f: &Edge, ctx: &Ctx, rows: &[super::today::TodayRow]) -> [f64; 2] {
    let o = plan2(ctx.place, f.a);
    let e = geo::dir2(ctx.place, f.e);
    let us = rows
        .iter()
        .filter(|r| r.name == Some(super::stops::N_ZONE))
        .flat_map(|r| {
            let h = Vec2::new(r.size[0] / HALF, r.size[1] / HALF);
            [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]
                .map(|s| (Vec2::new(r.centre[0] + s[0] * h.x, r.centre[1] + s[1] * h.y) - o).dot(e))
        })
        .collect::<Vec<f64>>();
    let lo = us.iter().copied().fold(f64::INFINITY, f64::min);
    let hi = us.iter().copied().fold(f64::NEG_INFINITY, f64::max);
    [lo, hi]
}

/// The shell: its floor (unless the study's), ceiling at the portal's head, and a wall along every side but the open
/// one, on the line through `face`,
/// each of today's floor stone and as deep as today's hall ceiling.
fn shell(
    acc: &mut Acc,
    id: crate::names::ElementId,
    poly: &[Vec2],
    face: [Vec2; 2],
    z: f64,
    study_floor: bool,
) -> Result<()> {
    let ceiling_t = TODAY_CEILING_TOP - TODAY_CEILING;
    if !study_floor {
        let tag = acc.tag(Helper::Inline, SITE_PORTAL);
        for row in slab(poly, z - TODAY_FLOOR_T, z, TODAY_FLOOR_FINISH, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    let tag = acc.tag(Helper::Inline, SITE_PORTAL);
    for row in slab(poly, z + PORTAL_H, z + PORTAL_H + ceiling_t, TODAY_FLOOR_FINISH, tag)? {
        acc.push(id, row, SOLID, None);
    }
    // A point on the open side's line (the mouth's nearest corner may lie on it too).
    let line = face[1] - face[0];
    let on_face = |p: Vec2| line.cross(p - face[0]).abs() <= geo::EPS * line.length();
    for i in 0..poly.len() {
        let (a, b) = (poly[i], poly[(i + 1) % poly.len()]);
        if on_face(a) && on_face(b) {
            continue;
        }
        let Ok(dir) = (b - a).normalise() else { continue };
        // Inside a counter-clockwise outline, its left: the wall stands half its thickness in.
        let mid = (a + b) * (1.0 / HALF) + dir.perp() * (ceiling_t / HALF);
        let wall = upright(
            mid.at_z(z + PORTAL_H / HALF),
            dir,
            [(b - a).length(), ceiling_t, PORTAL_H],
        );
        let tag = acc.tag(Helper::Inline, SITE_PORTAL);
        acc.push(id, geo::row(&wall, TODAY_FLOOR_FINISH, tag)?, SOLID, None);
    }
    Ok(())
}

/// The study pieces round a leg stop the walks meet: the face's glass and the portal less the opening (recorded), the
/// side screens, the terrace's deck (or at the park the study's floor under the shell).
fn study(ctx: &Ctx, acc: &mut Acc, f: &Edge, span: [f64; 2], z: f64, study_floor: bool, poly: &[Vec2]) {
    let um = f.l / HALF;
    let wall = |u: [f64; 2], d: f64| [plan2(ctx.place, f.at(u[0], d)), plan2(ctx.place, f.at(u[1], d))];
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
            plan2(ctx.place, f.at(u, SCREEN_OUT[0])),
            plan2(ctx.place, f.at(u, SCREEN_OUT[1])),
        ];
        acc.g.walls.push(StudyWall { at, z: zs });
    }
    acc.g.changes.push(StudyChange::Opening {
        what: OPENING,
        at: [
            plan2(ctx.place, f.at(span[0], 0.0)),
            plan2(ctx.place, f.at(span[1], 0.0)),
        ],
        z: zs,
    });
    if study_floor {
        acc.g.floors.push(StudyFloor { poly: poly.to_vec(), z });
        return;
    }
    // The terrace's balustrades (html lines 821 and 823): along its front and its two sides.
    let wt = (f.l - TERRACE_SHORT) / HALF;
    let p = DECK[1];
    for (a, b) in [
        ([um - wt, p], [um + wt, p]),
        ([um - wt, 0.0], [um - wt, p]),
        ([um + wt, 0.0], [um + wt, p]),
    ] {
        let at = [plan2(ctx.place, f.at(a[0], a[1])), plan2(ctx.place, f.at(b[0], b[1]))];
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
    .map(|q| plan(ctx.place, f.at(q[0], q[1]), z).plan())
    .collect();
    acc.g.floors.push(StudyFloor {
        poly: geo::ccw(deck),
        z,
    });
}
