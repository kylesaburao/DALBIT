//! One plate of a chain at the strip's ends (`seoul_roof_skin._piece`, `_taper`, `_end_xs`, `_far`; decision 12):
//! squared off where it meets the boundary at a slant and finished there with a right wedge, or, past
//! END_MAX_OF_PITCH rib pitches, with a taper of plates each on its own frame.

use seoul_core::consts::RoofDims;

use crate::error::RoofError;
use crate::skin::chain::{CellRays, Spec};
use crate::skin::corner::leg_end;
use crate::skin::laying::{Lay, LayOut};
use crate::skin::part::{plate_box, wedge};
use crate::skin::plate::{Plate, Xz, plate};
use crate::skin::stretch::Ends;
use crate::skin::strip::Strip;

/// Which of a piece's ends lie at the strip's ends, which of those taper, and its plate's lift.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PieceEnds {
    /// At the strip's start and end.
    pub at_ends: [bool; 2],
    /// Tapering there.
    pub tapers: [bool; 2],
    /// The plate's lift along its normal (its tapers' plates take it too).
    pub lift: f64,
}

/// `_end_xs(pl, ends, zs, at)`: each edge's end (0 its entry, 1 its exit) as the plate's x at that edge's z.
#[must_use]
pub fn end_xs(pl: &Plate, ends: &Ends, zs: [f64; 2], at: usize) -> [f64; 2] {
    [pl.plane_x(ends[0][at], zs[0]), pl.plane_x(ends[1][at], zs[1])]
}

/// `_far(xs, at)`: the edge reaching farther out at that end (0 the start, 1 the end).
#[must_use]
pub fn far(xs: [f64; 2], at: usize) -> usize {
    let first = if at == 0 { xs[0] < xs[1] } else { xs[0] > xs[1] };
    usize::from(!first)
}

/// `_piece(...)`: one plate over `ts` on the strip's centre, squared off at a slant end and finished there with a
/// wedge (or a taper), both written to `out`; the plate itself is written after the joints are opened.
#[allow(clippy::too_many_arguments)]
pub fn piece(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    ends: &Ends,
    frame: (Plate, f64),
    ts: (f64, f64),
    at: PieceEnds,
    cell: CellRays,
) -> Result<Spec, RoofError> {
    let (pl, hz) = frame;
    let zs = [pl.side(ends[0][0]) * hz, pl.side(ends[1][0]) * hz];
    let mut x = [pl.plane_x(strip.point(ts.0)?, 0.0), pl.plane_x(strip.point(ts.1)?, 0.0)];
    for (e, xe) in x.iter_mut().enumerate() {
        if !at.at_ends[e] {
            continue;
        }
        let xs = end_xs(&pl, ends, zs, e);
        let k = far(xs, e);
        *xe = xs[1 - k];
        if at.tapers[e] {
            taper(lay, out, strip, (&pl, at.lift), (xs[1 - k], xs[k]), (zs[1 - k], zs[k]))?;
            continue;
        }
        let w = wedge(
            &pl,
            Xz::new(*xe, zs[k]),
            Xz::new(xs[k], zs[k]),
            Xz::new(*xe, zs[1 - k]),
            RoofDims::SHINGLE_T,
            &strip.tag,
            lay.rules.wedge_min(),
        );
        out.parts.extend(w);
    }
    Ok(Spec {
        pl,
        x0: x[0],
        x1: x[1],
        hz,
        cell,
        lift: at.lift,
    })
}

/// `_taper(lay, strip, pl, xs, zs)`: a long end triangle (the right angle at (xs.0, zs.1), the square end's far corner
/// at (xs.0, zs.0), the tip at (xs.1, zs.1)) in plates of at most END_MAX_OF_PITCH rib pitches, each on its own frame:
/// a box along the far edge and a wedge to the boundary, each JOINT_GAP clear of the last and of the shingle it
/// continues; the wedge's leg across stops where the end line crosses it.
pub fn taper(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    plate_lift: (&Plate, f64),
    xs: (f64, f64),
    zs: (f64, f64),
) -> Result<(), RoofError> {
    let (pl, raised) = plate_lift;
    // A plate count: the triangle's length over END_MAX_OF_PITCH rib pitches, a handful.
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let n = ((xs.1 - xs.0).abs() / lay.rules.end_max()).ceil() as u32;
    let lift = lay.rules.mid(strip.lift) + raised;
    let gap = lay.rules.joint_gap().copysign(xs.1 - xs.0);
    let (t, wmin) = (RoofDims::SHINGLE_T, lay.rules.wedge_min());
    let nf = f64::from(n);
    for m in 0..n {
        let mf = f64::from(m);
        let xa = xs.0 + (xs.1 - xs.0) * mf / nf + gap;
        let mut xb = xs.0 + (xs.1 - xs.0) * (mf + 1.0) / nf;
        let za = zs.1 + (zs.0 - zs.1) * (1.0 - mf / nf);
        let zb = zs.1 + (zs.0 - zs.1) * (1.0 - (mf + 1.0) / nf);
        if m + 1 < n {
            xb -= gap;
        }
        let zc = (zs.1 + za) / 2.0;
        let (lo, hi) = if xa < xb { (xa, xb) } else { (xb, xa) };
        let sub = plate(
            lay.shell,
            pl.plan(Xz::new(lo, zc)),
            pl.plan(Xz::new(hi, zc)),
            lift,
            (za - zs.1).abs() / 2.0,
        )?;
        let ca = sub.coords(pl.plan(Xz::new(xa, zs.1)));
        let cb = sub.coords(pl.plan(Xz::new(xb, zb)));
        let cz = sub.coords(pl.plan(Xz::new(xa, zb)));
        let cw = sub.coords(pl.plan(Xz::new(xa, za)));
        if m + 1 < n {
            out.parts.extend(plate_box(
                strip.kind,
                &sub,
                (ca.x, cb.x),
                (ca.z, cz.z),
                (t, 0.0),
                &strip.tag,
                wmin,
            ));
        }
        let tip = Xz::new(cz.x, leg_end(cz, cb, cw));
        out.parts
            .extend(wedge(&sub, cz, Xz::new(cb.x, cz.z), tip, t, &strip.tag, wmin));
    }
    Ok(())
}
