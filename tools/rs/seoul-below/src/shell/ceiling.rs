//! `seoul_below_kit.glow_line`, `ceiling_services` (with `_grid` and `_service`) and `interior_zone`
//! (`seoul_below_kit.py:480` to 555 and 742 to 752), as the lobby shell calls them.

use geom::pymath::py_divmod;
use seoul_core::rows::names::LIGHT_KIT;
use seoul_core::rows::{LightSpec, Ref};

use crate::error::Result;
use crate::house::House;
use crate::names::kit::{DETECTOR, DIFFUSER, INTERIOR_ENTRY, LIGHT_FACE_DOWN, SERVICE_ORDER, SPEAKER, SPRINKLER};
use crate::names::{fin, flags, part, role};
use crate::shell::frame::{Frame, Ids, Look, Place, Sink};

/// A glow line or a rect in a frame: (u0, v0, u1, v1).
pub type Line = (f64, f64, f64, f64);

/// `glow_line(w, f, u0, v0, u1, v1, z, *, model, light_kind, every)`: the channel, the strip split every `every`
/// studs, a `kit:<light_kind>` light on each piece shining down.
pub fn glow_line(
    sink: &mut Sink,
    h: &House,
    f: &Frame,
    (u0, v0, u1, v1): Line,
    z: f64,
    (model, placement): (&Ref, &str),
    (light_kind, every): (&str, f64),
) -> Result<()> {
    let ids = sink.ids(role::GLOWLINE, placement)?;
    let (len, a, _) = Frame::run(u0, v0, u1, v1);
    let (ring, dh, gw) = (h.downlight_ring, h.downlight_h, h.glow_w);
    let inner = len - 2.0 * ring;
    for k in [-1.0, 1.0] {
        let (pu, pv) = Frame::along(u0, v0, u1, v1, len / 2.0, k * (gw / 2.0 + ring / 2.0));
        let meta = sink.meta(&ids, part::CHANNEL)?;
        let look = Look {
            finish: fin::HOOD,
            flags: flags::TRIM_LOCKED,
            meta,
            model,
        };
        sink.bx(f, Place::at(pu, pv, z - dh, len, ring, dh).turned(a), &look)?;
    }
    for s in [ring / 2.0, len - ring / 2.0] {
        let (pu, pv) = Frame::along(u0, v0, u1, v1, s, 0.0);
        let meta = sink.meta(&ids, part::CHANNEL)?;
        let look = Look {
            finish: fin::HOOD,
            flags: flags::TRIM_LOCKED,
            meta,
            model,
        };
        sink.bx(f, Place::at(pu, pv, z - dh, ring, gw, dh).turned(a), &look)?;
    }
    let n = (inner / every).round_ties_even().max(1.0);
    let seg = inner / n;
    let class = format!("{LIGHT_KIT}{light_kind}");
    let mut i = 0.0;
    while i < n {
        let (pu, pv) = Frame::along(u0, v0, u1, v1, ring + (i + 0.5) * seg, 0.0);
        let meta = sink.meta(&ids, part::GLOW)?;
        let look = Look {
            finish: fin::GLOW,
            flags: flags::LIT,
            meta,
            model,
        };
        let strip = sink.bx(
            f,
            Place::at(pu, pv, z - h.diffuser_t, seg, gw, h.diffuser_t).turned(a),
            &look,
        )?;
        sink.w.light(
            Ref::Local(strip),
            &LightSpec {
                class: &class,
                face: LIGHT_FACE_DOWN,
                range: 0.0,
                angle: 0.0,
                brightness: 0.0,
                colour: "",
                shadows: false,
                enabled: true,
            },
        )?;
        i += 1.0;
    }
    Ok(())
}

/// `_grid(a0, a1, pitch, clear)`.
#[must_use]
pub fn grid(a0: f64, a1: f64, pitch: f64, clear: f64) -> Vec<f64> {
    let span = a1 - a0 - 2.0 * clear;
    if span < 0.0 {
        return Vec::new();
    }
    let n = py_divmod(span, pitch).0 + 1.0;
    let first = (a0 + a1) / 2.0 - (n - 1.0) * pitch / 2.0;
    let mut out = Vec::new();
    let mut i = 0.0;
    while i < n {
        out.push(first + i * pitch);
        i += 1.0;
    }
    out
}

/// `ceiling_services(w, f, u0, v0, u1, v1, z, *, model, spacing)` with no glow lines to keep clear of.
pub fn ceiling_services(
    sink: &mut Sink,
    h: &House,
    f: &Frame,
    (u0, v0, u1, v1): Line,
    z: f64,
    (model, placement): (&Ref, &str),
    spacing: f64,
) -> Result<()> {
    let ids = sink.ids(role::SERVICE, placement)?;
    let clear = h.hwa_ceiling_clear;
    let vs = grid(v0, v1, spacing, clear);
    let mut i = 0;
    for pu in grid(u0, u1, spacing, clear) {
        for &pv in &vs {
            let kind = SERVICE_ORDER[i % SERVICE_ORDER.len()];
            service(sink, h, f, (pu, pv), z, kind, model, &ids)?;
            i += 1;
        }
    }
    Ok(())
}

/// One layer of a service: its side, finish, whether it is round, and its depth in SERVICE_T.
type Layer = (f64, &'static str, bool, f64);

/// `_service(w, f, u, v, z, kind, model, ids)`.
#[allow(clippy::too_many_arguments)]
fn service(
    sink: &mut Sink,
    h: &House,
    f: &Frame,
    (u, v): (f64, f64),
    z: f64,
    kind: &str,
    model: &Ref,
    ids: &Ids,
) -> Result<()> {
    let (t, gs, rim, r) = (h.service_t, h.service_grille, h.service_rim, h.service_r);
    let layers: Vec<Layer> = match kind {
        SPRINKLER => vec![(2.0 * r, fin::TRIM, true, 1.0), (r, fin::TRIM, true, 1.0)],
        DETECTOR => vec![(2.0 * r, fin::HOOD, true, 2.0)],
        SPEAKER => vec![(gs, fin::HOOD, false, 1.0), (gs - 2.0 * rim, fin::GRATE, true, 1.0)],
        DIFFUSER => vec![
            (gs, fin::HOOD, false, 1.0),
            (gs - 2.0 * rim, fin::GRATE, false, 1.0),
            (gs / 2.0, fin::GRATE, false, 1.0),
        ],
        _ => Vec::new(),
    };
    let mut top = z;
    for (side, finish, round, deep_t) in layers {
        let deep = t * deep_t;
        let meta = sink.meta(ids, kind)?;
        let look = Look {
            finish,
            flags: flags::STRUCT,
            meta,
            model,
        };
        if round {
            sink.vcyl(f, (u, v), (top - deep, top), side, &look)?;
        } else {
            sink.bx(f, Place::at(u, v, top - deep, side, side, deep), &look)?;
        }
        top -= deep;
    }
    Ok(())
}

/// `interior_zone(w, f, u0, v0, u1, v1, z0, z1, *, model)`.
pub fn interior_zone(
    sink: &mut Sink,
    f: &Frame,
    (u0, v0, u1, v1): Line,
    (z0, z1): (f64, f64),
    (model, placement): (&Ref, &str),
) -> Result<()> {
    let ids = sink.ids(role::ZONE, placement)?;
    let meta = sink.meta(&ids, part::INTERIOR)?;
    let look = Look {
        finish: fin::GLASS,
        flags: flags::TRIM_LOCKED,
        meta,
        model,
    };
    let place = Place::at(
        (u0 + u1) / 2.0,
        (v0 + v1) / 2.0,
        z0,
        (u1 - u0).abs(),
        (v1 - v0).abs(),
        z1 - z0,
    );
    let p = sink.bx(f, place, &look)?;
    sink.w.interior(Ref::Local(p), INTERIOR_ENTRY)?;
    Ok(())
}
