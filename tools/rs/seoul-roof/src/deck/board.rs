//! One board's coordinates (`seoul_roof_deck_board.py`): its frame ([`BoardFrame`]) and its points as (s, w) along and
//! across it at a height h over its plane, the bay's cover mapped into them on its conservative lines ([`map`]), its
//! region in its window ([`region`]) and S's stray from its plane over it ([`strays`]).
//!
//! Intent 2 (b3, ca18934e2): a clip crossing on a line of constant s or w takes the line's own value ([`clip_sw`]), and a
//! slice reads an edge's end at its own s as that end's w ([`at_s`]), exactly, with no tolerance.

use geom::{Vec2, Vec3};
use poly::locate::point_in_polygon;
use seoul_roofshell::consts::EPS;
use seoul_roofshell::{ShellData, ShellEval};
use serde::{Deserialize, Serialize};

use crate::deck::bays::{Bay, POLY_MIN};
use crate::deck::consts::{DeckRules, FIT_GRID, MITER_MIN_DEG};
use crate::deck::cover::{CoverPoint, Face2};
use crate::deck::window::{Window, window};
use crate::error::RoofError;

/// A board's frame (`Frame`): S's point at its plan centre, along the run in S's tangent plane, across (`n x t`), and
/// S's normal.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct BoardFrame {
    /// The origin.
    pub o: Vec3,
    /// Along the run.
    pub t: Vec3,
    /// Across.
    pub b: Vec3,
    /// The normal.
    pub n: Vec3,
}

impl BoardFrame {
    /// The point at board coordinates (s, w), h over the plane (`_plan`).
    #[must_use]
    pub fn at(&self, s: f64, w: f64, h: f64) -> Vec3 {
        self.o + self.t * s + self.b * w + self.n * h
    }

    /// The board coordinates of the point over plan `p` at height `h` over the plane (`_to_sw`).
    #[must_use]
    pub fn to_sw(&self, p: Vec2, h: f64) -> Vec2 {
        let (rx, ry) = (p.x - self.o.x - h * self.n.x, p.y - self.o.y - h * self.n.y);
        let det = self.t.x * self.b.y - self.t.y * self.b.x;
        Vec2::new(
            (rx * self.b.y - ry * self.b.x) / det,
            (self.t.x * ry - self.t.y * rx) / det,
        )
    }
}

/// A half-plane in board coordinates: `a s + b w + c >= 0` inside (`Line3`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SwLine {
    /// The s coefficient.
    pub a: f64,
    /// The w coefficient.
    pub b: f64,
    /// The constant.
    pub c: f64,
}

impl SwLine {
    /// The line's value at `p`.
    #[must_use]
    pub fn at(&self, p: Vec2) -> f64 {
        self.a * p.x + self.b * p.y + self.c
    }
}

/// A point on two boards' shared end line and the unit normal of the plane they butt about (`Joint`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Joint {
    /// The point.
    pub q: Vec3,
    /// The normal.
    pub m: Vec3,
}

/// A board's two ends' joints (`Ends`): none at a run's ends.
pub type Ends = [Option<Joint>; 2];

/// A plumb face as a half-plane holding the board's points at both heights `h0` and `h1` `FACE_SET` inside it
/// (`_face_line`).
fn face_line(fr: &BoardFrame, f: &Face2, (h0, h1): (f64, f64), face_set: f64) -> SwLine {
    let (a, b, mn) = (f.m.dot(fr.t.plan()), f.m.dot(fr.b.plan()), f.m.dot(fr.n.plan()));
    let c = f.m.dot(fr.o.plan() - f.q) + (h0 * mn).min(h1 * mn) - face_set;
    SwLine { a, b, c }
}

/// Where two lines meet; `None` when they are closer to parallel than [`MITER_MIN_DEG`] (`_meet_sw`).
fn meet_sw(l0: &SwLine, l1: &SwLine) -> Option<Vec2> {
    let den = l0.a * l1.b - l1.a * l0.b;
    let (n0, n1) = (l0.a.hypot(l0.b), l1.a.hypot(l1.b));
    if den.abs() < MITER_MIN_DEG.to_radians().sin() * n0 * n1 {
        return None;
    }
    Some(Vec2::new(
        (l0.b * l1.c - l1.b * l0.c) / den,
        (l1.a * l0.c - l0.a * l1.c) / den,
    ))
}

/// `p` moved square onto the line (`_onto`).
fn onto(p: Vec2, l: &SwLine) -> Vec2 {
    let nn = l.a * l.a + l.b * l.b;
    if nn < EPS {
        return p;
    }
    let k = l.at(p) / nn;
    Vec2::new(p.x - l.a * k, p.y - l.b * k)
}

/// The bay's cover in board coordinates (`_map`): each face edge on its conservative line (both heights inside), each
/// clip edge through its mapped ends; the corners where consecutive lines meet.
#[must_use]
pub fn map(fr: &BoardFrame, poly: &[CoverPoint], hs: (f64, f64), rules: &DeckRules) -> Vec<Vec2> {
    let n = poly.len();
    let pts: Vec<Vec2> = poly.iter().map(|c| fr.to_sw(c.p, hs.0)).collect();
    let lines: Vec<SwLine> = (0..n)
        .map(|i| match &poly[i].face {
            Some(f) => face_line(fr, f, hs, rules.face_set()),
            None => {
                let (p, q) = (pts[i], pts[(i + 1) % n]);
                let (dx, dy) = (q.x - p.x, q.y - p.y);
                SwLine {
                    a: -dy,
                    b: dx,
                    c: dy * p.x - dx * p.y,
                }
            }
        })
        .collect();
    (0..n)
        .map(|i| {
            let l = &lines[i];
            let got = if l.a.hypot(l.b) > EPS {
                meet_sw(&lines[(i + n - 1) % n], l)
            } else {
                None
            };
            got.unwrap_or_else(|| onto(pts[i], l))
        })
        .collect()
}

/// The polygon's part on the line's inside (`_clip_sw`); a crossing on a line of constant s or w takes the line's own
/// value there (module doc).
#[must_use]
pub fn clip_sw(pts: &[Vec2], l: &SwLine) -> Vec<Vec2> {
    let n = pts.len();
    let mut out = Vec::with_capacity(n + 1);
    for (i, &p) in pts.iter().enumerate() {
        let q = pts[(i + 1) % n];
        let (fp, fq) = (l.at(p), l.at(q));
        if fp >= 0.0 {
            out.push(p);
        }
        if (fp >= 0.0) != (fq >= 0.0) {
            let k = fp / (fp - fq);
            let mut x = Vec2::new(p.x + (q.x - p.x) * k, p.y + (q.y - p.y) * k);
            if l.b == 0.0 {
                x.x = -l.c / l.a;
            }
            if l.a == 0.0 {
                x.y = -l.c / l.b;
            }
            out.push(x);
        }
    }
    out
}

/// The edge `p q`'s w at `s`: an end's own w at that end's s, so two edges meeting at a corner meet there exactly
/// (`_at_s`).
#[must_use]
pub fn at_s(p: Vec2, q: Vec2, s: f64) -> f64 {
    if s == p.x {
        return p.y;
    }
    if s == q.x {
        return q.y;
    }
    p.y + (q.y - p.y) * (s - p.x) / (q.x - p.x)
}

/// A board's region (`_region`): the bay's cover mapped at heights `hs`, cut to its window; `None` when it holds no
/// board. The window and whether it is the closed form's ([`window`]).
pub fn region(
    fr: &BoardFrame,
    bay: &Bay,
    ends: &Ends,
    hs: (f64, f64),
    even: bool,
    rules: &DeckRules,
) -> Option<(Vec<Vec2>, Window)> {
    let mut cov = map(fr, &bay.poly, hs, rules);
    if cov.len() < POLY_MIN {
        return None;
    }
    let win = window(fr, bay, &cov, ends, hs, even, rules);
    let least = rules.slice_min();
    if win.s1 - win.s0 < least || win.w1 - win.w0 < least {
        return None;
    }
    let cuts = [
        SwLine {
            a: 1.0,
            b: 0.0,
            c: -win.s0,
        },
        SwLine {
            a: -1.0,
            b: 0.0,
            c: win.s1,
        },
        SwLine {
            a: 0.0,
            b: 1.0,
            c: -win.w0,
        },
        SwLine {
            a: 0.0,
            b: -1.0,
            c: win.w1,
        },
    ];
    for l in &cuts {
        cov = clip_sw(&cov, l);
        if cov.len() < POLY_MIN {
            return None;
        }
    }
    Some((cov, win))
}

/// `p` moved `step` toward `c` (a grid point on the region's edge counts as inside it) (`_toward`).
fn toward(p: Vec2, c: Vec2, step: f64) -> Vec2 {
    let d = (c - p).length();
    if d < step { p } else { p + (c - p) * (step / d) }
}

/// S's height over the board's plane along its normal at (s, w) (`_stray`).
fn stray(shell: &ShellData, fr: &BoardFrame, s: f64, w: f64) -> Result<f64, RoofError> {
    let x = fr.at(s, w, 0.0);
    Ok((shell.point(x.plan())? - x).dot(fr.n))
}

/// S's strays over a board (`_strays`).
#[derive(Clone, Debug, PartialEq)]
pub struct Strays {
    /// S's height over the plane at the region's corners and the grid points inside it, each with its s.
    pub at: Vec<(f64, f64)>,
    /// S's sharpest bend over the grid (its second differences along s and w, per stud squared).
    pub bend: f64,
}

/// S's strays over the region (`_strays`), on a [`FIT_GRID`] grid over its extents.
pub fn strays(shell: &ShellData, fr: &BoardFrame, region: &[Vec2], rules: &DeckRules) -> Result<Strays, RoofError> {
    let (mut s0, mut s1, mut w0, mut w1) = (f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY);
    for p in region {
        (s0, s1, w0, w1) = (s0.min(p.x), s1.max(p.x), w0.min(p.y), w1.max(p.y));
    }
    let g = FIT_GRID as f64;
    let (hs, hw) = ((s1 - s0) / g, (w1 - w0) / g);
    let mut grid = vec![[0.0; FIT_GRID + 1]; FIT_GRID + 1];
    for (i, row) in grid.iter_mut().enumerate() {
        for (j, v) in row.iter_mut().enumerate() {
            *v = stray(shell, fr, s0 + hs * i as f64, w0 + hw * j as f64)?;
        }
    }
    let mut at = Vec::with_capacity(region.len() + grid.len() * grid.len());
    for p in region {
        at.push((p.x, stray(shell, fr, p.x, p.y)?));
    }
    let k = region.len() as f64;
    let mid = region.iter().fold(Vec2::ZERO, |a, p| a + *p) * (1.0 / k);
    for (i, row) in grid.iter().enumerate() {
        for (j, v) in row.iter().enumerate() {
            let p = Vec2::new(s0 + hs * i as f64, w0 + hw * j as f64);
            if point_in_polygon(region, toward(p, mid, rules.fit_tol())) {
                at.push((p.x, *v));
            }
        }
    }
    let mut bend: f64 = 0.0;
    for i in 1..FIT_GRID {
        for (j, row) in grid.iter().enumerate() {
            if hs > EPS {
                bend = bend.max((grid[i - 1][j] - 2.0 * grid[i][j] + grid[i + 1][j]).abs() / (hs * hs));
            }
            if hw > EPS {
                bend = bend.max((row[i - 1] - 2.0 * row[i] + row[i + 1]).abs() / (hw * hw));
            }
        }
    }
    Ok(Strays { at, bend })
}
