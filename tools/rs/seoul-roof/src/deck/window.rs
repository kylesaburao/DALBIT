//! A board's window (`seoul_roof_deck_board._window`, design row C3): its s range, its ends at its joints for its w range,
//! and its w range, its sides `SEAM_W / 2` inside the bay's for its s range (even about the run's axis when the board
//! shares an end), each inside the cover's ranges.
//!
//! Every bound is the largest (or least) of a few affine terms in the other pair: the cover's range, and each joint's or
//! side's line at the corner and height that bind, which the signs of its slopes fix. The window is where every bound
//! holds as written, the system's fixed point: the terms that bind at the two-pass window (s from the cover's w range,
//! then w from that s) give one 4x4 linear solve, kept when every bound holds at it as written ([`Window::exact`]).
//! Otherwise the two-pass window stands: it is valid (its w range lies inside the one its s range was taken from) and
//! conservative.

use seoul_roofshell::consts::EPS;

use crate::deck::bays::Bay;
use crate::deck::board::{BoardFrame, Ends, Joint};
use crate::deck::consts::{BIG, DeckRules};
use geom::Vec2;

/// The variables' places: s0, s1, w0, w1.
const S0: usize = 0;
const S1: usize = 1;
const W0: usize = 2;
const W1: usize = 3;
/// The variables.
const N: usize = 4;
/// A side keeps half the seam off its line.
const HALF: f64 = 0.5;

/// A board's s and w ranges (`Window`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Window {
    /// Its start along the run.
    pub s0: f64,
    /// Its end.
    pub s1: f64,
    /// Its low side across.
    pub w0: f64,
    /// Its high side.
    pub w1: f64,
    /// Whether it is the closed form's (else the two-pass window's).
    pub exact: bool,
}

/// An affine term `k . x + c` in the variables.
#[derive(Clone, Copy, Debug, PartialEq)]
struct Term {
    k: [f64; N],
    c: f64,
}

impl Term {
    const fn constant(c: f64) -> Self {
        Self { k: [0.0; N], c }
    }

    fn on(var: usize, slope: f64, c: f64) -> Self {
        let mut k = [0.0; N];
        k[var] = slope;
        Self { k, c }
    }

    fn at(&self, x: &[f64; N]) -> f64 {
        self.k.iter().zip(x).map(|(k, v)| k * v).sum::<f64>() + self.c
    }

    fn neg(self) -> Self {
        Self {
            k: self.k.map(|v| -v),
            c: -self.c,
        }
    }
}

/// One variable's bound: the largest of its terms (a low bound) or the least (a high one).
struct Bound {
    low: bool,
    terms: Vec<Term>,
}

impl Bound {
    /// Its value at `x` and the term that binds there (the first on a tie).
    fn at(&self, x: &[f64; N]) -> (f64, usize) {
        let mut best = (if self.low { f64::NEG_INFINITY } else { f64::INFINITY }, 0);
        for (i, t) in self.terms.iter().enumerate() {
            let v = t.at(x);
            if (self.low && v > best.0) || (!self.low && v < best.0) {
                best = (v, i);
            }
        }
        best
    }
}

/// The height of `hs` that makes `slope h` largest (`high`) or least.
fn pick(hs: (f64, f64), slope: f64, high: bool) -> f64 {
    if (slope > 0.0) == high {
        hs.0.max(hs.1)
    } else {
        hs.0.min(hs.1)
    }
}

/// A joint's end as a term in w (`_joint_s`): every corner on its plane or behind it, the start's largest s or the
/// end's least.
fn joint_term(fr: &BoardFrame, j: &Joint, hs: (f64, f64), start: bool) -> Term {
    let (mt, mb, mn) = (j.m.dot(fr.t), j.m.dot(fr.b), j.m.dot(fr.n));
    let base = j.m.dot(fr.o - j.q);
    let (kw, kh) = (-mb / mt, -mn / mt);
    let var = if (kw > 0.0) == start { W1 } else { W0 };
    Term::on(var, kw, -base / mt + kh * pick(hs, kh, start))
}

/// A side's bound on w as a term in s (`_side_w`): every corner `SEAM_W / 2` inside it; `None` for a side along w, and
/// whether it bounds w from below.
fn side_term(fr: &BoardFrame, f: &crate::deck::cover::Face2, hs: (f64, f64), seam: f64) -> Option<(Term, bool)> {
    let (a, b, mn) = (f.m.dot(fr.t.plan()), f.m.dot(fr.b.plan()), f.m.dot(fr.n.plan()));
    if b.abs() < EPS {
        return None;
    }
    let base = f.m.dot(fr.o.plan() - f.q);
    let low = b > 0.0;
    let (ks, kh) = (-a / b, -mn / b);
    let var = if (ks > 0.0) == low { S1 } else { S0 };
    Some((
        Term::on(var, ks, (seam * HALF - base) / b + kh * pick(hs, kh, low)),
        low,
    ))
}

/// The four bounds (module doc).
fn bounds(fr: &BoardFrame, bay: &Bay, cov: &[Vec2], ends: &Ends, hs: (f64, f64), even: bool, seam: f64) -> [Bound; N] {
    let (mut cs0, mut cs1, mut cw0, mut cw1) = (f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY);
    for p in cov {
        (cs0, cs1, cw0, cw1) = (cs0.min(p.x), cs1.max(p.x), cw0.min(p.y), cw1.max(p.y));
    }
    let mut s0 = vec![Term::constant(cs0)];
    let mut s1 = vec![Term::constant(cs1)];
    if let Some(j) = &ends[0] {
        s0.push(joint_term(fr, j, hs, true));
    }
    if let Some(j) = &ends[1] {
        s1.push(joint_term(fr, j, hs, false));
    }
    let (mut lo, mut hi) = (vec![Term::constant(-BIG)], vec![Term::constant(BIG)]);
    for (t, low) in bay.sides.iter().filter_map(|f| side_term(fr, f, hs, seam)) {
        if low { lo.push(t) } else { hi.push(t) }
    }
    let (mut w0, mut w1) = (vec![Term::constant(cw0)], vec![Term::constant(cw1)]);
    w0.extend(lo.iter().copied());
    w1.extend(hi.iter().copied());
    if even {
        w0.extend(hi.iter().map(|t| t.neg()));
        w1.extend(lo.iter().map(|t| t.neg()));
    }
    [
        Bound { low: true, terms: s0 },
        Bound { low: false, terms: s1 },
        Bound { low: true, terms: w0 },
        Bound { low: false, terms: w1 },
    ]
}

/// Solves `x = k x + c` for the chosen terms (Gaussian elimination, partial pivots); `None` when singular.
fn solve(terms: &[Term; N]) -> Option<[f64; N]> {
    let mut m = [[0.0; N + 1]; N];
    for (i, (row, t)) in m.iter_mut().zip(terms).enumerate() {
        for (j, (cell, k)) in row.iter_mut().zip(t.k).enumerate() {
            *cell = f64::from(u8::from(i == j)) - k;
        }
        row[N] = t.c;
    }
    for col in 0..N {
        let piv = (col..N).max_by(|&a, &b| m[a][col].abs().total_cmp(&m[b][col].abs()))?;
        if m[piv][col].abs() < EPS {
            return None;
        }
        m.swap(col, piv);
        let pivot = m[col];
        for (r, row) in m.iter_mut().enumerate() {
            if r != col {
                let f = row[col] / pivot[col];
                for (cell, p) in row.iter_mut().zip(pivot).skip(col) {
                    *cell -= f * p;
                }
            }
        }
    }
    let mut x = [0.0; N];
    for (i, v) in x.iter_mut().enumerate() {
        *v = m[i][N] / m[i][i];
    }
    Some(x)
}

/// The board's window (module doc).
#[must_use]
pub fn window(
    fr: &BoardFrame,
    bay: &Bay,
    cov: &[Vec2],
    ends: &Ends,
    hs: (f64, f64),
    even: bool,
    rules: &DeckRules,
) -> Window {
    let b = bounds(fr, bay, cov, ends, hs, even, rules.seam_w);
    // The two-pass window: s from the cover's w range, then w from that s.
    let wide = [0.0, 0.0, b[W0].terms[0].c, b[W1].terms[0].c];
    let (s0, _) = b[S0].at(&wide);
    let (s1, _) = b[S1].at(&wide);
    let mut x = [s0, s1, 0.0, 0.0];
    x[W0] = b[W0].at(&x).0;
    x[W1] = b[W1].at(&x).0;
    let two = Window {
        s0: x[S0],
        s1: x[S1],
        w0: x[W0],
        w1: x[W1],
        exact: false,
    };
    let chosen: [Term; N] = std::array::from_fn(|i| b[i].terms[b[i].at(&x).1]);
    let Some(y) = solve(&chosen) else {
        return two;
    };
    let holds = (0..N).all(|i| (b[i].at(&y).0 - y[i]).abs() <= EPS * (1.0 + y[i].abs()));
    if !holds {
        return two;
    }
    Window {
        s0: y[S0],
        s1: y[S1],
        w0: y[W0],
        w1: y[W1],
        exact: true,
    }
}
