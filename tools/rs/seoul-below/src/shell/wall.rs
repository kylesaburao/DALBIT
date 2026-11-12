//! `seoul_below_kit.wall`, `door` and `_leaf` (`seoul_below_kit.py:339` to 477), as the lobby shell calls them.

use geom::Vec3;
use geom::pymath::py_divmod;
use seoul_core::rows::names::FINISH_TONE_SEP;
use seoul_core::rows::{GateSpec, Ref};

use crate::error::{Result, rule};
use crate::house::House;
use crate::names::kit::DOOR_SOUND;
use crate::names::{fin, flags, part, role};
use crate::shell::frame::{Frame, Ids, Look, Place, Sink};

/// `wall`'s opening: (s from the start to its centre, width, height, sill), heights over the wall's foot.
#[derive(Clone, Copy, Debug)]
pub struct Opening {
    /// s.
    pub s: f64,
    /// The width.
    pub width: f64,
    /// The height.
    pub height: f64,
    /// The sill.
    pub sill: f64,
}

/// A wall run in its frame: from (u0, v0) to (u1, v1), z0 to z0 + h, t thick.
#[derive(Clone, Copy, Debug)]
pub struct Run {
    /// The start.
    pub a: (f64, f64),
    /// The end.
    pub b: (f64, f64),
    /// The foot.
    pub z0: f64,
    /// The height.
    pub h: f64,
    /// The thickness.
    pub t: f64,
}

/// `_cut(intervals, a, b)`.
#[must_use]
pub fn cut(intervals: &[(f64, f64)], a: f64, b: f64) -> Vec<(f64, f64)> {
    let mut out = Vec::new();
    for &(x0, x1) in intervals {
        if b <= x0 || a >= x1 {
            out.push((x0, x1));
            continue;
        }
        if a > x0 {
            out.push((x0, a));
        }
        if b < x1 {
            out.push((b, x1));
        }
    }
    out
}

/// `toned(finish, step)`.
#[must_use]
pub fn toned(finish: &str, step: i64) -> String {
    format!("{finish}{FINISH_TONE_SEP}{step}")
}

/// Adds `z` to a sorted set of heights unless it is there (a Python set of floats).
fn add(zs: &mut Vec<f64>, z: f64) {
    if !zs.contains(&z) {
        zs.push(z);
    }
}

/// `wall(w, f, u0, v0, u1, v1, z0, h, t, *, finish, model, openings, meta=0, bands=True, face)`: board-formed courses
/// (`bands`) counted from `face.0` to `face.1`, round the openings. Returns nothing; the parts go to the sink.
#[allow(clippy::too_many_arguments)]
pub fn wall(
    sink: &mut Sink,
    h_: &House,
    f: &Frame,
    run: Run,
    finish: &str,
    (model, placement): (&Ref, &str),
    openings: &[Opening],
    face: (f64, f64),
) -> Result<()> {
    let ids = sink.ids(role::WALL, placement)?;
    let (lo, hi) = face;
    let h = run.h;
    let (len, a, _) = Frame::run(run.a.0, run.a.1, run.b.0, run.b.1);
    let cuts: Vec<(f64, f64, f64, f64)> = openings
        .iter()
        .map(|o| (o.s - o.width / 2.0, o.s + o.width / 2.0, o.sill, o.height))
        .collect();
    let mut zs = vec![0.0, h];
    for z in [lo, hi] {
        if 0.0 < z && z < h {
            add(&mut zs, z);
        }
    }
    let mut k = 1.0;
    while lo + k * h_.band < hi - h_.joint {
        let z = lo + k * h_.band;
        if 0.0 < z && z < h {
            add(&mut zs, z);
        }
        k += 1.0;
    }
    for c in &cuts {
        for z in [c.2, c.3] {
            if 0.0 < z && z < h {
                add(&mut zs, z);
            }
        }
    }
    zs.sort_by(f64::total_cmp);
    let tone = h_.tone.trunc();
    for pair in zs.windows(2) {
        let (za, zb) = (pair[0], pair[1]);
        let mid = (za + zb) / 2.0;
        let mut spans = vec![(0.0, len)];
        for c in &cuts {
            if c.2 < mid && mid < c.3 {
                spans = cut(&spans, c.0, c.1);
            }
        }
        let mut fin = finish.to_owned();
        if lo < mid && mid < hi {
            let course = py_divmod(mid - lo, h_.band).0;
            let step = if py_divmod(course, 2.0).1 == 0.0 { tone } else { -tone };
            fin = toned(finish, as_step(step)?);
        }
        for (sa, sb) in spans {
            if sb - sa <= h_.joint / 2.0 {
                continue;
            }
            let meta = sink.meta(&ids, part::BAND)?;
            let (cu, cv) = Frame::along(run.a.0, run.a.1, run.b.0, run.b.1, (sa + sb) / 2.0, 0.0);
            let look = Look {
                finish: &fin,
                flags: flags::STRUCT,
                meta,
                model,
            };
            sink.bx(
                f,
                Place::at(cu, cv, run.z0 + za, sb - sa, run.t, zb - za).turned(a),
                &look,
            )?;
        }
    }
    Ok(())
}

/// A tone step as the integer the finish key spells (`int(H["TONE"])`).
fn as_step(step: f64) -> Result<i64> {
    let s = format!("{step:.0}");
    s.parse()
        .map_err(|_| rule(format!("the tone step {step} isn't an integer")))
}

/// `door(w, f, u, v, 0, width, wall_yaw, *, model, double, swing=True)`: one leaf per model in `leaves` (each a
/// swing leaf with its gate).
#[allow(clippy::too_many_arguments)]
pub fn door(
    sink: &mut Sink,
    h: &House,
    f: &Frame,
    (u, v): (f64, f64),
    width: f64,
    wall_yaw: f64,
    (model, placement): (&Ref, &str),
    leaves: &[Ref],
) -> Result<()> {
    let ids = sink.ids(role::DOOR, placement)?;
    let t = h.wall_t;
    let g = f.sub(u, v, wall_yaw, 0.0);
    let (cw, ft) = (h.casing_w, h.finish_t);
    let (half, clear) = (width / 2.0, width - 2.0 * cw);
    let top = h.door_opening_h;
    let jamb = sink.meta(&ids, part::JAMB)?;
    for k in [-1.0, 1.0] {
        let look = Look {
            finish: fin::STEEL,
            flags: flags::STRUCT,
            meta: jamb,
            model,
        };
        sink.bx(&g, Place::at(k * (half - cw / 2.0), 0.0, -ft, cw, t, top + ft), &look)?;
    }
    let meta = sink.meta(&ids, part::HEAD)?;
    let look = Look {
        finish: fin::STEEL,
        flags: flags::STRUCT,
        meta,
        model,
    };
    sink.bx(&g, Place::at(0.0, 0.0, h.door_h, clear, t, top - h.door_h), &look)?;
    let meta = sink.meta(&ids, part::THRESHOLD)?;
    sink.bx(
        &g,
        Place::at(0.0, 0.0, -ft, clear, t, ft),
        &Look {
            finish: fin::TRIM,
            meta,
            ..look
        },
    )?;
    let cd = h.casing_d;
    let casing = sink.meta(&ids, part::CASING)?;
    let look = Look {
        finish: fin::TRIM,
        flags: flags::DECOR_LOCKED,
        meta: casing,
        model,
    };
    for side in [-1.0, 1.0] {
        let n = side * (t / 2.0 + cd / 2.0);
        for k in [-1.0, 1.0] {
            sink.bx(&g, Place::at(k * (half + cw / 2.0), n, 0.0, cw, cd, top), &look)?;
        }
        sink.bx(&g, Place::at(0.0, n, top, width + 2.0 * cw, cd, cw), &look)?;
    }
    let lw = clear / count_f64(leaves.len());
    for (i, lm) in leaves.iter().enumerate() {
        let (hinge, out) = if i == 0 {
            (-clear / 2.0, 1.0)
        } else {
            (clear / 2.0, -1.0)
        };
        leaf(sink, h, &g, &ids, lm, (hinge, out, lw))?;
    }
    Ok(())
}

/// A small count as f64.
fn count_f64(n: usize) -> f64 {
    u32::try_from(n).map_or(f64::NAN, f64::from)
}

/// `_leaf(w, g, model, ids, hinge, out, lw, swing=True)`.
fn leaf(sink: &mut Sink, h: &House, g: &Frame, ids: &Ids, lm: &Ref, (hinge, out, lw): (f64, f64, f64)) -> Result<()> {
    let (lt, gap) = (h.door_leaf_t, h.seam_w);
    let mid = hinge + out * lw / 2.0;
    let meta = sink.meta(ids, part::LEAF)?;
    let look = Look {
        finish: fin::HOOD,
        flags: flags::STRUCT,
        meta,
        model: lm,
    };
    let carrier = sink.bx(g, Place::at(mid, 0.0, gap, lw, lt, h.door_h - gap), &look)?;
    let (ht, kick) = (h.hardware_t, h.kick_plate_door);
    let latch = hinge + out * (lw - h.door_pull_in);
    let pz = h.avatar_h / 2.0;
    let (pl, pr, ps) = (h.door_pull_l, h.door_pull_r, h.door_pull_set);
    for side in [-1.0, 1.0] {
        let face = side * lt / 2.0;
        let meta = sink.meta(ids, part::KICK)?;
        let look = Look {
            finish: fin::TRIM,
            flags: flags::DECOR_LOCKED,
            meta,
            model: lm,
        };
        sink.bx(
            g,
            Place::at(mid, face + side * ht / 2.0, gap, lw - 2.0 * h.seam_w, ht, kick),
            &look,
        )?;
        let bar = face + side * (ps + pr);
        let meta = sink.meta(ids, part::PULL)?;
        sink.vcyl(
            g,
            (latch, bar),
            (pz - pl / 2.0, pz + pl / 2.0),
            2.0 * pr,
            &Look { meta, ..look.clone() },
        )?;
        for k in [-1.0, 1.0] {
            let sz = pz + k * (pl / 2.0 - h.door_pull_in / 2.0);
            let so = face + side * ps / 2.0;
            let meta = sink.meta(ids, part::STANDOFF)?;
            let place = Place::at(latch, so, sz - pr, ps, 2.0 * pr, 2.0 * pr).turned(QUARTER_TURN);
            sink.cyl(g, place, &Look { meta, ..look.clone() })?;
        }
    }
    let (hx, hy) = g.pt(hinge, 0.0);
    sink.w.gate(&GateSpec {
        model: lm.clone(),
        hinge: Vec3::new(hx, hy, g.z),
        width: lw,
        centre: g.pt(mid, 0.0),
        open_yaw: QUARTER_TURN * out,
        carrier: Ref::Local(carrier),
        sound: DOOR_SOUND,
    })?;
    Ok(())
}

/// A quarter turn: a standoff's yaw and a leaf's open swing.
const QUARTER_TURN: f64 = 90.0;
