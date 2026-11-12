//! The passage's jambs fitted to the drum's real face (brief 64 item 30.1, b6's ruling): across the joint opening the
//! stadium's wall is the glazed closure, whose face the jamb's drum end lies on; beyond the opening's end rays the
//! drum's wall stands out to its outer line. The drum's wall is the jamb's keep-out: wherever the jamb lies inside the
//! drum's outer line it stands a set (`STADIUM.coplanarSet`) inside the end ray nearer it. A jamb that would reach past
//! that has its outer face moved in, parallel to itself, until it does, so the jamb stays one piece with its sides
//! parallel (as the lowering cuts it). With no fit ([`crate::study::site::SeatFit::openings`] empty), or where the jamb
//! keeps out already, it is drawn as the study draws it.

use super::Seat;
use super::face::{area, clip};
use crate::study::poly::Pt;
use crate::study::site::SiteData;

/// A jamb's corners as the seat draws it: its drum end's outer and the face's outer, the face's inner and the drum
/// end's inner (`[onSeam(c, o), o, i, onSeam(e, i)]`).
const OUTER_DRUM: usize = 0;
const OUTER_FACE: usize = 1;
const INNER_FACE: usize = 2;
const INNER_DRUM: usize = 3;

/// `p`'s dot product with `q`.
fn dot(p: Pt, q: Pt) -> f64 {
    p[0] * q[0] + p[1] * q[1]
}

/// `p - q`.
fn sub(p: Pt, q: Pt) -> Pt {
    [p[0] - q[0], p[1] - q[1]]
}

/// `v` at unit length, or `None` with no length.
fn unit(v: Pt) -> Option<Pt> {
    let l = v[0].hypot(v[1]);
    (l > 0.0).then(|| [v[0] / l, v[1] / l])
}

/// Where the line through `a` along `d` crosses the line through `b` along `e`, or `None` for parallel lines.
fn cross_at(a: Pt, d: Pt, b: Pt, e: Pt) -> Option<Pt> {
    let den = d[0] * e[1] - d[1] * e[0];
    if den == 0.0 {
        return None;
    }
    let w = sub(b, a);
    let t = (w[0] * e[1] - w[1] * e[0]) / den;
    Some([a[0] + d[0] * t, a[1] + d[1] * t])
}

/// The jamb `jamb` (face points, [`OUTER_DRUM`] to [`INNER_DRUM`]) clear of the drum's wall beyond the joint opening of
/// the tower `key` (module doc).
pub(super) fn fitted(seat: &Seat<'_>, data: &SiteData, key: &str, jamb: &[Pt]) -> Vec<Pt> {
    let fit = &data.seat_fit;
    let (Some(edges), true) = (fit.openings.get(key), fit.drum.len() >= 3 && jamb.len() > INNER_DRUM) else {
        return jamb.to_vec();
    };
    let face = &seat.face;
    let root = face.ud(data.stadium.root);
    let ends = edges.map(|p| face.ud(p));
    let near = |e: Pt| {
        jamb.iter()
            .map(|q| (q[0] - e[0]).hypot(q[1] - e[1]))
            .fold(f64::INFINITY, f64::min)
    };
    let (end, other) = if near(ends[0]) <= near(ends[1]) {
        (ends[0], ends[1])
    } else {
        (ends[1], ends[0])
    };
    // The end ray's unit normal out of the opening (`n`) and the line a set inside it (`n . x = within`); the outer
    // face's unit direction (`s`) and its normal out of the jamb (`m`).
    let (Some(ray), Some(s)) = (unit(sub(end, root)), unit(sub(jamb[OUTER_FACE], jamb[OUTER_DRUM]))) else {
        return jamb.to_vec();
    };
    let mut n = [ray[1], -ray[0]];
    if dot(sub(other, root), n) > 0.0 {
        n = [-n[0], -n[1]];
    }
    let within = dot(root, n) - data.stadium.coplanar_set;
    let mut m = [s[1], -s[0]];
    if dot(sub(jamb[INNER_FACE], jamb[OUTER_DRUM]), m) > 0.0 {
        m = [-m[0], -m[1]];
    }
    // The ends of the outer face's run inside the drum's outer line: the drum end, and the side of the line where the
    // face leaves it (the face's end at the seat's face when it never does).
    let drum: Vec<Pt> = fit.drum.iter().map(|p| face.ud(*p)).collect();
    let wound = if area(&drum) < 0.0 { -1.0 } else { 1.0 };
    let along = sub(jamb[OUTER_FACE], jamb[OUTER_DRUM]);
    let mut leave: Option<(f64, Pt, Pt)> = None;
    for i in 0..drum.len() {
        let (a, b) = (drum[i], drum[(i + 1) % drum.len()]);
        let Some(e) = unit(sub(b, a)) else { continue };
        let out = [e[1] * wound, -e[0] * wound];
        let rate = dot(along, out);
        if rate <= 0.0 {
            continue;
        }
        let t = (dot(a, out) - dot(jamb[OUTER_DRUM], out)) / rate;
        if leave.is_none_or(|(best, _, _)| t < best) {
            leave = Some((t, a, e));
        }
    }
    let far = match leave {
        Some((t, a, e)) if t < 1.0 => (a, e),
        _ => (jamb[OUTER_FACE], sub(jamb[INNER_FACE], jamb[OUTER_FACE])),
    };
    let near_end = (jamb[OUTER_DRUM], sub(jamb[INNER_DRUM], jamb[OUTER_DRUM]));
    // How far in the outer face moves: along each end, the face moved in by `d` meets it at `x0 + w * d`.
    let mut by: f64 = 0.0;
    for (a, e) in [near_end, far] {
        let Some(x0) = cross_at(jamb[OUTER_DRUM], s, a, e) else {
            continue;
        };
        let rate = -dot(e, m);
        if rate == 0.0 {
            continue;
        }
        let w = [e[0] / rate, e[1] / rate];
        let (over, gain) = (dot(x0, n) - within, -dot(w, n));
        if over > 0.0 && gain > 0.0 {
            by = by.max(over / gain);
        }
    }
    if by <= 0.0 {
        return jamb.to_vec();
    }
    clip(jamb, m[0], m[1], dot(jamb[OUTER_DRUM], m) - by)
}
