//! `seoul_below_kit.room_shell` with `_tiles`, `_side_geometry`, `shell_pad`, `_room_wall`, `_door_opening_h`,
//! `_default_glow` and `_room_ceiling` (`seoul_below_kit.py:757` to 980), for a lift lobby: its default finishes,
//! ceiling services and `HwaDown` glow lines, no floor or slab cuts, and its landing side kept (`keep`).

use seoul_core::rows::Ref;

use crate::error::{Result, rule};
use crate::house::{DOOR_W_SINGLE, House};
use crate::names::kit::{DOOR_LIFT, LIGHTS};
use crate::names::{fin, flags, part, role};
use crate::shell::ceiling::{Line, ceiling_services, glow_line, interior_zone};
use crate::shell::frame::{Frame, Ids, Look, Place, Sink};
pub use crate::shell::record::{Room, RoomDoor, Side};
use crate::shell::wall::{Opening, Run, cut, door, wall};

/// The models the shell writes to: the room's, with its name (the Meta placement), and each swing leaf's.
#[derive(Clone, Debug)]
pub struct ShellModels<'a> {
    /// The room's model.
    pub room: &'a Ref,
    /// Its name.
    pub placement: &'a str,
    /// The leaf models, in the doors' leaf order.
    pub leaves: &'a [Ref],
}

/// `shell_pad(room, keep)`: each side's reach past its clear face.
fn pad(room: &Room, keep: &[Side], h: &House, side: Side) -> f64 {
    if room.omit.contains(&side) && !keep.contains(&side) {
        0.0
    } else {
        h.wall_t
    }
}

/// `room_shell(w, room, *, model, keep)` (module doc).
pub fn room_shell(sink: &mut Sink, h: &House, room: &Room, models: &ShellModels<'_>, keep: &[Side]) -> Result<()> {
    let ids = sink.ids(role::ROOM, models.placement)?;
    let model = models.room;
    let f = Frame::new(room.cx, room.cy, room.z, room.yaw);
    let (ft, slab) = (h.finish_t, h.slab_t);
    let (hw, hd, rh) = (room.w / 2.0, room.d / 2.0, room.h);
    let p = |s| pad(room, keep, h, s);
    let (su0, su1, sv0, sv1) = (
        -hw - p(Side::UMinus),
        hw + p(Side::UPlus),
        -hd - p(Side::VMinus),
        hd + p(Side::VPlus),
    );
    for (z_slab, component) in [(-ft - slab, part::SLAB), (rh + ft, part::ROOF)] {
        let meta = sink.meta(&ids, component)?;
        let look = Look {
            finish: fin::SLAB,
            flags: flags::STRUCT,
            meta,
            model,
        };
        sink.bx(
            &f,
            Place::at((su0 + su1) / 2.0, (sv0 + sv1) / 2.0, z_slab, su1 - su0, sv1 - sv0, slab),
            &look,
        )?;
    }
    tiles(sink, h, &f, (-hw, -hd, hw, hd), model, &ids)?;
    let meta = sink.meta(&ids, part::LINING)?;
    let look = Look {
        finish: fin::CEILING,
        flags: flags::STRUCT,
        meta,
        model,
    };
    sink.bx(&f, Place::at(0.0, 0.0, rh, 2.0 * hw, 2.0 * hd, ft), &look)?;
    for side in Side::ALL {
        if room.omit.contains(&side) {
            continue;
        }
        let doors: Vec<&RoomDoor> = room.doors.iter().filter(|d| d.side == side).collect();
        room_wall(sink, h, &f, room, side, &doors, models, &ids, &p)?;
    }
    room_ceiling(sink, h, &f, (hw, hd, rh), (model, models.placement))?;
    interior_zone(sink, &f, (-hw, -hd, hw, hd), (0.0, rh), (model, models.placement))
}

/// `_tiles(w, f, model, ids, u0, v0, u1, v1, finish, ())`.
fn tiles(sink: &mut Sink, h: &House, f: &Frame, (u0, v0, u1, v1): Line, model: &Ref, ids: &Ids) -> Result<()> {
    let (tile, j, ft) = (h.lower_tile, h.joint, h.finish_t);
    let nu = ((u1 - u0) / tile).ceil().max(1.0);
    let nv = ((v1 - v0) / tile).ceil().max(1.0);
    let edge = |lo: f64, hi: f64, i: f64, n: f64| {
        let a0 = lo + i * tile + if i > 0.0 { j / 2.0 } else { 0.0 };
        let a1 = hi.min(lo + (i + 1.0) * tile) - if i < n - 1.0 { j / 2.0 } else { 0.0 };
        (a0, a1)
    };
    let mut i = 0.0;
    while i < nu {
        let mut k = 0.0;
        while k < nv {
            let (a0, a1) = edge(u0, u1, i, nu);
            let (b0, b1) = edge(v0, v1, k, nv);
            if a1 - a0 > j && b1 - b0 > j {
                let meta = sink.meta(ids, part::TILE)?;
                let look = Look {
                    finish: fin::FLOOR,
                    flags: flags::STRUCT,
                    meta,
                    model,
                };
                sink.bx(
                    f,
                    Place::at((a0 + a1) / 2.0, (b0 + b1) / 2.0, -ft, a1 - a0, b1 - b0, ft),
                    &look,
                )?;
            }
            k += 1.0;
        }
        i += 1.0;
    }
    Ok(())
}

/// A side's wall line: its start and end, its face toward the room and its clear span, in the room's frame.
type SideLine = ((f64, f64), (f64, f64), f64, (f64, f64));

/// `_side_geometry(room, t, pad)[side]`: the wall line's ends, its face and its clear span.
fn side_geometry(room: &Room, t: f64, p: &dyn Fn(Side) -> f64, side: Side) -> SideLine {
    let (hw, hd) = (room.w / 2.0, room.d / 2.0);
    match side {
        Side::VMinus => (
            (-hw - p(Side::UMinus), -hd - t / 2.0),
            (hw + p(Side::UPlus), -hd - t / 2.0),
            -hd,
            (-hw, hw),
        ),
        Side::VPlus => (
            (-hw - p(Side::UMinus), hd + t / 2.0),
            (hw + p(Side::UPlus), hd + t / 2.0),
            hd,
            (-hw, hw),
        ),
        Side::UMinus => ((-hw - t / 2.0, -hd), (-hw - t / 2.0, hd), -hw, (-hd, hd)),
        Side::UPlus => ((hw + t / 2.0, -hd), (hw + t / 2.0, hd), hw, (-hd, hd)),
    }
}

/// `_door_opening_h(d, h)` for the kinds a lobby has: a landing the wall's full height, a house door
/// `DOOR_OPENING_H`.
fn door_opening_h(d: &RoomDoor, h: &House, rh: f64) -> Result<f64> {
    match d.kind.as_str() {
        DOOR_LIFT => Ok(rh + 2.0 * h.finish_t),
        "" => Ok(h.door_opening_h + h.finish_t),
        other => Err(rule(format!(
            "a lobby door of kind {other:?}: only house doors and landings are ported"
        ))),
    }
}

/// `_room_wall(w, f, model, ids, side, g, doors, h, fin, 0)`.
#[allow(clippy::too_many_arguments)]
fn room_wall(
    sink: &mut Sink,
    h: &House,
    f: &Frame,
    room: &Room,
    side: Side,
    doors: &[&RoomDoor],
    models: &ShellModels<'_>,
    ids: &Ids,
    p: &dyn Fn(Side) -> f64,
) -> Result<()> {
    let (t, ft, cw) = (h.wall_t, h.finish_t, h.casing_w);
    let (a, b, face, (s0, s1)) = side_geometry(room, t, p, side);
    let lead = s0 - if side.is_v() { a.0 } else { a.1 };
    let mut ops = Vec::new();
    for d in doors {
        let height = door_opening_h(d, h, room.h)?;
        ops.push(Opening {
            s: lead + (s1 - s0) / 2.0 + d.s,
            width: d.width,
            height,
            sill: 0.0,
        });
    }
    let run = Run {
        a,
        b,
        z0: -ft,
        h: room.h + 2.0 * ft,
        t,
    };
    wall(
        sink,
        h,
        f,
        run,
        fin::WALL_DARK,
        (models.room, models.placement),
        &ops,
        (ft, room.h + ft),
    )?;
    let wall_yaw = Frame::run(a.0, a.1, b.0, b.1).1;
    let mut leaves = models.leaves;
    for (d, op) in doors.iter().zip(&ops) {
        if d.kind == DOOR_LIFT {
            continue;
        }
        let (cu, cv) = Frame::along(a.0, a.1, b.0, b.1, op.s, 0.0);
        let n = if d.width > DOOR_W_SINGLE { 2 } else { 1 };
        let (mine, rest) = leaves
            .split_at_checked(n)
            .ok_or_else(|| rule("a lobby door with no leaf model"))?;
        leaves = rest;
        door(
            sink,
            h,
            f,
            (cu, cv),
            d.width,
            wall_yaw,
            (models.room, models.placement),
            mine,
        )?;
    }
    let (sk, sd) = (h.skirting_h, h.skirting_d);
    let mut spans = if side.is_v() {
        vec![(s0, s1)]
    } else {
        vec![(s0 + sd, s1 - sd)]
    };
    for d in doors {
        let casing = if d.kind == DOOR_LIFT { 0.0 } else { cw };
        spans = cut(&spans, d.s - d.width / 2.0 - casing, d.s + d.width / 2.0 + casing);
    }
    let into = -1.0_f64.copysign(face);
    for (sa, sb) in spans {
        if sb - sa <= h.joint {
            continue;
        }
        let (m, c) = ((sa + sb) / 2.0, face + into * sd / 2.0);
        let (pu, pv, su, sv) = if side.is_v() {
            (m, c, sb - sa, sd)
        } else {
            (c, m, sd, sb - sa)
        };
        let meta = sink.meta(ids, part::SKIRTING)?;
        let look = Look {
            finish: fin::SKIRTING,
            flags: flags::DECOR_LOCKED,
            meta,
            model: models.room,
        };
        sink.bx(f, Place::at(pu, pv, 0.0, su, sv, sk), &look)?;
    }
    Ok(())
}

/// `_default_glow(hw, hd)`: the glow lines and the bands between them the services fill.
fn default_glow(h: &House, hw: f64, hd: f64) -> (Vec<Line>, Vec<Line>) {
    let along_u = hw >= hd;
    let (long, short) = if along_u { (hw, hd) } else { (hd, hw) };
    let n = (2.0 * short / h.lower_tile).round_ties_even().max(1.0);
    let mut across = Vec::new();
    let mut i = 0.0;
    while i < n {
        across.push(-short + (i + 0.5) * 2.0 * short / n);
        i += 1.0;
    }
    let m = h.hwa_ceiling_clear;
    let lines = across
        .iter()
        .map(|&c| {
            if along_u {
                (-long + m, c, long - m, c)
            } else {
                (c, -long + m, c, long - m)
            }
        })
        .collect();
    let mut edges = vec![-short];
    edges.extend(&across);
    edges.push(short);
    let rects = edges
        .windows(2)
        .map(|e| {
            if along_u {
                (-long, e[0], long, e[1])
            } else {
                (e[0], -long, e[1], long)
            }
        })
        .collect();
    (lines, rects)
}

/// `_room_ceiling(w, f, model, hw, hd, h, True, "HwaDown", 0, None)`.
fn room_ceiling(
    sink: &mut Sink,
    h: &House,
    f: &Frame,
    (hw, hd, rh): (f64, f64, f64),
    model: (&Ref, &str),
) -> Result<()> {
    let (lines, rects) = default_glow(h, hw, hd);
    for line in lines {
        glow_line(sink, h, f, line, rh, model, (LIGHTS, h.lower_tile))?;
    }
    for r in rects {
        ceiling_services(sink, h, f, r, rh, model, h.lower_tile)?;
    }
    Ok(())
}
