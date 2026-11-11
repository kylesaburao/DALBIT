//! List cuts of turned rects against convex polygons, built on [`clip`] and [`carve`] (`seoul_landscape_geom.py`):
//! [`clip_all`], [`carve_all`], [`cut_round`], [`clip_fit`] and [`fit_all`], each taking the site's `min_piece`
//! ([`crate::eps::MIN_PIECE`]) as an argument.

use geom::Vec2;

use crate::locate::dist_pt_poly;
use crate::rect::{Clipped, Rect, carve, clip, removed_part};

/// `r` clipped by each polygon in turn ([`clip`]); `None` once one leaves nothing (`clip_all` of
/// `seoul_landscape_geom.py`).
#[must_use]
pub fn clip_all(r: &Rect, polys: &[&[Vec2]], grow: f64, min_piece: f64) -> Option<Rect> {
    let mut cur = *r;
    for poly in polys {
        match clip(&cur, poly, grow, min_piece) {
            Clipped::Untouched => {}
            Clipped::Cut(q) => cur = q,
            Clipped::Gone => return None,
        }
    }
    Some(cur)
}

/// Each rect carved round each polygon in turn ([`carve`]): `carve_all` of `seoul_landscape_geom.py`.
#[must_use]
pub fn carve_all(rects: &[Rect], polys: &[&[Vec2]], grow: f64, min_piece: f64) -> Vec<Rect> {
    let mut out = rects.to_vec();
    for poly in polys {
        out = out.iter().flat_map(|r| carve(r, poly, grow, min_piece)).collect();
    }
    out
}

/// The rects cleared of each convex polygon grown by `grow`, polygon by polygon: a rect whose longer side
/// (`2 max(hu, hv)`) is no longer than the polygon's box is narrow is [`clip`]ped (no gap but on the cut side), a longer
/// one [`carve`]d round it (the polygon may sit inside it): `cut_round` of `seoul_landscape_geom.py`.
#[must_use]
pub fn cut_round(rects: &[Rect], polys: &[&[Vec2]], grow: f64, min_piece: f64) -> Vec<Rect> {
    let mut out = rects.to_vec();
    for poly in polys {
        let span = |f: fn(&Vec2) -> f64| {
            poly.iter()
                .map(f)
                .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), x| (lo.min(x), hi.max(x)))
        };
        let ((x0, x1), (y0, y1)) = (span(|p| p.x), span(|p| p.y));
        let small = (x1 - x0).min(y1 - y0);
        let mut next = Vec::with_capacity(out.len());
        for r in &out {
            if 2.0 * r.hu.max(r.hv) <= small {
                match clip(r, poly, grow, min_piece) {
                    Clipped::Untouched => next.push(*r),
                    Clipped::Cut(q) => next.push(q),
                    Clipped::Gone => {}
                }
            } else {
                next.extend(carve(r, poly, grow, min_piece));
            }
        }
        out = next;
    }
    out
}

/// `r` cleared of each convex polygon grown by `grow` as [`clip_all`] does, except that where a cut would leave more
/// than `tol` open between what it keeps and the polygon (a cut across `r` at a slant to the polygon's side), `r` is
/// halved across its longer side and each half fitted again, down to halves `min_piece` long: rects whose cut ends all
/// lie within `tol` of the polygons (`clip_fit` of `seoul_landscape_geom.py`). Halves wait on a stack, the second half
/// fitted first, as the Python's `todo.pop()` takes them.
#[must_use]
pub fn clip_fit(r: &Rect, polys: &[&[Vec2]], grow: f64, tol: f64, min_piece: f64) -> Vec<Rect> {
    let mut out = Vec::new();
    let mut todo = vec![*r];
    while let Some(start) = todo.pop() {
        let mut cur = Some(start);
        for poly in polys {
            let Some(c) = cur else {
                break;
            };
            let q = match clip(&c, poly, grow, min_piece) {
                Clipped::Untouched => continue,
                Clipped::Cut(q) => Some(q),
                Clipped::Gone => None,
            };
            let gap = removed_part(&c, q.as_ref())
                .iter()
                .map(|p| dist_pt_poly(*p, poly))
                .fold(0.0, f64::max);
            if gap > tol && c.hu.max(c.hv) > min_piece {
                todo.extend(c.halves());
                cur = None;
                break;
            }
            cur = q;
        }
        out.extend(cur);
    }
    out
}

/// Each rect through [`clip_fit`], one flat list in order (`fit_all` of `seoul_landscape_geom.py`).
#[must_use]
pub fn fit_all(rects: &[Rect], polys: &[&[Vec2]], grow: f64, tol: f64, min_piece: f64) -> Vec<Rect> {
    rects
        .iter()
        .flat_map(|r| clip_fit(r, polys, grow, tol, min_piece))
        .collect()
}
