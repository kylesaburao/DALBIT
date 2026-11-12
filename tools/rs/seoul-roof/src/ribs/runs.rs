//! A rib's runs (`Builder.rib_line`, `span`, `hub_cut`, `rib_face`, `hole` and `second_runs` in
//! `seoul_roof_ribs_layout.py`): its line between its members' inner faces, cut back where its section reaches into a
//! spine it passes or the crown hub's clearance ([`span`]); and a second family rib's runs, its span less the holes
//! where it meets a first family rib ([`hole`], [`second_runs`]), each run ending at a member's face or a first family
//! rib's side face. A side face is built from the first family rib's frames only (design rule B6: never its built
//! solids), so the frames stay acyclic.

use geom::Vec2;
use geom::pymath::{dist, hypot};
use seoul_roofshell::{ShellData, ShellEval};

use crate::error::RoofError;
use crate::joint::wedge::RunFrame;
use crate::joint::{at, py_max, py_min};
use crate::lattice::lines::{BoundKind, BoundRef, Line};
use crate::ribs::face::{Face, FaceKind, Plane};
use crate::ribs::members::Members;
use crate::ribs::rib::{PARALLEL, RibLine, RibRules, SPINE_PASSES, frame_of, interval, rib_side, unit};
use crate::ribs::stations::Run;

/// Whether `a < b` (the Python's `not a < b` is its negation, true for a NaN too).
fn below(a: f64, b: f64) -> bool {
    a.partial_cmp(&b) == Some(std::cmp::Ordering::Less)
}

/// A rib's line with its members' faces (`rib_line`); `pos` its place in its family's lines.
pub fn rib_line(members: &Members, family: u32, pos: usize, line: &Line) -> Result<RibLine, RoofError> {
    let d = seoul_roofshell::plane::unit2(line.b - line.a, "a rib line")?;
    let inside = Vec2::new((line.a.x + line.b.x) / 2.0, (line.a.y + line.b.y) / 2.0);
    Ok(RibLine {
        lobe: line.lobe,
        family,
        pos,
        line: *line,
        d,
        length: dist(line.a, line.b),
        start: members.face(line.start, line.a, inside)?,
        end: members.face(line.end, line.b, inside)?,
    })
}

/// The plan parameter where the line `a + s d` crosses a plumb face's plane (`_plan_hit`).
fn plan_hit(a: Vec2, d: Vec2, plane: &Plane) -> Result<f64, RoofError> {
    let den = d.x * plane.m.x + d.y * plane.m.y;
    if den.abs() < PARALLEL {
        return Err(RoofError::Rib("a rib runs parallel to the face it ends at"));
    }
    Ok(((plane.q.x - a.x) * plane.m.x + (plane.q.y - a.y) * plane.m.y) / den)
}

/// A rib's span: its run's ends and the faces they stop at.
#[derive(Clone, Debug, PartialEq)]
pub struct Span {
    /// Where it starts.
    pub s0: f64,
    /// Where it ends.
    pub s1: f64,
    /// The face its start stops at.
    pub start: Face,
    /// The face its end stops at.
    pub end: Face,
}

/// A rib's run between its members' inner faces, cut back where its section reaches into a spine it passes (that end
/// then stops at the spine's face) and kept off the crown hub (`span`).
pub fn span(sh: &ShellData, rules: &RibRules, members: &Members, r: &RibLine) -> Result<Span, RoofError> {
    let mut s0 = plan_hit(r.line.a, r.d, &r.start.near)?;
    let mut s1 = plan_hit(r.line.a, r.d, &r.end.near)?;
    let (mut f0, mut f1) = (r.start.clone(), r.end.clone());
    for (j, (&a, sec)) in members.angles.iter().zip(&members.spines).enumerate() {
        let (u, p) = (Vec2::new(a.cos(), a.sin()), Vec2::new(-a.sin(), a.cos()));
        let rel = Vec2::new(r.line.a.x - sh.root.x, r.line.a.y - sh.root.y);
        let (g0, g1) = (rel.x * p.x + rel.y * p.y, r.d.x * p.x + r.d.y * p.y);
        let (x0, x1) = (rel.x * u.x + rel.y * u.y, r.d.x * u.x + r.d.y * u.y);
        let foot = *members.feet.get(j).ok_or(RoofError::Rib("a spine with no foot"))?;
        let reach = dist(sh.root, foot);
        let mut lim = sec.w / 2.0 + rules.sec.w / 2.0;
        let mut got = None;
        for _ in 0..SPINE_PASSES {
            let (lo, hi) = interval(g0, g1, lim);
            let (xl, xh) = interval(x0 - reach / 2.0, x1, reach / 2.0);
            let (lo, hi) = (py_max(lo, xl), py_min(hi, xh));
            if !below(lo, hi) || hi <= s0 || lo >= s1 {
                got = None;
                break;
            }
            got = Some((lo, hi));
            let at_s = py_min(py_max(if lo <= s0 { hi } else { lo }, s0), s1);
            let f = frame_of(sh, r.xy(at_s), r.xy(py_min(at_s + rules.sec.w, r.length)))?;
            lim = sec.w / 2.0 + rib_side(&f, rules.sec, p.at_z(0.0));
        }
        let Some((lo, hi)) = got else { continue };
        let graze = members.spine_face(j, r.xy((s0 + s1) / 2.0))?;
        let spine = BoundRef {
            kind: BoundKind::Spine,
            key: j,
        };
        if lo <= s0 && hi < s1 {
            (s0, f0) = (hi, graze);
        } else if hi >= s1 && lo > s0 && r.line.end != spine {
            (s1, f1) = (lo, graze);
        }
    }
    hub_cut(
        sh,
        rules,
        r,
        Span {
            s0,
            s1,
            start: f0,
            end: f1,
        },
    )
}

/// A run kept `HUB_CLEAR` off the root: an end inside it stops at the plane square to the root's ray, tangent to
/// that circle (`hub_cut`).
fn hub_cut(sh: &ShellData, rules: &RibRules, r: &RibLine, sp: Span) -> Result<Span, RoofError> {
    let mut sp = sp;
    let rel = Vec2::new(r.line.a.x - sh.root.x, r.line.a.y - sh.root.y);
    let along = rel.x * r.d.x + rel.y * r.d.y;
    let miss = hypot(rel.x - along * r.d.x, rel.y - along * r.d.y);
    let reach = rules.hub_clear + rules.sec.w / 2.0 + rules.sec.h;
    if miss >= reach {
        return Ok(sp);
    }
    let half = (reach * reach - miss * miss).sqrt();
    let (lo, hi) = (-along - half, -along + half);
    for (cut, low) in [(hi, true), (lo, false)] {
        let (s0, s1) = (sp.s0, sp.s1);
        if (low && lo <= s0 && s0 < hi && hi < s1) || (!low && s0 < lo && lo < s1 && s1 <= hi) {
            let x = r.xy(cut);
            let m = unit((x - sh.root).at_z(0.0), "a hub cut")?;
            let face = Face {
                near: Plane {
                    q: at(sh.root.at_z(0.0), &[(m, rules.hub_clear)]),
                    m,
                },
                far: None,
                kind: FaceKind::Hub,
                key: 0,
                more: Vec::new(),
                solids: Vec::new(),
                sides: Vec::new(),
            };
            if low {
                (sp.s0, sp.start) = (cut, face);
            } else {
                (sp.s1, sp.end) = (cut, face);
            }
        }
    }
    Ok(sp)
}

/// A first family rib's laid pieces: each piece's stations along its line and its frame.
pub type RibPieces = [(f64, f64, RunFrame)];

/// A first family rib's side faces over its parameters `a0..a1` (its pieces there, else S's frame at the middle), on
/// its left in plan (`side` 1) or its right (-1): planes only (`rib_face`, module doc).
pub fn rib_face(
    sh: &ShellData,
    rules: &RibRules,
    first: &RibLine,
    pieces: &RibPieces,
    (a0, a1): (f64, f64),
    side: f64,
) -> Result<Face, RoofError> {
    let mut frames: Vec<RunFrame> = pieces
        .iter()
        .filter(|(s0, s1, _)| *s0 <= a1 && *s1 >= a0)
        .map(|(_, _, f)| *f)
        .collect();
    if frames.is_empty() {
        let xy = first.xy((a0 + a1) / 2.0);
        let (n, t, b) = sh.frame(xy, first.d)?;
        frames.push(RunFrame {
            o: sh.point(xy)?,
            t,
            up: n,
            b,
            length: 0.0,
        });
    }
    let across = Vec2::new(-first.d.y * side, first.d.x * side);
    let planes: Vec<Plane> = frames
        .iter()
        .map(|f| {
            let m = f.b
                * if f.b.x * across.x + f.b.y * across.y >= 0.0 {
                    1.0
                } else {
                    -1.0
                };
            Plane {
                q: at(f.o, &[(m, rules.sec.w / 2.0)]),
                m,
            }
        })
        .collect();
    Ok(Face {
        near: planes[0],
        far: None,
        kind: FaceKind::Rib,
        key: first.pos,
        more: planes[1..].to_vec(),
        solids: Vec::new(),
        sides: planes,
    })
}

/// Where a second family rib meets a first family rib: its parameters (h0, h1) and the first rib's side faces it stops
/// at either side; `None` when they stay apart (`hole`).
pub type Hole = (f64, f64, Face, Face);

/// `hole(r, first, extent)`: the second's centre line within `RIB_W / 2 (1 + |cos|)` of the first's, measured in S's
/// tangent plane square to the first rib, over the first's built range and slack.
pub fn hole(
    sh: &ShellData,
    rules: &RibRules,
    r: &RibLine,
    first: &RibLine,
    pieces: &RibPieces,
    (a0, a1): (f64, f64),
) -> Result<Option<Hole>, RoofError> {
    let fd = first.d;
    let rel = Vec2::new(r.line.a.x - first.line.a.x, r.line.a.y - first.line.a.y);
    let g0 = fd.x * rel.y - fd.y * rel.x;
    let g1 = fd.x * r.d.y - fd.y * r.d.x;
    let (x0, x1) = (rel.x * fd.x + rel.y * fd.y, r.d.x * fd.x + r.d.y * fd.y);
    let near = if g1.abs() > PARALLEL { -g0 / g1 } else { f64::INFINITY };
    let xy = r.xy(py_min(py_max(near, 0.0), r.length));
    let grad = sh.gradient(xy)?;
    let k = grad.y * fd.x - grad.x * fd.y;
    let stretch = (1.0 + k * k).sqrt();
    let (lo, hi) = interval(g0, g1, rules.sec.w / 2.0 * (1.0 + x1.abs()) / stretch);
    let (xl, xh) = interval(x0 - (a0 + a1) / 2.0, x1, (a1 - a0) / 2.0 + rules.slack);
    let (lo, hi) = (py_max(lo, xl), py_min(hi, xh));
    if !below(lo, hi) {
        return Ok(None);
    }
    let sides = if lo < near && near < hi {
        if g1 > 0.0 { (-1.0, 1.0) } else { (1.0, -1.0) }
    } else {
        let g = g0 + g1 * (lo + hi) / 2.0;
        let s = if g >= 0.0 { 1.0 } else { -1.0 };
        (s, s)
    };
    let (e0, e1) = (x0 + lo * x1, x0 + hi * x1);
    let range = if e1 < e0 { (e1, e0) } else { (e0, e1) };
    Ok(Some((
        lo,
        hi,
        rib_face(sh, rules, first, pieces, range, sides.0)?,
        rib_face(sh, rules, first, pieces, range, sides.1)?,
    )))
}

/// A second family rib's runs: its span less its holes, each run ending at a member's face or a first family rib's
/// side face; a hole within `slack` of a run's end adds its face's planes to that end's (`second_runs`).
#[must_use]
pub fn second_runs(rules: &RibRules, sp: &Span, holes: &[Hole]) -> Vec<Run> {
    let mut holes: Vec<&Hole> = holes.iter().collect();
    holes.sort_by(|a, b| a.0.total_cmp(&b.0));
    let mut runs = Vec::new();
    let (mut s, mut face) = (sp.s0, sp.start.clone());
    let mut end = sp.end.clone();
    for (h0, h1, f0, f1) in holes {
        let (h0, h1) = (*h0, *h1);
        if h0 >= sp.s1 + rules.slack {
            break;
        }
        if h1 <= s - rules.slack {
            continue;
        }
        if h0 >= sp.s1 {
            end = end.merged(f0);
        } else if h0 > s {
            runs.push(run(s, h0, face, f0.clone()));
            (s, face) = (h1, f1.clone());
        } else if h1 > s {
            (s, face) = (h1, f1.clone().merged(&face));
        } else {
            face = face.merged(f1);
        }
    }
    if s < sp.s1 {
        runs.push(run(s, sp.s1, face, end));
    }
    runs
}

fn run(a: f64, b: f64, start: Face, end: Face) -> Run {
    Run {
        a,
        b,
        start: Some(start),
        end: Some(end),
        inner: Vec::new(),
    }
}
