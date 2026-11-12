//! Ports the band's cross-sections and the band (html lines 342 to 355): `eaveProf`, `lipProf` and `railProf`, each a
//! [`Profile`] of the corner lift `f`, and `band`, the joint band of a dark giwa eave, an accent lip and a terrace rail.
//! The profiles draw nothing, so their pieces take the helper of the call that sweeps them.

use crate::Result;
use crate::names::{Helper, Mat};
use crate::study::Tower;
use crate::study::poly::Poly;
use crate::study::ring::Profile;

/// The eave's inner edge's rise, a share of the lift (html line 343, `lift * f * 0.5`).
const EAVE_INNER_RISE: f64 = 0.5;
/// The eave's outer edge's underside, a share of its thickness (html line 343, `t * 0.45`).
const EAVE_UNDER: f64 = 0.45;
/// The lip's depth back from its face (html line 346, `o - 3`).
const LIP_BACK: f64 = 3.0;
/// The lip's projection past the eave (html line 346, `o + 0.7`).
const LIP_PROUD: f64 = 0.7;
/// The lip's drop at its face (html line 346, `y - 1`).
const LIP_DROP: f64 = 1.0;
/// The lip's height (html line 346, `y + 2.6`).
const LIP_H: f64 = 2.6;
/// The rail's thickness (html line 349, `o - 0.7`).
const RAIL_T: f64 = 0.7;
/// The rail's rise, a share of the lift (html line 349, `lift * f * 0.9`).
const RAIL_RISE: f64 = 0.9;
/// The rail's height (html line 349, `y + 5`).
const RAIL_H: f64 = 5.0;
/// The rail's setback from the eave's projection (html line 354, `p - 5`).
const RAIL_SET: f64 = 5.0;

/// `eaveProf(p, t, lift, extra, inn)`: an eave projecting `p` (plus `extra` at full lift), `th` thick, rising `lift`
/// at full lift, reaching `inn` in.
pub fn eave_prof(p: f64, th: f64, lift: f64, extra: f64, inn: f64) -> Profile {
    Box::new(move |f| {
        let o = p + extra * f;
        [
            [-inn, lift * f * EAVE_INNER_RISE],
            [o, th * EAVE_UNDER + lift * f],
            [o, th + lift * f],
            [-inn, th + lift * f * EAVE_INNER_RISE],
        ]
    })
}

/// `lipProf(p, t, lift, extra)`: the accent lip on an eave's top front edge.
pub fn lip_prof(p: f64, th: f64, lift: f64, extra: f64) -> Profile {
    Box::new(move |f| {
        let (o, y) = (p + extra * f, th + lift * f);
        [
            [o - LIP_BACK, y],
            [o + LIP_PROUD, y - LIP_DROP],
            [o + LIP_PROUD, y + LIP_H],
            [o - LIP_BACK, y + LIP_H],
        ]
    })
}

/// `railProf(o0, t, lift, extra)`: the terrace rail standing on an eave, `o0` out.
pub fn rail_prof(o0: f64, th: f64, lift: f64, extra: f64) -> Profile {
    Box::new(move |f| {
        let (o, y) = (o0 + extra * f, th + lift * f * RAIL_RISE);
        [[o - RAIL_T, y], [o, y], [o, y + RAIL_H], [o - RAIL_T, y + RAIL_H]]
    })
}

/// `band(T, poly, y, p, t, lift, extra, len, inn)`: the eave (`giwa`), its lip (`line`) and its rail (`rail`) round
/// `poly` at `y`, lifted over `len` at the chamfers.
#[allow(clippy::too_many_arguments)]
pub fn band(
    t: &mut Tower,
    poly: &Poly,
    y: f64,
    p: f64,
    th: f64,
    lift: f64,
    extra: f64,
    len: f64,
    inn: f64,
) -> Result<()> {
    t.within(Helper::Band, |t| {
        t.ring(Mat::Giwa, poly, y, &eave_prof(p, th, lift, extra, inn), len)?;
        t.ring(Mat::Line, poly, y, &lip_prof(p, th, lift, extra), len)?;
        t.ring(Mat::Rail, poly, y, &rail_prof(p - RAIL_SET, th, lift, extra), len)
    })
}
