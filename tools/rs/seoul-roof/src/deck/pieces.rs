//! A board's pieces (`seoul_roof_deck_board.pieces`, design row C2): its region cut at its corners' s into slices, each
//! pair of edges across a slice a trapezoid ([`trapezoid`]); neighbouring boxes of one w range merged, and two bars in
//! line that share a side line run as one box over the narrower's width ([`align`]).
//!
//! A trapezoid with a box is the box and up to two right wedges in the board's plane, as the Python cuts it. One with no
//! box (its lower edge at one end over its upper edge at the other) is split exactly: on its shorter diagonal into two
//! triangles (one when its bounds meet at an end), each two right wedges at the foot of its altitude onto its longest
//! side, so at most four.

use geom::Vec2;
use geom::solid::triangle::right_triangle;

use crate::deck::board::{BoardFrame, at_s};
use crate::deck::consts::DeckRules;
use crate::error::RoofError;
use crate::joint::mitre::Shape;

/// A slice's mid s, half way.
const HALF: f64 = 0.5;

/// One piece in board coordinates.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Piece {
    /// A box from (s, w), `ls` along and `lw` across.
    Box {
        /// Its low s.
        s: f64,
        /// Its low w.
        w: f64,
        /// Its length along s.
        ls: f64,
        /// Its width along w.
        lw: f64,
    },
    /// A right wedge: its right angle's corner and its legs' far ends.
    Wedge {
        /// The right angle.
        corner: Vec2,
        /// One leg's end (the wedge's full-height face's top).
        a: Vec2,
        /// The other's.
        b: Vec2,
    },
}

/// A board's pieces and how many slivers were left out.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Pieces {
    /// The pieces.
    pub pieces: Vec<Piece>,
    /// Slices or triangle halves under `SLICE_MIN` left out.
    pub dropped: u32,
}

/// The two right triangles of the triangle `abc`, split at the foot of the altitude onto its longest side (the first
/// on a tie, `geom::solid::triangle`'s rule); a half with a leg under `least` is left out (counted).
fn split_triangle(pts: [Vec2; 3], least: f64, out: &mut Pieces) {
    let opposite = |k: usize| (pts[(k + 2) % 3] - pts[(k + 1) % 3]).length();
    let apex_at = (0..3).fold(0, |best, k| if opposite(k) > opposite(best) { k } else { best });
    let (apex, b, c) = (pts[apex_at], pts[(apex_at + 1) % 3], pts[(apex_at + 2) % 3]);
    let base = c - b;
    let len = base.length();
    if len < least {
        out.dropped += 1;
        return;
    }
    let u = base * (1.0 / len);
    let foot = b + u * (apex - b).dot(u);
    if (apex - foot).length() < least {
        out.dropped += 1;
        return;
    }
    for end in [b, c] {
        if (end - foot).length() < least {
            out.dropped += 1;
        } else {
            out.pieces.push(Piece::Wedge {
                corner: foot,
                a: apex,
                b: end,
            });
        }
    }
}

/// The slice between `sa` and `sb` whose lower and upper bounds run straight from `lo.0` to `lo.1` and `hi.0` to `hi.1`
/// (module doc; `_trapezoid`).
pub fn trapezoid(sa: f64, sb: f64, lo: (f64, f64), hi: (f64, f64), least: f64, out: &mut Pieces) {
    let (wl, wh) = (lo.0.max(lo.1), hi.0.min(hi.1));
    if wl > wh {
        let (p0, p1, p2, p3) = (
            Vec2::new(sa, lo.0),
            Vec2::new(sb, lo.1),
            Vec2::new(sb, hi.1),
            Vec2::new(sa, hi.0),
        );
        // A slice ending in a point (its bounds meeting at one end) is one triangle.
        let halves: Vec<[Vec2; 3]> = if lo.0 == hi.0 {
            vec![[p0, p1, p2]]
        } else if lo.1 == hi.1 {
            vec![[p0, p1, p3]]
        } else if (p2 - p0).length() <= (p3 - p1).length() {
            vec![[p0, p1, p2], [p0, p2, p3]]
        } else {
            vec![[p0, p1, p3], [p1, p2, p3]]
        };
        for t in halves {
            split_triangle(t, least, out);
        }
        return;
    }
    if wh - wl >= least {
        out.pieces.push(Piece::Box {
            s: sa,
            w: wl,
            ls: sb - sa,
            lw: wh - wl,
        });
    }
    let wedge = |corner: Vec2, a: Vec2, b: Vec2| Piece::Wedge { corner, a, b };
    if (lo.1 - lo.0).abs() >= least {
        out.pieces.push(if lo.0 < lo.1 {
            wedge(Vec2::new(sa, wl), Vec2::new(sa, lo.0), Vec2::new(sb, wl))
        } else {
            wedge(Vec2::new(sb, wl), Vec2::new(sb, lo.1), Vec2::new(sa, wl))
        });
    }
    if (hi.1 - hi.0).abs() >= least {
        out.pieces.push(if hi.0 > hi.1 {
            wedge(Vec2::new(sa, wh), Vec2::new(sa, hi.0), Vec2::new(sb, wh))
        } else {
            wedge(Vec2::new(sb, wh), Vec2::new(sb, hi.1), Vec2::new(sa, wh))
        });
    }
}

/// The region's pieces (module doc; `pieces`).
#[must_use]
pub fn pieces(region: &[Vec2], rules: &DeckRules) -> Pieces {
    let least = rules.slice_min();
    let mut cuts: Vec<f64> = region.iter().map(|p| p.x).collect();
    cuts.sort_by(f64::total_cmp);
    cuts.dedup();
    let n = region.len();
    let mut out = Pieces::default();
    for w in cuts.windows(2) {
        let (sa, sb) = (w[0], w[1]);
        if sb - sa < least {
            out.dropped += 1;
            continue;
        }
        let sm = (sa + sb) * HALF;
        let mut edges: Vec<((f64, f64), f64)> = Vec::new();
        for i in 0..n {
            let (p, q) = (region[i], region[(i + 1) % n]);
            if p.x.min(q.x) <= sm && sm <= p.x.max(q.x) && p.x != q.x {
                edges.push(((at_s(p, q, sa), at_s(p, q, sb)), at_s(p, q, sm)));
            }
        }
        edges.sort_by(|a, b| a.1.total_cmp(&b.1));
        for pair in edges.as_chunks::<2>().0 {
            if pair[1].1 - pair[0].1 >= least {
                trapezoid(sa, sb, pair[0].0, pair[1].0, least, &mut out);
            }
        }
    }
    out.pieces = align(merge(out.pieces, rules), rules);
    out
}

/// Neighbouring boxes of one w range as one (`_merge`).
fn merge(ps: Vec<Piece>, rules: &DeckRules) -> Vec<Piece> {
    let tol = rules.joint_tol;
    let mut out: Vec<Piece> = Vec::with_capacity(ps.len());
    for p in ps {
        if let (
            Some(Piece::Box {
                s: ps0,
                w: pw,
                ls: pls,
                lw: plw,
            }),
            Piece::Box { s, w, ls, lw },
        ) = (out.last().copied(), p)
            && (ps0 + pls - s).abs() < tol
            && (pw - w).abs() < tol
            && (plw - lw).abs() < tol
        {
            let (w0, w1) = (pw.max(w), (pw + plw).min(w + lw));
            if let Some(last) = out.last_mut() {
                *last = Piece::Box {
                    s: ps0,
                    w: w0,
                    ls: s + ls - ps0,
                    lw: w1 - w0,
                };
            }
            continue;
        }
        out.push(p);
    }
    out
}

/// Two bars end to end that share one side line: one box over the narrower's w range through both slices and the
/// wider's leftover a box of its own, so a board's boxes in line share a centre line (`_align`).
fn align(ps: Vec<Piece>, rules: &DeckRules) -> Vec<Piece> {
    let (tol, aspect, least) = (rules.joint_tol, rules.joint_aspect, rules.slice_min());
    let mut out: Vec<Piece> = Vec::with_capacity(ps.len());
    let mut last: Option<usize> = None;
    for p in ps {
        let Piece::Box { s, w, ls, lw } = p else {
            out.push(p);
            continue;
        };
        let prev = last.and_then(|i| match out[i] {
            Piece::Box { s, w, ls, lw } => Some((s, w, ls, lw)),
            Piece::Wedge { .. } => None,
        });
        let Some((qs, qw, qls, qlw)) = prev.filter(|q| (q.0 + q.2 - s).abs() < tol) else {
            last = Some(out.len());
            out.push(p);
            continue;
        };
        let same_lo = (qw - w).abs() < tol;
        let same_hi = (qw + qlw - w - lw).abs() < tol;
        let (lo, hi) = (qw.max(w), (qw + qlw).min(w + lw));
        let wide = if qlw > lw { (qs, qw, qls, qlw) } else { (s, w, ls, lw) };
        let rest = if same_lo { (hi, wide.1 + wide.3) } else { (wide.1, lo) };
        if same_lo == same_hi || qls < aspect * qlw || ls < aspect * lw || rest.1 - rest.0 < least {
            last = Some(out.len());
            out.push(p);
            continue;
        }
        if let Some(i) = last {
            out[i] = Piece::Box {
                s: qs,
                w: lo,
                ls: qls + ls,
                lw: hi - lo,
            };
        }
        out.push(Piece::Box {
            s: wide.0,
            w: rest.0,
            ls: wide.2,
            lw: rest.1 - rest.0,
        });
    }
    out
}

/// A piece laid on the board's frame, its underside `under` over the plane and `t` thick: its shape and whether it is a
/// wedge (`_part`).
pub fn shape(fr: &BoardFrame, pc: &Piece, under: f64, t: f64) -> Result<(Shape, bool), RoofError> {
    match *pc {
        Piece::Box { s, w, ls, lw } => Ok((
            Shape {
                c: fr.at(s + ls * HALF, w + lw * HALF, under + t * HALF),
                ex: fr.t,
                ey: fr.n,
                size: [ls, lw, t],
            },
            false,
        )),
        Piece::Wedge { corner, a, b } => {
            let at = |p: Vec2| fr.at(p.x, p.y, under);
            let c = at(corner);
            let wedge = right_triangle(c, at(a), at(b), t, Some(c + fr.n))?;
            let f = wedge.frame();
            let size = wedge.size();
            Ok((
                Shape {
                    c: f.position,
                    ex: f.rotation.column(0),
                    ey: f.rotation.column(2),
                    size: [size.x, size.y, size.z],
                },
                true,
            ))
        }
    }
}
