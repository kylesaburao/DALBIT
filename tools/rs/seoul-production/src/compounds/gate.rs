//! The gate (`_gate`, `seoul_production_compounds.py:664-695`): its leaf model, emitted closed at its absolute yaw
//! (stiles, rails, bars, knuckles and latch), and its Gates row (carrier the latch-side stile, opening outward by the
//! open yaw relative to closed).

use geom::Vec3;
use seoul_core::rows::{GateSpec, Ref, Shape, Stream};

use crate::compounds::detail::{
    FENCE_BAR_PITCH, GATE_CLEARANCE, GATE_FOOT_CLEAR, GATE_KNUCKLE, GATE_KNUCKLE_AT, GATE_LATCH, GATE_SOUND,
    GATE_STILE_W, Mat, QUARTER, part, sub,
};
use crate::compounds::fence::bars;
use crate::compounds::plan::Turn;
use crate::compounds::table::CompoundParts;
use crate::compounds::writer::{Local, Look, Writer};
use crate::error::{ProductionError, Result};

/// A turn, degrees (`_open_yaw`'s 360).
const TURN: f64 = 360.0;
/// Half a turn (`_open_yaw`'s 180).
const HALF_TURN: f64 = 180.0;

/// `_open_yaw`: the open yaw relative to closed, in (-180, 180].
#[must_use]
pub fn open_yaw(closed: f64, open: f64) -> f64 {
    let d = geom::pymath::py_mod(open - closed, TURN);
    if d > HALF_TURN { d - TURN } else { d }
}

/// The leaf model under `parent` and its Gates row; returns the leaf model.
pub fn gate(w: &mut Writer, c: &CompoundParts, parent: &Ref) -> Result<Ref> {
    let g = &c.gate;
    let leaf = w.model(sub::GATE, parent.clone(), Stream::Default)?;
    let frame = Turn::new(g.hinge.x, g.hinge.y, g.closed_yaw);
    let t = c
        .fences
        .first()
        .ok_or_else(|| ProductionError::Name(format!("compound {}: no fence panel", c.index)))?
        .w;
    let (s_lo, s_hi) = (GATE_CLEARANCE, GATE_CLEARANCE + g.width);
    let (z0, z1) = (g.hinge.z + GATE_FOOT_CLEAR, g.hinge.z + g.height);
    let zc = (z0 + z1) / 2.0;
    let stile = Vec3::new(GATE_STILE_W, t, z1 - z0);
    let at = Local::at(frame, s_lo + GATE_STILE_W / 2.0, 0.0, zc);
    w.local(
        Look::detail(&g.id, part::STILE, Mat::Fence, false),
        &leaf,
        Shape::Box,
        at,
        stile,
    )?;
    let at = Local::at(frame, s_hi - GATE_STILE_W / 2.0, 0.0, zc);
    let carrier = w.local(Look::of(&g.id, Mat::Fence), &leaf, Shape::Box, at, stile)?;
    let inner = (s_lo + GATE_STILE_W, s_hi - GATE_STILE_W);
    for z in [z0 + GATE_STILE_W / 2.0, zc, z1 - GATE_STILE_W / 2.0] {
        let at = Local::at(frame, (inner.0 + inner.1) / 2.0, 0.0, z);
        let rail = Vec3::new(inner.1 - inner.0, t, GATE_STILE_W);
        w.local(
            Look::detail(&g.id, part::RAIL, Mat::Fence, false),
            &leaf,
            Shape::Box,
            at,
            rail,
        )?;
    }
    let posts = [inner.0 - GATE_STILE_W / 2.0, inner.1 + GATE_STILE_W / 2.0];
    let zs = (z0 + GATE_STILE_W, z1 - GATE_STILE_W);
    bars(w, &g.id, frame, &posts, zs, GATE_STILE_W, &leaf, FENCE_BAR_PITCH, 0.0)?;
    let [knuckle_d, knuckle_h] = GATE_KNUCKLE;
    for share in GATE_KNUCKLE_AT {
        let at = Local::at(frame, s_lo + knuckle_d / 2.0, 0.0, z0 + (z1 - z0) * share).pitched(QUARTER);
        let look = Look::detail(&g.id, part::KNUCKLE, Mat::Steel, true);
        w.local(look, &leaf, Shape::Cyl, at, Vec3::new(knuckle_h, knuckle_d, knuckle_d))?;
    }
    let [along, across, up] = GATE_LATCH;
    let at = Local::at(frame, s_hi - GATE_STILE_W / 2.0, 0.0, zc);
    let latch = Vec3::new(along, t + 2.0 * across, up);
    w.local(
        Look::detail(&g.id, part::LATCH, Mat::Steel, true),
        &leaf,
        Shape::Box,
        at,
        latch,
    )?;
    let centre = frame.to_plan(GATE_CLEARANCE + g.width / 2.0, 0.0);
    w.gate(&GateSpec {
        model: leaf.clone(),
        hinge: g.hinge,
        width: g.width,
        centre,
        open_yaw: open_yaw(g.closed_yaw, g.open_yaw),
        carrier: Ref::Local(carrier),
        sound: GATE_SOUND,
    })?;
    Ok(leaf)
}
