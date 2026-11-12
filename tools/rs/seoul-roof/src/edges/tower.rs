//! A tower edge (`seoul_roof_edges._tower` and its helpers; decision 6: the one shipped variant, its spine gap from
//! the spine curve): the oak edge along the tower, `TOWER_EDGE_W` in from the roof's edge and `TOWER_EDGE_H` deep, a
//! mitred quad per chord ([`chords`]) clipped by the run's cut planes, from the mouths' end plates to the spine's oak
//! sides less `JOINT_REVEAL`, with uplights along its inner face. Decision 1: no fin trims it.

use geom::pymath::{degrees, dist};
use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::SpineCurve;
use seoul_core::facts::mouth::EndFrame;
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_roofshell::ShellEval;
use seoul_roofshell::plane::stage_side;

use crate::edges::chords::chords;
use crate::edges::clip::{CutPlane, band, clip, clip_segment};
use crate::edges::consts::{EdgeKit, JOINT_REVEAL, UPLIGHT_D, UPLIGHT_H, UPLIGHT_LIFT, UPLIGHT_W};
use crate::edges::error::{EdgesError, Result};
use crate::edges::vecs::{left, unit2};
use crate::names::rows::{model, tower_model};

/// One run of a tower edge (`EdgeRun`): its convex plan pieces, its inner face chord by chord and its housings
/// (centre, yaw in degrees).
#[derive(Clone, Debug, PartialEq)]
pub struct EdgeRun {
    /// The convex pieces, CCW.
    pub quads: Vec<Vec<Vec2>>,
    /// The inner face, chord by chord.
    pub inner: Vec<[Vec2; 2]>,
    /// The housings: centre (plan) and yaw.
    pub uplights: Vec<(Vec2, f64)>,
}

/// A tower edge's plan (`TowerEdge`).
#[derive(Clone, Debug, PartialEq)]
pub struct TowerEdge {
    /// The tower's index in the shell's order.
    pub i: usize,
    /// The tower.
    pub tower: TowerKey,
    /// Its model's name.
    pub name: String,
    /// Its underside.
    pub z0: f64,
    /// Its top (the seat's deck line).
    pub z1: f64,
    /// Its two runs, either side of the spine.
    pub runs: Vec<EdgeRun>,
    /// How far either side of the spine's line it stops.
    pub gap: f64,
}

/// `_extended`: the chain run on past each end along its end chord, far enough that the band's inner side crosses
/// the end plate's plane there (`ends`: the right end's direction, then the left's).
fn extended(chain: &[Vec2], ends: [Vec2; 2], w: f64) -> Result<Vec<Vec2>> {
    let n = chain.len();
    if n < 2 {
        return Err(EdgesError::ZeroLength("a tower edge"));
    }
    let mut out = chain.to_vec();
    for (k, dir) in ends.into_iter().enumerate() {
        let (a, b) = if k == 0 {
            (chain[1], chain[0])
        } else {
            (chain[n - 2], chain[n - 1])
        };
        let c = unit2(b - a, "a tower edge's end chord")?;
        let cos_g = (c.x * dir.x + c.y * dir.y).abs();
        let reach = w + w * (1.0 - cos_g * cos_g).max(0.0).sqrt() / cos_g;
        let p = Vec2::new(b.x + c.x * reach, b.y + c.y * reach);
        if k == 0 {
            out.insert(0, p);
        } else {
            out.push(p);
        }
    }
    Ok(out)
}

/// `_run`: the band's stretch on the kept side of each cut plane, its convex pieces (a sliver under `JOINT_TOL`
/// squared in area left out) and its inner side, with its housings.
fn run(quads: &[Vec<Vec2>], sides: &[[Vec2; 2]], cuts: &[CutPlane], kit: &EdgeKit) -> Result<EdgeRun> {
    let mut pieces = Vec::new();
    let mut inner = Vec::new();
    for (q, &ab) in quads.iter().zip(sides) {
        let mut poly = q.clone();
        let mut seg = Some(ab);
        for &c in cuts {
            poly = if poly.len() >= 3 {
                clip(&poly, c, kit.joint_tol)
            } else {
                Vec::new()
            };
            seg = clip_segment(seg, c);
        }
        if poly.len() >= 3 && poly::polygon::signed_area(&poly).abs() > kit.joint_tol * kit.joint_tol {
            pieces.push(poly);
        }
        inner.extend(seg);
    }
    if pieces.is_empty() {
        return Err(EdgesError::EmptyRun);
    }
    let uplights = edge_uplights(&inner, kit)?;
    Ok(EdgeRun {
        quads: pieces,
        inner,
        uplights,
    })
}

/// `_edge_uplights`: housings on the run's inner face, about `UPLIGHT_PITCH` apart, each held inside one straight
/// stretch (`COPLANAR_SET` off its ends).
fn edge_uplights(inner: &[[Vec2; 2]], kit: &EdgeKit) -> Result<Vec<(Vec2, f64)>> {
    let mut run = vec![0.0];
    for [a, b] in inner {
        run.push(run[run.len() - 1] + dist(*a, *b));
    }
    let total = run[run.len() - 1];
    let half = UPLIGHT_W / 2.0 + kit.coplanar_set;
    let usable: Vec<usize> = (0..inner.len())
        .filter(|&j| run[j + 1] - run[j] >= 2.0 * half)
        .collect();
    if usable.is_empty() {
        return Ok(Vec::new());
    }
    let n = (total / RoofDims::UPLIGHT_PITCH).round_ties_even().max(1.0) as usize;
    let mut out = Vec::with_capacity(n);
    for q in 0..n {
        let target = (q as f64 + 0.5) * total / n as f64;
        let key = |s: usize| 0.0_f64.max(run[s] - target).max(target - run[s + 1]);
        let mut j = usable[0];
        for &s in &usable[1..] {
            if key(s) < key(j) {
                j = s;
            }
        }
        let t = (run[j] + half).max((run[j + 1] - half).min(target)) - run[j];
        let [a, b] = inner[j];
        let d = unit2(b - a, "a tower edge's inner face")?;
        let nrm = left(d);
        out.push((
            Vec2::new(
                a.x + d.x * t + nrm.x * UPLIGHT_D / 2.0,
                a.y + d.y * t + nrm.y * UPLIGHT_D / 2.0,
            ),
            degrees(d.y.atan2(d.x)),
        ));
    }
    Ok(out)
}

/// Mouth k's return lands on tower i.
fn landed(s: &ShellData, i: usize) -> Option<usize> {
    let n = s.seats.len();
    let k = (i + n - 1) % n;
    s.return_edge(k).map(|_| k)
}

/// `_right_cut`: the plane the tower edge starts on at tower i's right end: the arriving mouth's end plate's outer
/// face; where a return lands on the tower, the return's inner side face (the edge leaves J along the member it lands
/// on, into the stage's side of the return, and dies into that face).
fn right_cut(s: &ShellData, i: usize, right: &EndFrame, chain: &[Vec2]) -> Result<CutPlane> {
    let face = right.point.plan();
    let Some(k) = landed(s, i) else {
        return Ok((face, Vec2::new(-right.dir.x, -right.dir.y)));
    };
    let [e, j] = s.return_edge(k).ok_or(EdgesError::NoReturn(k))?;
    let inward = stage_side(j, unit2(e - j, "a return")?, s.root);
    let (Some(&c0), Some(&c1)) = (chain.first(), chain.get(1)) else {
        return Err(EdgesError::ZeroLength("a tower edge"));
    };
    let c = unit2(c1 - c0, "a tower edge's first chord")?;
    if c.x * inward.x + c.y * inward.y <= 0.0 {
        return Err(EdgesError::ReturnOutside(right.tower));
    }
    let half = RoofDims::EDGE_W / 2.0;
    Ok((Vec2::new(face.x + inward.x * half, face.y + inward.y * half), inward))
}

/// `_spine_gap`: how far the tower edge stops either side of its spine's line: the spine's oak side (half its curve's
/// section width) plus `JOINT_REVEAL`.
#[must_use]
pub fn spine_gap(curve: &SpineCurve) -> f64 {
    curve.section.w / 2.0 + JOINT_REVEAL
}

/// `_tower`: tower i's edge from its end frames (`[left, right]`, `end_frames`' entry) and its spine curve.
pub fn tower_edge(
    s: &ShellData,
    i: usize,
    frames: &[EndFrame; 2],
    curve: &SpineCurve,
    kit: &EdgeKit,
) -> Result<TowerEdge> {
    let seat = s.seats.get(i).ok_or(EdgesError::Index("a seat", i))?;
    let [left_end, right_end] = frames;
    let edge = s.tower_edge(i)?;
    let w = RoofDims::TOWER_EDGE_W;
    let chain = extended(&chords(&edge)?, [right_end.dir, left_end.dir], w)?;
    let (quads, sides) = band(&chain, w)?;
    let foot = s.spine_foot(i)?;
    let ccw = left(unit2(foot - s.root, "a spine's line")?);
    let gap = spine_gap(curve);
    let gap_r = Vec2::new(foot.x - ccw.x * gap, foot.y - ccw.y * gap);
    let gap_l = Vec2::new(foot.x + ccw.x * gap, foot.y + ccw.y * gap);
    let cut_r = right_cut(s, i, right_end, &edge)?;
    let minus = |v: Vec2| Vec2::new(-v.x, -v.y);
    let runs = vec![
        run(&quads, &sides, &[cut_r, (gap_r, minus(ccw))], kit)?,
        run(
            &quads,
            &sides,
            &[(gap_l, ccw), (left_end.point.plan(), minus(left_end.dir))],
            kit,
        )?,
    ];
    Ok(TowerEdge {
        i,
        tower: seat.key,
        name: tower_model(model::TOWER_EDGE, &[seat.key]),
        z0: seat.deck_z - RoofDims::TOWER_EDGE_H,
        z1: seat.deck_z,
        runs,
        gap,
    })
}

/// A housing's plan centre lifted to its row centre's height over the edge's underside.
#[must_use]
pub fn housing_centre(t: &TowerEdge, c: Vec2) -> Vec3 {
    Vec3::new(c.x, c.y, t.z0 + UPLIGHT_LIFT + UPLIGHT_H / 2.0)
}
