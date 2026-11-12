//! A corridor's section (`seoul_below_corridor.py:390` to 560): the slab, tiles, drain and joints (`_floor`), the
//! side and end walls with their doors (`_walls`), the skirting, and the lining, roof and overhead services
//! (`_ceiling`).

use seoul_core::rows::{Ref, Stream};

use crate::error::Result;
use crate::names::lift::LEAF;
use crate::names::{fin, flags};
use crate::passage::Run;
use crate::passage::chord::End;
use crate::passage::kit::{cable_tray, drain_channel, pipe_run};
use crate::passage::names::Kind;
use crate::passage::record::{Opening, Wall};
use crate::passage::values::{
    BAND_EVERY_TILES, DRAIN_W, JOIN_TOL, LIGHT_KIND, PIPE_DROP, PIPE_RUNS, TRAY_DROP, TRAY_INSET, fin as cfin, role,
};
use crate::shell::ceiling::{ceiling_services, glow_line};
use crate::shell::frame::{Frame, Look, Place};
use crate::shell::wall::{self, Opening as WallOpening, Run as WallRun};

/// The side walls with their signs: (side, its v sign).
pub const SIDES: [(Wall, f64); 2] = [(Wall::L, 1.0), (Wall::R, -1.0)];
/// An end wall's yaw in the corridor's frame.
const END_WALL_YAW: f64 = 90.0;

/// `_layer(r, v_lo, v_hi, z0, z1, *, finish, meta, flags, inner)`: one box per segment over its span.
fn layer(
    r: &mut Run<'_>,
    (v_lo, v_hi): (f64, f64),
    (z0, z1): (f64, f64),
    (finish, meta, fl): (&str, u32, &str),
    inner: bool,
) -> Result<()> {
    let (lo, hi) = r.ch.span(inner, r.d);
    for (u0, u1, m) in r.pieces(lo, hi) {
        let look = Look {
            finish,
            flags: fl,
            meta,
            model: &m,
        };
        r.sink.bx(
            &r.f,
            Place::at((u0 + u1) / 2.0, (v_lo + v_hi) / 2.0, z0, u1 - u0, v_hi - v_lo, z1 - z0),
            &look,
        )?;
    }
    Ok(())
}

/// `_floor(r)`: the slab, the tiles either side of the drain, the drain, the joints, the reveals' tiles.
pub fn floor(r: &mut Run<'_>) -> Result<()> {
    let d = r.d;
    let (half, zt, z) = (r.ch.w / 2.0, r.ch.z - d.finish_t, r.ch.z);
    let slab = (fin::SLAB, r.meta.slab, flags::STRUCT);
    layer(r, (-half - d.t, half + d.t), (zt - d.slab_t, zt), slab, false)?;
    let vd0 = -r.ch.w / 2.0 + d.skirting_d;
    let vd1 = vd0 + DRAIN_W;
    let tiles = (fin::FLOOR, r.meta.of(role::TILES)?, flags::STRUCT);
    for band in [(-half, vd0), (vd1, half)] {
        layer(r, band, (zt, z), tiles, true)?;
    }
    let (lo, hi) = r.ch.span(true, d);
    let drain = r.meta.of(role::DRAIN)?;
    let vm = (vd0 + vd1) / 2.0;
    for (u0, u1, m) in r.pieces(lo, hi) {
        drain_channel(&mut r.sink, d, &r.f, (u0, vm, u1, vm), z, DRAIN_W, (&m, drain))?;
    }
    joints(r, vd1, half)?;
    reveal_floors(r)
}

/// `_joints(r, v0, v1)`: cross joints every tile (a paving band every `BAND_EVERY_TILES`) and the long joints on the
/// tile courses' lines, each `COPLANAR_SET` proud of the tiles.
fn joints(r: &mut Run<'_>, v0: f64, v1: f64) -> Result<()> {
    let d = r.d;
    let (lo, hi) = r.ch.span(true, d);
    let meta = r.meta.of(role::JOINT)?;
    let mut k = (lo / d.tile).floor() + 1.0;
    let stop = (hi / d.tile).ceil();
    while k < stop {
        let u = k * d.tile;
        #[allow(clippy::cast_possible_truncation)]
        let band = (k as i64).rem_euclid(BAND_EVERY_TILES) == 0;
        let width = if band { d.band_w } else { d.joint };
        k += 1.0;
        if u - width / 2.0 <= lo || u + width / 2.0 >= hi {
            continue;
        }
        let m = r.seg(u);
        let look = Look {
            finish: fin::WALL_DARK,
            flags: flags::TRIM_LOCKED,
            meta,
            model: &m,
        };
        r.sink.bx(
            &r.f,
            Place::at(u, (v0 + v1) / 2.0, r.ch.z, width, v1 - v0, d.set),
            &look,
        )?;
    }
    let mut j = (v0 / d.tile).ceil();
    while j * d.tile < v1 - d.joint {
        if j * d.tile > v0 + d.joint {
            for (u0, u1, m) in r.pieces(lo, hi) {
                let look = Look {
                    finish: fin::WALL_DARK,
                    flags: flags::TRIM_LOCKED,
                    meta,
                    model: &m,
                };
                let place = Place::at((u0 + u1) / 2.0, j * d.tile, r.ch.z, u1 - u0, d.joint, d.set);
                r.sink.bx(&r.f, place, &look)?;
            }
        }
        j += 1.0;
    }
    Ok(())
}

/// `_reveal_floors(r)`: tiles through each plain opening's reveal (a door's threshold fills its own).
fn reveal_floors(r: &mut Run<'_>) -> Result<()> {
    let d = r.d;
    let meta = r.meta.of(role::TILES)?;
    let mut boxes = Vec::new();
    for (side, sgn) in SIDES {
        for o in r.ch.side_openings(side) {
            if r.names.kind(&o.to) != Kind::Room {
                boxes.push((o.s, sgn * (r.ch.w / 2.0 + d.t / 2.0), o.width, d.t));
            }
        }
    }
    for (i, o) in r.ch.end_opening.iter().enumerate() {
        if let Some(o) = o
            && r.ch.end[i] == End::Wall
            && r.names.kind(&o.to) != Kind::Room
        {
            let u = if i == 0 { d.t / 2.0 } else { r.ch.l - d.t / 2.0 };
            boxes.push((u, 0.0, d.t, o.width));
        }
    }
    for (u, v, su, sv) in boxes {
        let m = r.seg(u);
        let look = Look {
            finish: fin::FLOOR,
            flags: flags::STRUCT,
            meta,
            model: &m,
        };
        r.sink
            .bx(&r.f, Place::at(u, v, r.ch.z - d.finish_t, su, sv, d.finish_t), &look)?;
    }
    Ok(())
}

/// `_opening_h(r, o)`: a door's rough opening, else the record's height.
pub fn opening_h(r: &Run<'_>, o: &Opening) -> f64 {
    if r.names.kind(&o.to) == Kind::Room {
        r.d.door_open_h
    } else {
        o.height
    }
}

/// `_walls(r)`: both side walls with their openings and doors, and the end walls.
pub fn walls(r: &mut Run<'_>) -> Result<()> {
    let d = r.d;
    let (z0, top) = (r.ch.z - d.finish_t, r.ch.z + r.ch.h + d.lining_t);
    let face = (d.finish_t, d.finish_t + r.ch.h);
    for (side, sgn) in SIDES {
        let half = r.ch.w / 2.0;
        let (v_lo, v_hi) = if sgn > 0.0 {
            (half, half + d.t)
        } else {
            (-half - d.t, -half)
        };
        let vc = (v_lo + v_hi) / 2.0;
        let (lo, hi) = r.ch.span(false, d);
        let meta = if sgn > 0.0 { r.meta.left } else { r.meta.right };
        let ops: Vec<Opening> = r.ch.side_openings(side).cloned().collect();
        for (u0, u1, m) in r.pieces(lo, hi) {
            let cuts: Vec<WallOpening> = ops
                .iter()
                .filter(|o| u0 < o.s && o.s < u1)
                .map(|o| WallOpening {
                    s: o.s - u0,
                    width: o.width,
                    height: opening_h(r, o) + d.finish_t,
                    sill: 0.0,
                })
                .collect();
            let run = WallRun {
                a: (u0, vc),
                b: (u1, vc),
                z0,
                h: top - z0,
                t: d.t,
            };
            r.given(meta, |r| {
                wall::wall(
                    &mut r.sink,
                    &d.house,
                    &r.f,
                    run,
                    cfin::WALL,
                    (&m, &r.ch.rec.name),
                    &cuts,
                    face,
                )
            })?;
        }
        for o in &ops {
            door(r, o, (o.s, vc), 0.0)?;
        }
    }
    let end_wall = r.meta.of(role::END_WALL)?;
    for i in 0..2 {
        if r.ch.end[i] != End::Wall {
            continue;
        }
        let u = if i == 0 { d.t / 2.0 } else { r.ch.l - d.t / 2.0 };
        let o = r.ch.end_opening[i].clone();
        let cuts: Vec<WallOpening> = o
            .iter()
            .map(|o| WallOpening {
                s: r.ch.w / 2.0,
                width: o.width,
                height: opening_h(r, o) + d.finish_t,
                sill: 0.0,
            })
            .collect();
        let m = r.seg(u);
        let half = r.ch.w / 2.0;
        let run = WallRun {
            a: (u, -half),
            b: (u, half),
            z0,
            h: top - z0,
            t: d.t,
        };
        r.given(end_wall, |r| {
            wall::wall(
                &mut r.sink,
                &d.house,
                &r.f,
                run,
                cfin::WALL,
                (&m, &r.ch.rec.name),
                &cuts,
                face,
            )
        })?;
        if let Some(o) = o {
            door(r, &o, (u, 0.0), END_WALL_YAW)?;
        }
    }
    Ok(())
}

/// `_door(r, o, u, v, wall_yaw)`: a house door where the opening leads to a room (its leaves sub-models of the
/// segment's); a warning where it names nothing in the layout.
fn door(r: &mut Run<'_>, o: &Opening, (u, v): (f64, f64), wall_yaw: f64) -> Result<()> {
    match r.names.kind(&o.to) {
        Kind::Room => {
            let m = r.seg(u);
            let n = if o.width > r.d.door_single { 2 } else { 1 };
            let leaves = (0..n)
                .map(|_| {
                    r.sink
                        .w
                        .model(LEAF, m.clone(), Stream::Atomic, Vec::new(), Vec::new(), None)
                })
                .collect::<std::result::Result<Vec<Ref>, _>>()?;
            let g = Frame::new(r.f.cx, r.f.cy, r.ch.z, r.f.a);
            let meta = r.meta.of(role::DOOR)?;
            let d = r.d;
            r.given(meta, |r| {
                wall::door(
                    &mut r.sink,
                    &d.house,
                    &g,
                    (u, v),
                    o.width,
                    wall_yaw,
                    (&m, &r.ch.rec.name),
                    &leaves,
                )
            })
        }
        Kind::Unknown => {
            r.warnings.push(format!(
                "{}: the opening to {:?} names nothing in the layout; built as a plain opening",
                r.ch.rec.name, o.to
            ));
            Ok(())
        }
        _ => Ok(()),
    }
}

/// `_skirting(r)`: skirting on both side walls between their openings (clear of door casings), and across each end
/// wall.
pub fn skirting(r: &mut Run<'_>) -> Result<()> {
    let d = r.d;
    let meta = r.meta.of(role::SKIRTING)?;
    let half = r.ch.w / 2.0;
    for (side, sgn) in SIDES {
        let (v_lo, v_hi) = if sgn > 0.0 {
            (half - d.skirting_d, half)
        } else {
            (-half, -half + d.skirting_d)
        };
        let (lo, hi) = r.ch.span(true, d);
        let mut ops: Vec<Opening> = r.ch.side_openings(side).cloned().collect();
        ops.sort_by(|a, b| a.s.total_cmp(&b.s));
        let mut runs = Vec::new();
        let mut start = lo;
        for o in &ops {
            let gap = o.width / 2.0
                + if r.names.kind(&o.to) == Kind::Room {
                    d.casing_w
                } else {
                    0.0
                };
            runs.push((start, o.s - gap));
            start = o.s + gap;
        }
        runs.push((start, hi));
        for (a, b) in runs {
            for (u0, u1, m) in r.pieces(a, b) {
                let look = Look {
                    finish: fin::SKIRTING,
                    flags: flags::DECOR_LOCKED,
                    meta,
                    model: &m,
                };
                let place = Place::at(
                    (u0 + u1) / 2.0,
                    (v_lo + v_hi) / 2.0,
                    r.ch.z,
                    u1 - u0,
                    d.skirting_d,
                    d.skirting_h,
                );
                r.sink.bx(&r.f, place, &look)?;
            }
        }
    }
    for i in 0..2 {
        if r.ch.end[i] == End::Wall {
            end_skirting(r, i, meta)?;
        }
    }
    Ok(())
}

/// `_end_skirting(r, end)`.
fn end_skirting(r: &mut Run<'_>, end: usize, meta: u32) -> Result<()> {
    let d = r.d;
    let u = if end == 0 {
        d.t + d.skirting_d / 2.0
    } else {
        r.ch.l - d.t - d.skirting_d / 2.0
    };
    let edge = r.ch.w / 2.0 - d.skirting_d;
    let runs = match &r.ch.end_opening[end] {
        None => vec![(-edge, edge)],
        Some(o) => {
            let gap = o.width / 2.0
                + if r.names.kind(&o.to) == Kind::Room {
                    d.casing_w
                } else {
                    0.0
                };
            vec![(-edge, -gap), (gap, edge)]
        }
    };
    let m = r.seg(u);
    for (a, b) in runs {
        if b - a > JOIN_TOL {
            let look = Look {
                finish: fin::SKIRTING,
                flags: flags::DECOR_LOCKED,
                meta,
                model: &m,
            };
            r.sink.bx(
                &r.f,
                Place::at(u, (a + b) / 2.0, r.ch.z, d.skirting_d, b - a, d.skirting_h),
                &look,
            )?;
        }
    }
    Ok(())
}

/// `_ceiling(r)`: the lining and the roof slab; under the lining the glow line with its lights, the ceiling services,
/// the tray and the pipes.
pub fn ceiling(r: &mut Run<'_>) -> Result<()> {
    let d = r.d;
    let (half, zc) = (r.ch.w / 2.0, r.ch.z + r.ch.h);
    let lining = (fin::CEILING, r.meta.of(role::LINING)?, flags::STRUCT);
    layer(r, (-half, half), (zc, zc + d.lining_t), lining, true)?;
    let roof = (fin::SLAB, r.meta.of(role::ROOF)?, flags::STRUCT);
    layer(
        r,
        (-half - d.t, half + d.t),
        (zc + d.lining_t, zc + d.lining_t + d.roof_t),
        roof,
        false,
    )?;
    let (lo, hi) = r.ch.span(true, d);
    let glow = r.meta.of(role::GLOW)?;
    for (u0, u1, m) in r.pieces(lo, hi) {
        r.given(glow, |r| {
            glow_line(
                &mut r.sink,
                &d.house,
                &r.f,
                (u0, 0.0, u1, 0.0),
                zc,
                (&m, &r.ch.rec.name),
                (LIGHT_KIND, d.light_every),
            )
        })?;
    }
    let pipe_zone = PIPE_RUNS
        .iter()
        .map(|(inset, rad, _)| inset + rad)
        .fold(f64::MIN, f64::max);
    let vs = (half - pipe_zone) / 2.0;
    let services = r.meta.of(role::SERVICES)?;
    for (u0, u1, m) in r.pieces(lo, hi) {
        let rect = (u0, vs - d.ceiling_clear, u1, vs + d.ceiling_clear);
        r.given(services, |r| {
            ceiling_services(
                &mut r.sink,
                &d.house,
                &r.f,
                rect,
                zc,
                (&m, &r.ch.rec.name),
                d.light_every,
            )
        })?;
    }
    let vt = -half + TRAY_INSET;
    for (u0, u1, m) in r.pieces(lo, hi) {
        cable_tray(
            &mut r.sink,
            d,
            &r.f,
            (u0, vt, u1, vt),
            (zc - TRAY_DROP, zc),
            (&m, r.meta.tray),
        )?;
    }
    let pipe = r.meta.of(role::PIPE)?;
    for (inset, rad, hood) in PIPE_RUNS {
        let vp = half - inset;
        let finish = if hood { fin::HOOD } else { fin::STEEL };
        for (u0, u1, m) in r.pieces(lo, hi) {
            pipe_run(
                &mut r.sink,
                d,
                &r.f,
                (u0, vp, u1, vp),
                (zc - PIPE_DROP, rad, zc),
                finish,
                (&m, pipe),
            )?;
        }
    }
    Ok(())
}
