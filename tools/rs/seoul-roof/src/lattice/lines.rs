//! A lobe's lines (`seoul_roof_lattice.py`): its boundary chords ([`lobe_bounds`]), the towers' foci ([`focus`]), the
//! two rib families' pencils ([`pencil`]) at the rib step ([`rib_step`]), their crossings and the shingle courses'
//! step, gathered as [`LobeLines`] by [`lobe_lines`]; and the raised tiles' scatter ([`raised`]).
//!
//! Every float is the Python's own operations in its order, so the lines equal the Python's given the same Shell (the
//! oracle test, `tests/lattice_oracle.rs`).

use std::cmp::Ordering;
use std::f64::consts::PI;

use geom::Vec2;
use geom::pymath::dist;
use poly::locate::point_in_polygon;
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::{ShellData, ShellEdge};
use seoul_roofshell::consts::EPS;
use seoul_roofshell::plane::{ray_hit, unit2};
use seoul_roofshell::turn::ccw_from;
use seoul_roofshell::{ShellError, ShellEval};
use serde::{Deserialize, Serialize};

use crate::error::RoofError;
use crate::lattice::crossings::{Crossing, crossings};

/// The Python file assigning the boundary kinds' names (`tests/lattice_consts.rs` checks them).
pub const KIND_PY: &str = "studio/context/seoul_roof_geom.py";
/// The line of [`KIND_PY`] that assigns them.
pub const KIND_LINE: usize = 104;

/// `SPINE_KIND` (`seoul_roof_geom.py:104`): a spine's chord.
pub const SPINE_KIND: &str = "spine";
/// `TOWER_KIND` (`seoul_roof_geom.py:104`): a tower edge's chord.
pub const TOWER_KIND: &str = "tower";
/// `MOUTH_KIND` (`seoul_roof_geom.py:104`): a mouth's chord.
pub const MOUTH_KIND: &str = "mouth";
/// `RETURN_KIND` (`seoul_roof_geom.py:104`): a return's chord.
pub const RETURN_KIND: &str = "return";

/// What a lobe's boundary chord runs along.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum BoundKind {
    /// A spine, from the root out or back.
    Spine,
    /// A tower edge.
    Tower,
    /// The mouth.
    Mouth,
    /// The mouth's return, E to J.
    Return,
}

impl BoundKind {
    /// The kind as the Python names it (its `*_KIND`).
    #[must_use]
    pub const fn py_name(self) -> &'static str {
        match self {
            Self::Spine => SPINE_KIND,
            Self::Tower => TOWER_KIND,
            Self::Mouth => MOUTH_KIND,
            Self::Return => RETURN_KIND,
        }
    }
}

/// A boundary chord's kind and key (the spine's or tower's index, or the mouth's).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct BoundRef {
    /// The kind.
    pub kind: BoundKind,
    /// The key.
    pub key: usize,
}

/// One chord of a lobe's boundary (`_Bound`).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Bound {
    /// Its start, counter-clockwise round the lobe.
    pub a: Vec2,
    /// Its end.
    pub b: Vec2,
    /// What it runs along.
    pub of: BoundRef,
}

/// A rib or course line (`Line`): its lobe, the tower its pencil fans from, its index (1 next to the spine), its plan
/// ends and the boundary chords it enters and leaves the lobe by.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct Line {
    /// The lobe.
    pub lobe: usize,
    /// The tower its pencil fans from.
    pub tower: usize,
    /// Its index in the pencil, from 1.
    pub index: usize,
    /// Where it enters the lobe.
    pub a: Vec2,
    /// Where it leaves.
    pub b: Vec2,
    /// The chord it enters by.
    pub start: BoundRef,
    /// The chord it leaves by.
    pub end: BoundRef,
}

/// A lobe's lines (the design's `LobeLines`, node `roof.lines.l<k>`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct LobeLines {
    /// The lobe.
    pub lobe: usize,
    /// Its boundary, counter-clockwise.
    pub bounds: Vec<Bound>,
    /// The foci of its first and next towers.
    pub foci: [Vec2; 2],
    /// The rib families: its first tower's pencil, then its next tower's.
    pub families: [Vec<Line>; 2],
    /// The angle between neighbouring ribs of one family ([`rib_step`]).
    pub rib_step: f64,
    /// The angle between neighbouring shingle courses (the rib step over `COURSE_DIV`, so every `COURSE_DIV`-th
    /// course lies on a rib).
    pub course_step: f64,
    /// Every crossing of a first family rib with a second family one, in the Python's order.
    pub crossings: Vec<Crossing>,
}

/// `lobe_bounds(shell, k, per_mouth)`: lobe k's boundary, counter-clockwise: the root out along spine k, tower k's
/// edge to its left end, mouth k (and its return, E to J), the next tower's edge from its right end to its spine, back
/// to the root.
pub fn lobe_bounds(shell: &ShellData, k: usize, per_mouth: usize) -> Result<Vec<Bound>, RoofError> {
    let n = shell.edges.len();
    if k >= n {
        return Err(ShellError::Index { what: "lobe", index: k }.into());
    }
    let j = (k + 1) % n;
    let (fk, fj) = (shell.spine_foot(k)?, shell.spine_foot(j)?);
    let bound = |a: Vec2, b: Vec2, kind: BoundKind, key: usize| Bound {
        a,
        b,
        of: BoundRef { kind, key },
    };
    let (ak, aj) = (spine_angle(shell, k)?, spine_angle(shell, j)?);
    let (ek, ej) = (&edge(shell, k)?.chain, &edge(shell, j)?.chain);
    let mut left = vec![fk];
    left.extend(ek.iter().copied().filter(|&p| ccw_from(ak, shell.bearing(p)) < PI));
    let mut right: Vec<Vec2> = ej
        .iter()
        .copied()
        .filter(|&p| ccw_from(shell.bearing(p), aj) < PI)
        .collect();
    right.push(fj);
    let mut out = vec![bound(shell.root, fk, BoundKind::Spine, k)];
    let chords = |pts: &[Vec2]| -> Vec<(Vec2, Vec2)> {
        pts.windows(2)
            .map(|w| (w[0], w[1]))
            .filter(|&(a, b)| dist(a, b) > EPS)
            .collect()
    };
    out.extend(chords(&left).into_iter().map(|(a, b)| bound(a, b, BoundKind::Tower, k)));
    let m: Vec<Vec2> = shell.mouth(k, per_mouth)?.iter().map(|p| Vec2::new(p.x, p.y)).collect();
    out.extend(m.windows(2).map(|w| bound(w[0], w[1], BoundKind::Mouth, k)));
    if shell.return_edge(k).is_some() {
        let (Some(&last), Some(&j0)) = (m.last(), ej.first()) else {
            return Err(ShellError::NoSeats.into());
        };
        out.push(bound(last, j0, BoundKind::Return, k));
    }
    out.extend(
        chords(&right)
            .into_iter()
            .map(|(a, b)| bound(a, b, BoundKind::Tower, j)),
    );
    out.push(bound(fj, shell.root, BoundKind::Spine, j));
    Ok(out)
}

/// `focus(shell, i)`: tower i's focus, `focus_back` behind its spine spring along the spine's line.
pub fn focus(shell: &ShellData, i: usize) -> Result<Vec2, RoofError> {
    let sp = shell.spring_points(i)?.spine;
    let d = unit2(Vec2::new(sp.x - shell.root.x, sp.y - shell.root.y), "focus")?;
    let back = shell.params.focus_back;
    Ok(Vec2::new(sp.x + back * d.x, sp.y + back * d.y))
}

/// The Python's `<` on floats for a sort key: equal when either is NaN (no key here is).
fn py_cmp(a: f64, b: f64) -> Ordering {
    a.partial_cmp(&b).unwrap_or(Ordering::Equal)
}

/// The Python's order of `(t, _Bound)` tuples: by t, then the chord's a, b, kind name and key.
fn hit_order(x: &(f64, Bound), y: &(f64, Bound)) -> Ordering {
    let (bx, by) = (&x.1, &y.1);
    py_cmp(x.0, y.0)
        .then_with(|| py_cmp(bx.a.x, by.a.x))
        .then_with(|| py_cmp(bx.a.y, by.a.y))
        .then_with(|| py_cmp(bx.b.x, by.b.x))
        .then_with(|| py_cmp(bx.b.y, by.b.y))
        .then_with(|| bx.of.kind.py_name().cmp(by.of.kind.py_name()))
        .then_with(|| bx.of.key.cmp(&by.of.key))
}

/// A ray's first stretch inside a lobe: its entry and exit points and chords.
struct Clipped {
    p: Vec2,
    q: Vec2,
    enter: BoundRef,
    leave: BoundRef,
}

/// `_clip(bounds, o, d)`: the ray's first stretch inside the lobe, its hits sorted as the Python sorts them and the
/// first stretch longer than EPS whose middle lies inside.
fn clip(bounds: &[Bound], poly: &[Vec2], o: Vec2, d: Vec2) -> Option<Clipped> {
    let mut hits: Vec<(f64, Bound)> = bounds
        .iter()
        .filter_map(|b| ray_hit(o, d, b.a, b.b).map(|h| (h.0, *b)))
        .filter(|h| h.0 > EPS)
        .collect();
    hits.sort_by(hit_order);
    let at = |t: f64| Vec2::new(o.x + d.x * t, o.y + d.y * t);
    hits.windows(2).find_map(|w| {
        let ((t0, b0), (t1, b1)) = (w[0], w[1]);
        let mid = Vec2::new(o.x + d.x * (t0 + t1) / 2.0, o.y + d.y * (t0 + t1) / 2.0);
        (t1 - t0 > EPS && point_in_polygon(poly, mid)).then(|| Clipped {
            p: at(t0),
            q: at(t1),
            enter: b0.of,
            leave: b1.of,
        })
    })
}

/// `pencil(shell, lobe, tower, d_alpha, bounds)`: lobe `lobe`'s family fanning from tower `tower` (its first or next
/// tower), `d_alpha` apart: every ray from the focus whose first stretch inside the lobe enters by the tower's own edge
/// or, past it, by the lobe's return or mouth; the fan ends at the first ray entering otherwise.
pub fn pencil(
    shell: &ShellData,
    lobe: usize,
    tower: usize,
    d_alpha: f64,
    bounds: &[Bound],
) -> Result<Vec<Line>, RoofError> {
    let o = focus(shell, tower)?;
    let inward = spine_angle(shell, tower)? + PI;
    // The lobe lies counter-clockwise of its first spine, clockwise of the next.
    let sign = if tower == lobe { -1.0 } else { 1.0 };
    let entries = [
        BoundRef {
            kind: BoundKind::Tower,
            key: tower,
        },
        BoundRef {
            kind: BoundKind::Mouth,
            key: lobe,
        },
        BoundRef {
            kind: BoundKind::Return,
            key: lobe,
        },
    ];
    let poly: Vec<Vec2> = bounds.iter().map(|b| b.a).collect();
    let mut out = Vec::new();
    for k in 1..=shell.params.fan_max {
        let a = inward + sign * k as f64 * d_alpha;
        let Some(got) = clip(bounds, &poly, o, Vec2::new(a.cos(), a.sin())) else {
            break;
        };
        if !entries.contains(&got.enter) {
            break;
        }
        out.push(Line {
            lobe,
            tower,
            index: k,
            a: got.p,
            b: got.q,
            start: got.enter,
            end: got.leave,
        });
    }
    Ok(out)
}

/// `rib_step(params)`: the angle between neighbouring ribs of one family.
#[must_use]
pub fn rib_step(shell: &ShellData) -> f64 {
    shell.params.rib_pitch / shell.params.fan_ref
}

/// Lobe k's lines: its bounds (`EDGE_SAMPLES` chords per mouth), foci, both rib families (`ribs`), their crossings
/// and the course step.
pub fn lobe_lines(shell: &ShellData, k: usize) -> Result<LobeLines, RoofError> {
    let n = shell.edges.len();
    if k >= n {
        return Err(ShellError::Index { what: "lobe", index: k }.into());
    }
    let next = (k + 1) % n;
    let bounds = lobe_bounds(shell, k, RoofDims::EDGE_SAMPLES as usize)?;
    let step = rib_step(shell);
    let first = pencil(shell, k, k, step, &bounds)?;
    let second = pencil(shell, k, next, step, &bounds)?;
    let crossings = crossings(&first, &second);
    Ok(LobeLines {
        lobe: k,
        foci: [focus(shell, k)?, focus(shell, next)?],
        bounds,
        families: [first, second],
        rib_step: step,
        course_step: step / f64::from(RoofDims::COURSE_DIV),
        crossings,
    })
}

/// `raised(i, j, a, b, m)`: whether shingle cell (i, j) is a raised tile, the even scatter (`TILE_*`):
/// `(i a + j b) % m == 0`. `None` where the Python raises (m of 0) or the sum overflows.
#[must_use]
pub fn raised(i: i64, j: i64, a: i64, b: i64, m: i64) -> Option<bool> {
    let sum = i.checked_mul(a)?.checked_add(j.checked_mul(b)?)?;
    Some(sum.checked_rem_euclid(m)? == 0)
}

/// Tower i's spine bearing (`seats[i].spine_angle`, the truss's angle).
fn spine_angle(shell: &ShellData, i: usize) -> Result<f64, RoofError> {
    shell
        .seats
        .get(i)
        .map(|s| s.truss.angle)
        .ok_or(ShellError::Index { what: "seat", index: i }.into())
}

/// Tower i's edge.
fn edge(shell: &ShellData, i: usize) -> Result<&ShellEdge, RoofError> {
    shell.edges.get(i).ok_or(
        ShellError::Index {
            what: "tower edge",
            index: i,
        }
        .into(),
    )
}
