//! `collarSeat`'s column casings (html lines 682 to 715) and the outer doors' jambs (709 to 719): a column turned on the
//! face has the seat's square cut round it filled to its set-back, round today's pieces; four mitred walls from the
//! set-back to the housing's reach stand in the passage to the span's head, and, where no pilaster houses the column,
//! over the joint block to its top, clear of the roof's band; the casing of the column beside each outer door runs on
//! to the glass as that door's jamb.

use super::face::{FaceBox, area, clip, hull};
use super::{COPE, Column, HEAD, Seat};
use crate::Result;
use crate::study::Tower;
use crate::study::rng::Lcg;
use crate::study::site::SiteData;

/// A face is turned when its first side's run along and across are both non-zero (html line 685, `> 1e-9`).
const TURNED: f64 = 1e-9;
/// The four corner triangles between the set-back's extent and its outline: the extent's u and d corners (html line
/// 686).
const CORNERS: [[usize; 2]; 4] = [[0, 2], [1, 2], [1, 3], [0, 3]];
/// The extent's indices of its far u and far d (`q[0] === 1`, `q[1] === 3`).
const FAR_U: usize = 1;
const FAR_D: usize = 3;
/// The quarter-stud grid the roof's band is sampled on over a casing's square (html line 710).
const GRID: f64 = 0.25;
/// The halving divisor (`/ 2`).
const HALF: f64 = 2.0;
/// A piece's least area to draw.
const MIN_AREA: f64 = 1e-6;
/// A casing outline's corners.
const SIDES: usize = 4;

/// The casing of column `cl` (html lines 682 to 715), round today's pieces `today` (`KS`).
pub(super) fn casing(
    seat: &Seat<'_>,
    t: &mut Tower,
    rng: &mut Lcg,
    data: &SiteData,
    cl: &Column,
    today: &[FaceBox],
) -> Result<()> {
    let (sb, or, ph) = (&cl.sb, &cl.or, seat.head);
    let cap = HEAD + COPE;
    let e0 = [sb[1][0] - sb[0][0], sb[1][1] - sb[0][1]];
    if (e0[0] * e0[1]).abs() > TURNED {
        let fill_top = if cl.fitted { cap.min(cl.top) } else { cap };
        for q in CORNERS {
            let a = [cl.bb[q[0]], cl.bb[q[1]]];
            let ext = |ax: usize, far: bool| {
                sb.iter().skip(1).fold(sb[0], |b, v| {
                    let beyond = if far { v[ax] > b[ax] } else { v[ax] < b[ax] };
                    if beyond { *v } else { b }
                })
            };
            let tri = clip(&[a, ext(0, q[0] == FAR_U), ext(1, q[1] == FAR_D)], 0.0, 1.0, seat.d_f);
            let mut ys = vec![ph, fill_top];
            for ks in today {
                for y in [ks[2], ks[3]] {
                    if y > ph && y < fill_top {
                        ys.push(y);
                    }
                }
            }
            ys.sort_by(f64::total_cmp);
            for yi in 0..ys.len().saturating_sub(1) {
                let p = round_today(&tri, (ys[yi] + ys[yi + 1]) / HALF, today);
                seat.slab(t, rng, &p, ys[yi], ys[yi + 1])?;
            }
        }
    }
    let walls: Vec<[[f64; 2]; 4]> = (0..SIDES)
        .map(|k| [sb[k], sb[(k + 1) % SIDES], or[(k + 1) % SIDES], or[k]])
        .collect();
    let wall_top = if cl.fitted { ph.min(cl.top) } else { ph };
    for w in &walls {
        seat.slab(t, rng, w, 0.0, wall_top)?;
    }
    if cl.c[5] != 0.0 && !cl.c[5].is_nan() {
        return Ok(());
    }
    let g = &data.stadium;
    let rb = band_over(seat, data, cl)?;
    let mut ys: Vec<f64> = [g.joint_top, cap, cl.top]
        .into_iter()
        .chain(rb.into_iter().flatten())
        .filter(|y| *y >= g.joint_top && *y <= cl.top)
        .collect();
    ys.sort_by(f64::total_cmp);
    for yi in 0..ys.len().saturating_sub(1) {
        let ym = (ys[yi] + ys[yi + 1]) / HALF;
        if rb.is_some_and(|[r0, r1]| ym > r0 && ym < r1) {
            continue;
        }
        for w in &walls {
            let p = if ym < cap {
                clip(w, 0.0, -1.0, -seat.d_f)
            } else {
                w.to_vec()
            };
            seat.slab(t, rng, &p, ys[yi], ys[yi + 1])?;
        }
    }
    Ok(())
}

/// The triangle `tri` at height `ym` round each of today's pieces it meets, keeping the larger side of each (html
/// lines 693 to 699).
fn round_today(tri: &[[f64; 2]], ym: f64, today: &[FaceBox]) -> Vec<[f64; 2]> {
    let mut p = tri.to_vec();
    for ks in today {
        if ym < ks[2] || ym > ks[3] || p.is_empty() {
            continue;
        }
        let (u0, u1) = p.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), v| {
            (a.min(v[0]), b.max(v[0]))
        });
        let (d0, d1) = p.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), v| {
            (a.min(v[1]), b.max(v[1]))
        });
        if u0 >= ks[1] || u1 <= ks[0] || d0 >= ks[5] || d1 <= ks[4] {
            continue;
        }
        let sides = [
            clip(&p, -1.0, 0.0, -ks[1]),
            clip(&p, 1.0, 0.0, ks[0]),
            clip(&p, 0.0, -1.0, -ks[5]),
            clip(&p, 0.0, 1.0, ks[4]),
        ];
        p = sides.into_iter().fold(Vec::new(), |b, q| {
            let best = if b.len() > 2 { area(&b).abs() } else { 0.0 };
            if q.len() > 2 && area(&q).abs() > best { q } else { b }
        });
    }
    p
}

/// The roof's band over column `cl`'s casing square (html lines 709 to 713): the lowest underside and highest top skin
/// of the roof over its quarter-stud grid, or none where no roof is over it.
fn band_over(seat: &Seat<'_>, data: &SiteData, cl: &Column) -> Result<Option<[f64; 2]>> {
    let g = &data.stadium;
    let span = |ax: usize| {
        cl.or.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), q| {
            (a.min(q[ax]), b.max(q[ax]))
        })
    };
    let ((u0, u1), (d0, d1)) = (span(0), span(1));
    let mut rb = [f64::INFINITY, f64::NEG_INFINITY];
    let mut gu = u0;
    while gu <= u1 + GRID {
        let mut gd = d0;
        while gd <= d1 + GRID {
            let q = seat.face.sp([gu, gd]);
            let pp = seat.face.env.plan(q[0], q[1]);
            if g.roof_in(pp[0], pp[1]) {
                let sr = g.roof_s(pp[0], pp[1])?;
                rb = [rb[0].min(sr - g.depth), rb[1].max(sr + g.skin)];
            }
            gd += GRID;
        }
        gu += GRID;
    }
    Ok((rb[0] < rb[1]).then_some(rb))
}

/// In the game's fit, the keep-out the seat keeps over a column the drawing cases clear of the roof (no housing
/// pilaster): the casing's square through the roof's band over it, so the seat solid above the real top stays out of
/// the roof where the drawing stopped the casing for it.
pub(super) fn roof_band(seat: &Seat<'_>, data: &SiteData, cl: &Column) -> Result<Option<FaceBox>> {
    if cl.c[5] != 0.0 && !cl.c[5].is_nan() {
        return Ok(None);
    }
    let span = |ax: usize| {
        cl.or.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), q| {
            (a.min(q[ax]), b.max(q[ax]))
        })
    };
    let ((u0, u1), (d0, d1)) = (span(0), span(1));
    Ok(band_over(seat, data, cl)?.map(|[r0, r1]| [u0, u1, r0, r1, d0, d1]))
}

/// `cl.ext(nearU)`: column `cl`'s casing run on to the glass beside the door at `near_u` (`dw` clear, `fr` frame), as
/// that door's jamb (html lines 709 to 714), less the face boxes `keep` (the fit's Below heads; none as drawn).
#[allow(clippy::too_many_arguments)]
pub(super) fn jamb(
    seat: &Seat<'_>,
    t: &mut Tower,
    rng: &mut Lcg,
    cl: &Column,
    near_u: f64,
    dw: f64,
    fr: f64,
    keep: &[[f64; 4]],
) -> Result<()> {
    let rec = seat.rec;
    let sg = if near_u > cl.u { 1.0 } else { -1.0 };
    let uj = near_u - sg * (dw / HALF + fr);
    let or = &cl.or;
    let cd = (or[0][1] + or[1][1] + or[2][1] + or[3][1]) / SIDES as f64;
    let far = or.iter().fold(uj, |b, v| if sg * v[0] < sg * b { v[0] } else { b });
    let mut pts = vec![[uj, -rec], [uj, -rec + fr], [far, -rec]];
    pts.extend(or.iter().filter(|v| v[1] < cd).copied());
    let wall_top = if cl.fitted { seat.head.min(cl.top) } else { seat.head };
    let mut pieces = vec![hull(&pts)];
    for k in keep {
        pieces = pieces.iter().flat_map(|p| less_box(p, k)).collect();
    }
    for p in &pieces {
        seat.slab(t, rng, p, 0.0, wall_top)?;
    }
    Ok(())
}

/// The convex face outline `p` less the face box `k` (`[u0, u1, d0, d1]`), as convex pieces: for each of the box's
/// sides, the part of `p` beyond it and within the sides before it.
fn less_box(p: &[[f64; 2]], k: &[f64; 4]) -> Vec<Vec<[f64; 2]>> {
    let sides = [
        (-1.0, 0.0, -k[0]),
        (1.0, 0.0, k[1]),
        (0.0, -1.0, -k[2]),
        (0.0, 1.0, k[3]),
    ];
    let mut rest = p.to_vec();
    let mut out = Vec::new();
    for (nu, nd, c) in sides {
        // Beyond the side: u * nu + d * nd >= c, kept as -(u * nu + d * nd) <= -c.
        let beyond = clip(&rest, -nu, -nd, -c);
        if beyond.len() > 2 && area(&beyond).abs() > MIN_AREA {
            out.push(beyond);
        }
        rest = clip(&rest, nu, nd, c);
        if rest.len() < 3 {
            return out;
        }
    }
    out
}
