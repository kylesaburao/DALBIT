//! The kit's helpers the corridor calls that the lobby shell doesn't: `drain_channel`, `cable_tray`, `pipe_run` with
//! `_hangers`, and `sign` in its plate style (`seoul_below_kit.py:561` to 670), each called with the corridor's one
//! Meta row for its role, so every part takes that row.

use geom::pymath::py_divmod;
use seoul_core::rows::Ref;

use crate::error::Result;
use crate::names::{fin, flags};
use crate::passage::dims::Dims;
use crate::passage::values::{fin as cfin, kit as kv};
use crate::shell::frame::{Frame, Look, Place, Sink};

/// A run in a frame: from (u0, v0) to (u1, v1).
pub type Line = (f64, f64, f64, f64);

/// A part's model and Meta row.
pub type To<'a> = (&'a Ref, u32);

/// A count from Python's `int(x // y)`.
fn floor_div(x: f64, y: f64) -> f64 {
    py_divmod(x, y).0
}

/// A box along a run: centred `along` it and `o` to its left, from z0, its long side `su` turned with the run.
#[allow(clippy::too_many_arguments)]
fn along_box(
    sink: &mut Sink,
    f: &Frame,
    l: Line,
    (s, o): (f64, f64),
    z0: f64,
    size: (f64, f64, f64),
    look: &Look<'_>,
) -> Result<u32> {
    let (_, a, _) = Frame::run(l.0, l.1, l.2, l.3);
    let (pu, pv) = Frame::along(l.0, l.1, l.2, l.3, s, o);
    sink.bx(f, Place::at(pu, pv, z0, size.0, size.1, size.2).turned(a), look)
}

/// `drain_channel(w, f, u0, v0, u1, v1, z, width, *, model, meta)`: a grated trench in the floor finish.
pub fn drain_channel(
    sink: &mut Sink,
    d: &Dims,
    f: &Frame,
    l: Line,
    z: f64,
    width: f64,
    (model, meta): To<'_>,
) -> Result<()> {
    let (len, _, _) = Frame::run(l.0, l.1, l.2, l.3);
    let (ft, e) = (d.finish_t, d.brass_line);
    let bed = d.joint / 2.0;
    let solid = Look {
        finish: fin::STEEL,
        flags: flags::STRUCT,
        meta,
        model,
    };
    for k in [-1.0, 1.0] {
        along_box(
            sink,
            f,
            l,
            (len / 2.0, k * (width / 2.0 - e / 2.0)),
            z - ft,
            (len, e, ft),
            &solid,
        )?;
    }
    let inner = width - 2.0 * e;
    let black = Look {
        finish: cfin::BLACK,
        ..solid.clone()
    };
    along_box(sink, f, l, (len / 2.0, 0.0), z - ft, (len, inner, bed), &black)?;
    let bars = floor_div(inner, d.grate_pitch).max(1.0);
    let bh = ft - d.grate_drop - bed;
    let grate = Look {
        finish: fin::GRATE,
        flags: flags::DECOR_LOCKED,
        meta,
        model,
    };
    let mut i = 0.0;
    while i < bars {
        let o = -inner / 2.0 + (i + 0.5) * inner / bars;
        along_box(sink, f, l, (len / 2.0, o), z - ft + bed, (len, d.grate_bar, bh), &grate)?;
        i += 1.0;
    }
    Ok(())
}

/// `_hangers(w, f, ids, model, u0, v0, u1, v1, ztop, ceiling, o)`: steel rods from ztop up to the ceiling about
/// `HANG_STEP` apart along the run, o to its left.
fn hangers(
    sink: &mut Sink,
    d: &Dims,
    f: &Frame,
    l: Line,
    (ztop, ceiling): (f64, f64),
    o: f64,
    look: &Look<'_>,
) -> Result<()> {
    if ceiling <= ztop {
        return Ok(());
    }
    let (len, _, _) = Frame::run(l.0, l.1, l.2, l.3);
    let n = floor_div(len, d.tile / kv::HALF).max(1.0);
    let mut i = 0.0;
    while i < n {
        let (pu, pv) = Frame::along(l.0, l.1, l.2, l.3, (i + 0.5) * len / n, o);
        sink.vcyl(f, (pu, pv), (ztop, ceiling), d.hanger, look)?;
        i += 1.0;
    }
    Ok(())
}

/// `cable_tray(w, f, u0, v0, u1, v1, z, *, model, ceiling, meta)`: a steel ladder tray, its underside at z, with its
/// rails, hangers, rungs and cable bundle.
pub fn cable_tray(
    sink: &mut Sink,
    d: &Dims,
    f: &Frame,
    l: Line,
    (z, ceiling): (f64, f64),
    (model, meta): To<'_>,
) -> Result<()> {
    let (len, _, _) = Frame::run(l.0, l.1, l.2, l.3);
    let (tw, rh, rt) = (d.tray_w, d.brass_line, d.bracket_t);
    let steel = Look {
        finish: fin::STEEL,
        flags: flags::DECOR_LOCKED,
        meta,
        model,
    };
    for k in [-1.0, 1.0] {
        let o = k * (tw / 2.0 - rt / 2.0);
        along_box(sink, f, l, (len / 2.0, o), z, (len, rt, rh), &steel)?;
        hangers(sink, d, f, l, (z + rh, ceiling), o, &steel)?;
    }
    let n = (floor_div(len, d.house.band) + 1.0).max(2.0);
    let mut i = 0.0;
    while i < n {
        let s = rt / 2.0 + i * (len - rt) / (n - 1.0);
        along_box(sink, f, l, (s, 0.0), z, (rt, tw - 2.0 * rt, rt), &steel)?;
        i += 1.0;
    }
    let cables = Look {
        finish: cfin::BLACK,
        ..steel.clone()
    };
    let cable_h = rh * kv::CABLE_NUM / kv::CABLE_DEN;
    along_box(
        sink,
        f,
        l,
        (len / 2.0, 0.0),
        z + rt,
        (len - 2.0 * rt, tw - 4.0 * rt, cable_h),
        &cables,
    )?;
    Ok(())
}

/// `pipe_run(w, f, u0, v0, u1, v1, z, r, *, model, finish, ceiling, meta)`: a pipe of radius r, its axis at z, a
/// flanged joint every `PIPE_JOINT`, and hangers to the ceiling.
#[allow(clippy::too_many_arguments)]
pub fn pipe_run(
    sink: &mut Sink,
    d: &Dims,
    f: &Frame,
    l: Line,
    (z, r, ceiling): (f64, f64, f64),
    finish: &str,
    (model, meta): To<'_>,
) -> Result<()> {
    let (len, a, (mu, mv)) = Frame::run(l.0, l.1, l.2, l.3);
    let look = Look {
        finish,
        flags: flags::DECOR_LOCKED,
        meta,
        model,
    };
    sink.cyl(f, Place::at(mu, mv, z - r, len, 2.0 * r, 2.0 * r).turned(a), &look)?;
    let (cr, cl) = (r + d.recess, d.brass_line);
    let n = floor_div(len, d.tile / kv::HALF);
    let flange = Look {
        finish: fin::GRATE,
        ..look.clone()
    };
    let mut i = 1.0;
    while i <= n {
        let s = i * len / (n + 1.0);
        let (pu, pv) = Frame::along(l.0, l.1, l.2, l.3, s, 0.0);
        sink.cyl(f, Place::at(pu, pv, z - cr, cl, 2.0 * cr, 2.0 * cr).turned(a), &flange)?;
        i += 1.0;
    }
    let steel = Look {
        finish: fin::STEEL,
        ..look
    };
    hangers(sink, d, f, l, (z + r, ceiling), 0.0, &steel)
}

/// `sign(w, f, u, v, z, face_yaw, ko, en, *, model, off, meta)` in the plate style: two brass plates, Korean over
/// English, their pair centred at z, standing `off` out from the face at (u, v) facing `face_yaw`.
#[allow(clippy::too_many_arguments)]
pub fn sign(
    sink: &mut Sink,
    d: &Dims,
    f: &Frame,
    (u, v, z): (f64, f64, f64),
    face_yaw: f64,
    (ko, en): (&str, &str),
    off: f64,
    (model, meta): To<'_>,
) -> Result<()> {
    let (pw, ph, pt) = (d.sign_w, d.sign_ph, d.sign_t);
    let g = f.sub(u, v, face_yaw - kv::FACE_TURN, 0.0);
    let look = Look {
        finish: cfin::SIGN_PLATE,
        flags: flags::TRIM_LOCKED,
        meta,
        model,
    };
    for (k, line) in [(0.0, ko), (-1.0, en)] {
        let p = sink.bx(&g, Place::at(0.0, off + pt / 2.0, z + k * ph, pw, pt, ph), &look)?;
        sink.w.sign(
            Ref::Local(p),
            kv::FACE_FRONT,
            line,
            &d.sign_font,
            cfin::SIGN_TEXT,
            kv::STYLE_PLATE,
        )?;
    }
    Ok(())
}
