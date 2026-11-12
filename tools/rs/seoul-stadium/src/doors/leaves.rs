//! The doors of a closure opening (brief 64 item 30.1, intent 11 of `docs/builders/b5-rust-seoul.md`): two sliding
//! pairs parked open in two stacks, one each side or both toward the gallery (`spec::ExitPark`), each leaf a
//! `DoorLeaf` child model of the opening's model, and a head track over each stack (Q3: none across the opening yet).
//! They are built as the doored exits' `_doors` and `_leaf` are (`seoul_stadium_entrances.py:409`, `:510`, `:521`),
//! the threshold apart: the joint's runs whole under them.
//!
//! A leaf (`crate::names::doors`): stream Atomic, tagged `TAG`, attributes Entrance (the record's key), Side (the
//! side it closes on, -1 or 1), Track (1 the outer, 2 the inner) and two CFrames, its world pivot set to the open one:
//! - OpenPivot: the leaf's box centre in its stack's frame (r as parked, t 0, z halfway from LEAF_SWEEP to the door
//!   head, yaw the stack's axis plus a quarter turn);
//! - ClosedPivot (Q3, B): straight across the opening on the leaf's own track plane, its radius projected on the
//!   opening's axis (r cos of its stack's turn off it). Per side, the inner track's leaf closes at the centre,
//!   spanning s * [0, lw], and the two centre leaves meet on the axis. The outer track's leaf spans
//!   s * [h + LEAF_LAP - lw, h + LEAF_LAP]: it laps the centre leaf by LEAF_LAP and runs LEAF_LAP behind the frame
//!   post (lw = clear / 4 + LEAF_LAP, h = clear / 2).

use geom::pymath::{degrees, radians};
use seoul_core::rows::writer::{attr_cframe, attr_number};
use seoul_core::rows::{AttrValue, Ref, Stream};

use super::DoorsError;
use super::closure::{Out, archive};
use super::spec::{
    CLOSURE_GLASS, FIN, GLAZED, LEAF_GAP, LEAF_LAP, LEAF_RAIL, LEAF_STANDOFF, LEAF_STILE, LEAF_SWEEP, LEAF_T,
    LEAVES_PER_SIDE, Opening, PANE_T, QUARTER_TURN, SLAB_TOP, SOLID, TRACK_H, inner_apothem, stack_d,
};
use crate::names::doors::{CLOSED_PIVOT, ENTRANCE, LEAF, OPEN_PIVOT, SIDE, SIDES, TAG, TRACK, TRACK_INNER};

/// One side's parked stack (`Stack`): its axis (archive degrees), its length, and its outer face's distance from the
/// centre along that axis (metres).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Stack {
    /// The axis.
    pub theta: f64,
    /// The length.
    pub length: f64,
    /// The outer face's distance.
    pub outer: f64,
}

/// `_leaf_width`: a leaf's width, its share of the clear plus its lap.
#[must_use]
pub fn leaf_width(op: &Opening) -> f64 {
    // LEAVES_PER_SIDE is 2, so the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let n = LEAVES_PER_SIDE as f64;
    op.clear / (2.0 * n) + LEAF_LAP
}

/// A straight stack whose near outer corner is `t_near` across the axis on the circle of radius `rc`, turned toward
/// side `dir` (`stacks`' body): returns it and its far corner's `t`.
fn stack_from(op: &Opening, rc: f64, t_near: f64, dir: f64) -> (Stack, f64) {
    let t_far = t_near + leaf_width(op);
    let (a_near, a_far) = ((t_near / rc).asin(), (t_far / rc).asin());
    let (mid, half) = (degrees((a_near + a_far) / 2.0), (a_far - a_near) / 2.0);
    let st = Stack {
        theta: op.theta + dir * mid,
        length: 2.0 * rc * half.sin(),
        outer: rc * half.cos(),
    };
    (st, t_far)
}

/// The near corner's `t` of a stack that follows an edge at `t` (the clear's, or the stack before): far enough out
/// that its inner near corner stays outside it (`stacks`' `t_near`).
fn next_start(op: &Opening, rc: f64, t: f64) -> f64 {
    let sd = stack_d();
    t + sd * (t + leaf_width(op) + sd) / rc
}

/// `stacks`: the two parked stacks, each with the side whose leaves it holds. Their outer faces' corners lie on the
/// circle inscribed in the glazing's inner polygon, or the smaller `park`, less LEAF_STANDOFF; each starts far enough
/// out that its inner near corner stays outside the clear width. With a stack each side (`one_side` none): side -1's,
/// then side 1's. With both on side `a`: the near stack holds side -a's leaves and the far stack, starting past it,
/// side a's.
#[must_use]
pub fn stacks(op: &Opening) -> [(Stack, i8); 2] {
    let rc = inner_apothem().min(op.park) - LEAF_STANDOFF;
    let t_near = next_start(op, rc, op.clear / 2.0);
    match op.one_side {
        None => SIDES.map(|side| (stack_from(op, rc, t_near, f64::from(side)).0, side)),
        Some(a) => {
            let (near, t_far) = stack_from(op, rc, t_near, f64::from(a));
            let (far, _) = stack_from(op, rc, next_start(op, rc, t_far), f64::from(a));
            [(near, -a), (far, a)]
        }
    }
}

/// `_leaf`: one glazed sliding leaf, two stiles, two rails and the glass between, t0..t1 on axis theta at radius r.
fn leaf(o: &mut Out<'_>, theta: f64, (t0, t1): (f64, f64), r: f64, z: (f64, f64)) -> Result<(), DoorsError> {
    let rs = (r - LEAF_T / 2.0, r + LEAF_T / 2.0);
    o.box_at(theta, (t0, t0 + LEAF_STILE), rs, z, FIN, SOLID)?;
    o.box_at(theta, (t1 - LEAF_STILE, t1), rs, z, FIN, SOLID)?;
    let ab = (t0 + LEAF_STILE, t1 - LEAF_STILE);
    o.box_at(theta, ab, rs, (z.0, z.0 + LEAF_RAIL), FIN, SOLID)?;
    o.box_at(theta, ab, rs, (z.1 - LEAF_RAIL, z.1), FIN, SOLID)?;
    let pane = (r - PANE_T / 2.0, r + PANE_T / 2.0);
    o.box_at(
        theta,
        ab,
        pane,
        (z.0 + LEAF_RAIL, z.1 - LEAF_RAIL),
        CLOSURE_GLASS,
        GLAZED,
    )?;
    Ok(())
}

/// A CFrame {x, y, z, yaw, 0, 0} at (t, r) on axis theta, `z_m` up, facing across the axis.
fn pivot(o: &Out<'_>, theta: f64, (t, r): (f64, f64), z_m: f64) -> [f64; 6] {
    let m = archive(theta, t, r);
    let p = o.ctx.xy(m.x, m.y);
    [p.x, p.y, o.ctx.z(z_m), o.ctx.yaw(theta + QUARTER_TURN), 0.0, 0.0]
}

/// A leaf's track from its place in its stack (n 0 the outer).
fn track(n: usize) -> Result<u8, DoorsError> {
    u8::try_from(n + 1).map_err(|_| DoorsError::Value(format!("leaf {n} of a stack has no track")))
}

/// `_doors` without the threshold: the leaves of `op` in their stacks (each a `DoorLeaf` model under `opening`) and
/// each stack's head track (in `opening`).
pub fn doors(o: &mut Out<'_>, op: &Opening, opening: &Ref) -> Result<(), DoorsError> {
    let z = (SLAB_TOP + LEAF_SWEEP, op.door_head);
    let (h, lw) = (op.clear / 2.0, leaf_width(op));
    for (st, side) in stacks(op) {
        let half = st.length / 2.0;
        let s = f64::from(side);
        for n in 0..LEAVES_PER_SIDE {
            #[allow(clippy::cast_precision_loss)]
            let r = st.outer - n as f64 * (LEAF_T + LEAF_GAP) - LEAF_T / 2.0;
            let track = track(n)?;
            let open = pivot(o, st.theta, (0.0, r), (z.0 + z.1) / 2.0);
            let t_closed = if track == TRACK_INNER {
                lw / 2.0
            } else {
                h + LEAF_LAP - lw / 2.0
            };
            let r_closed = r * radians(st.theta - op.theta).cos();
            let closed = pivot(o, op.theta, (s * t_closed, r_closed), (z.0 + z.1) / 2.0);
            let attrs: Vec<(String, AttrValue)> = vec![
                (ENTRANCE.to_owned(), AttrValue::Str(op.key.clone())),
                (SIDE.to_owned(), attr_number(s)?),
                (TRACK.to_owned(), attr_number(f64::from(track))?),
                (OPEN_PIVOT.to_owned(), attr_cframe(open)?),
                (CLOSED_PIVOT.to_owned(), attr_cframe(closed)?),
            ];
            let model =
                o.w.model(LEAF, opening.clone(), Stream::Atomic, attrs, vec![TAG.to_owned()], None)?;
            o.w.world_pivot(&model, open)?;
            o.model = model;
            leaf(o, st.theta, (-half, half), r, z)?;
        }
        o.model = opening.clone();
        let sd = stack_d();
        o.box_at(
            st.theta,
            (-half, half),
            (st.outer - sd, st.outer),
            (z.1, z.1 + TRACK_H),
            FIN,
            SOLID,
        )?;
    }
    Ok(())
}
