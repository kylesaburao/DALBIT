//! `collarSeat`'s floor round Below's shafts (html lines 614 to 658): each shaft that crosses the bay, clipped to the
//! passage's side of the floor's edge, takes a floor fanned from its middle over its corner and splits the floor's plain
//! runs round it; its corner in the passage is cased in stone from the glass to the span's head, each face offset out
//! by the casing and mitred at the corners.

use super::Seat;
use super::face::{dist, lerp, sign};
use crate::study::Tower;
use crate::study::poly::Pt;
use crate::study::rng::Lcg;
use crate::{FacadeError, Result};

/// The floor's edge behind the bay's glass (html line 614, `dB = -rec - 0.5`).
const FLOOR_BEHIND: f64 = 0.5;
/// The shaft casing's thickness (html line 614, `CAS = 1`).
const CAS: f64 = 1.0;
/// The margin a chain point stands past the floor's edge (html line 626, `dB + 1e-9`).
const PAST: f64 = 1e-9;
/// How near the glass a point must be to end the outline there (html line 639, `< 1e-9`).
const ON_GLASS: f64 = 1e-9;
/// The halving divisor (`/ 2`).
const HALF: f64 = 2.0;
/// The table named when a shaft's outline never starts and ends on the glass.
const SHAFT_OUTLINE: &str = "collarSeat: a shaft outline that never runs glass to glass";

/// The floor's edge behind the glass (`dB`).
pub(super) fn floor_edge(rec: f64) -> f64 {
    -rec - FLOOR_BEHIND
}

/// The part of `p` with `d >= at`, as the study clips a shaft (html lines 615 to 621 and 636 to 638).
fn keep_from(p: &[Pt], at: f64) -> Vec<Pt> {
    let mut out = Vec::new();
    for (k, a) in p.iter().enumerate() {
        let c = p[(k + 1) % p.len()];
        if a[1] >= at {
            out.push(*a);
        }
        if (a[1] >= at) != (c[1] >= at) {
            out.push(lerp(*a, c, (at - a[1]) / (c[1] - a[1])));
        }
    }
    out
}

/// One face of a shaft's corner: its ends and its outward normal.
#[derive(Clone, Copy)]
struct Side {
    a: Pt,
    c: Pt,
    n: Pt,
}

/// `meet(p, q)`: where faces `p` and `q`, each offset out by the casing, cross.
fn meet(p: &Side, q: &Side) -> Pt {
    let p0 = [p.a[0] + p.n[0] * CAS, p.a[1] + p.n[1] * CAS];
    let q0 = [q.a[0] + q.n[0] * CAS, q.a[1] + q.n[1] * CAS];
    let (d1, d2) = ([p.c[0] - p.a[0], p.c[1] - p.a[1]], [q.c[0] - q.a[0], q.c[1] - q.a[1]]);
    let den = d1[0] * d2[1] - d1[1] * d2[0];
    let t = ((q0[0] - p0[0]) * d2[1] - (q0[1] - p0[1]) * d2[0]) / den;
    [p0[0] + d1[0] * t, p0[1] + d1[1] * t]
}

/// `onGlass(fc, a)`: where face `fc`, offset out by the casing through `a`, meets the glass at `-rec`.
fn on_glass(fc: &Side, a: Pt, rec: f64) -> Pt {
    let p0 = [a[0] + fc.n[0] * CAS, a[1] + fc.n[1] * CAS];
    let d1 = [fc.c[0] - fc.a[0], fc.c[1] - fc.a[1]];
    lerp(p0, [p0[0] + d1[0], p0[1] + d1[1]], (-rec - p0[1]) / d1[1])
}

/// The floor over each of `shafts` (plan x0, x1, y0, y1) and each one's casing in the passage, returning the floor's
/// plain runs left of `passage` (html lines 614 to 658).
pub(super) fn floor_and_casings(
    seat: &Seat<'_>,
    t: &mut Tower,
    rng: &mut Lcg,
    shafts: &[[f64; 4]],
    passage: [f64; 2],
    lid_top: f64,
) -> Result<Vec<[f64; 2]>> {
    let (rec, d_f) = (seat.rec, seat.d_f);
    let d_b = floor_edge(rec);
    let clipped: Vec<Vec<Pt>> = shafts
        .iter()
        .map(|b| {
            let p = [[b[0], b[2]], [b[1], b[2]], [b[1], b[3]], [b[0], b[3]]].map(|q| seat.face.ud(q));
            keep_from(&p, d_b)
        })
        .filter(|p| p.len() > 2)
        .collect();
    let mut runs = vec![passage];
    for p in &clipped {
        let (ua, ub) = p.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), q| {
            (a.min(q[0]), b.max(q[0]))
        });
        let mut chain: Vec<Pt> = p.iter().filter(|q| q[1] > d_b + PAST).copied().collect();
        chain.sort_by(|a, b| sign(b[0] - a[0]));
        let mut fan = vec![[(ua + ub) / HALF, d_f], [ub, d_f], [ub, d_b]];
        fan.extend(chain);
        fan.extend([[ua, d_b], [ua, d_f]]);
        seat.prism(t, rng, &fan, lid_top, 0.0)?;
        runs = runs
            .into_iter()
            .flat_map(|r| {
                if ub <= r[0] || ua >= r[1] {
                    return vec![r];
                }
                let mut out = Vec::new();
                if ua > r[0] {
                    out.push([r[0], ua]);
                }
                if ub < r[1] {
                    out.push([ub, r[1]]);
                }
                out
            })
            .collect();
        case_corner(seat, t, rng, p)?;
    }
    Ok(runs)
}

/// A shaft's corner in the passage cased in stone from the glass to the span's head (html lines 630 to 657).
fn case_corner(seat: &Seat<'_>, t: &mut Tower, rng: &mut Lcg, p: &[Pt]) -> Result<()> {
    let rec = seat.rec;
    let in_passage = p.iter().any(|q| q[1] > -rec);
    let n = p.len() as f64;
    let (cx, cz) = p.iter().fold((0.0, 0.0), |(x, z), q| (x + q[0] / n, z + q[1] / n));
    let mut q = keep_from(p, -rec);
    let on = |v: &Pt| (v[1] + rec).abs() < ON_GLASS;
    let mut turns = 0;
    while q.len() > 2 && !(on(&q[0]) && q.last().is_some_and(on)) {
        q.rotate_left(1);
        turns += 1;
        if turns > q.len() {
            return Err(FacadeError::UnknownKey {
                table: SHAFT_OUTLINE,
                key: format!("{q:?}"),
            });
        }
    }
    if !in_passage || q.len() < 3 {
        return Ok(());
    }
    let sides: Vec<Side> = q
        .windows(2)
        .map(|w| {
            let (a, c) = (w[0], w[1]);
            let l = dist(a, c);
            let mut nn = [(c[1] - a[1]) / l, -(c[0] - a[0]) / l];
            if (a[0] - cx) * nn[0] + (a[1] - cz) * nn[1] < 0.0 {
                nn = [-nn[0], -nn[1]];
            }
            Side { a, c, n: nn }
        })
        .collect();
    let last = sides.len() - 1;
    for (i, fc) in sides.iter().enumerate() {
        let o0 = if i == 0 {
            on_glass(fc, fc.a, rec)
        } else {
            meet(&sides[i - 1], fc)
        };
        let o1 = if i == last {
            on_glass(fc, fc.a, rec)
        } else {
            meet(fc, &sides[i + 1])
        };
        seat.prism(t, rng, &[fc.a, fc.c, o1, o0], 0.0, seat.case_top)?;
    }
    Ok(())
}
