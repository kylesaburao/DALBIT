//! The arrival run (`seoul_roof_edges_return.py`): the arrival mouth's beam and its level return to the next tower's
//! edge, laid as one run so the beam and its light line turn at E as at the mouth's other stations.
//!
//! For mouth k with a return [E, J], A its first tower and B the one it lands on: the mouth is laid from A's spring on
//! `Shell.mouth`'s stations less the one next to E; at E it meets the return on a level station (E's edge point
//! offset `EDGE_W / 2` inward, mitred, at the return's axis height). The mouth's far end is a meeting end: a springer
//! (two bronze wedges, no plate) its last oak length rises from. The return is one level length from the station to
//! J, its end plate cut parallel to the member face it lands on, with an oak fill between the plate and the length's
//! square end. The light line runs on unbroken from the mouth under the springer (its knee) and on under the return.

use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::mouth::StationJoint;
use seoul_core::facts::shell::ShellData;
use seoul_core::facts::tower_key::TowerKey;
use seoul_roofshell::plane::stage_side;
use seoul_roofshell::slides::{self, Shoes};
use seoul_roofshell::{ShellEval, Side};

use crate::edges::consts::{END_PLATE_T, EdgeKit, LIGHT_PITCH};
use crate::edges::error::{EdgesError, Result};
use crate::edges::frames::{BeamEnd, Cut, Role, Wedge, end, end_face, seat_key};
use crate::edges::line::strips;
use crate::edges::mouth::{Mouth, heights, joints, lengths, mitre, nearest};
use crate::edges::uplights::{housing, uplights, wall_shoes};
use crate::edges::vecs::{UP, dist, dot, flat, left, plan0, unit, unit2, up_of};
use crate::names::rows::{model, tower_model};

/// The return's plan (`Return`): fields as [`Mouth`]'s, its ends the plate at J alone, its joints the station at E.
#[derive(Clone, Debug, PartialEq)]
pub struct Return {
    /// The mouth it closes.
    pub k: usize,
    /// Its model's name.
    pub name: String,
    /// The tower it lands on.
    pub tower: TowerKey,
    /// The end plate at J.
    pub end: BeamEnd,
    /// Its one oak length's axis ends, from E.
    pub length: [Vec3; 2],
    /// The station at E.
    pub joint: StationJoint,
    /// The light line under it.
    pub strips: Vec<[Vec3; 2]>,
    /// The glow wedges and pads closing the line's bend at E.
    pub fills: Vec<Wedge>,
    /// Its length's middle along the axis from the station at E.
    pub at: f64,
    /// Whether its strip carries a line light (`lit`).
    pub lit: Vec<usize>,
    /// The housings' axis ends.
    pub uplights: Vec<[Vec3; 2]>,
    /// Along the axis, the station at E to the plate's end face.
    pub span: f64,
}

/// `_root`: the return's end at J, cut parallel to the member face it lands on (square to the return without one):
/// the end face's centre the cut's middle at the deck line less half `EDGE_H`, its direction the cut's normal into
/// the beam, the plate `END_PLATE_T` thick along it and the oak fill to the length's square end, where it starts (the
/// rows leave the fill out under `COPLANAR_SET`, [`Cut::step`]).
pub fn root(s: &ShellData, k: usize, tower: TowerKey, deck: f64) -> Result<BeamEnd> {
    let [e, j] = s.return_edge(k).ok_or(EdgesError::NoReturn(k))?;
    let (outer, inner) = s.return_cut(k, RoofDims::EDGE_W)?;
    let d = unit2(e - j, "a return")?;
    let inward = stage_side(j, d, s.root);
    let n = s.return_face(k).map_or(d, |f| f.normal);
    let reach = END_PLATE_T / (d.x * n.x + d.y * n.y);
    let (o2, i2) = (outer + d * reach, inner + d * reach);
    let at = [0.0, (inner.x - outer.x) * d.x + (inner.y - outer.y) * d.y];
    let (near, far) = if at[0] <= at[1] { (o2, i2) } else { (i2, o2) };
    let step = (at[1] - at[0]).abs();
    let square = near + d * step;
    let z = deck - RoofDims::EDGE_H / 2.0;
    let mid = Vec2::new((outer.x + inner.x) / 2.0, (outer.y + inner.y) / 2.0);
    let ahead = at[0].max(at[1]) - (at[0] + at[1]) / 2.0 + reach;
    let face = flat(mid, z);
    Ok(BeamEnd {
        tower,
        role: Role::EdgeR,
        face,
        dir: n,
        inward,
        plate: [face, flat(mid + n * END_PLATE_T, z)],
        wedges: Vec::new(),
        start: flat(mid + d * ahead, z),
        cut: Some(Cut {
            plate: vec![outer, inner, i2, o2],
            fill: vec![near, square, far],
            step,
        }),
    })
}

/// `_springer`: the mouth's far end on the level station `at`: its level end square to `back` (into the mouth), `pull`
/// along from the station, and behind it the springer, [`end`]'s two wedges and rising length with no plate (handed the
/// face `END_PLATE_T` nearer the station, so its plate's inner face is this level end). Returns the meeting end (its
/// face the station, its plate collapsed onto it) and the station `nxt` moved into the springer's vertical plane.
fn springer(tower: TowerKey, at: Vec3, back: Vec2, reference: Vec2, nxt: Vec3, pull: f64) -> Result<(BeamEnd, Vec3)> {
    let (w, h) = (RoofDims::EDGE_W, RoofDims::EDGE_H);
    let lf = left(back);
    let inward = if lf.x * reference.x + lf.y * reference.y > 0.0 {
        lf
    } else {
        Vec2::new(back.y, -back.x)
    };
    let reach = pull - END_PLATE_T;
    let edge = Vec3::new(
        at.x + back.x * reach - inward.x * w / 2.0,
        at.y + back.y * reach - inward.y * w / 2.0,
        at.z + h / 2.0,
    );
    let (mut frame, station) = end(tower, Role::Meet, edge, back, reference, nxt)?;
    frame.face = at;
    frame.plate = [at, at];
    Ok((frame, station))
}

/// `_knee`: the light line's axis points under a springer: where the line's axis under the wedges (`LINE_REVEAL`
/// lower than `EDGE_H / 2` over their underside) meets the length's axis and the level end's.
fn knee(e: &BeamEnd, reveal: f64) -> Result<[Vec3; 2]> {
    let [w0, w1] = e.wedges.as_slice() else {
        return Err(EdgesError::ZeroLength("a springer's wedges"));
    };
    let (a, b, top) = (w0.f, w1.f, w0.u);
    let slope = up_of(unit(b - a, "a springer's underside")?)?;
    let rise = unit(top - b, "a springer's rising face")?;
    let half = RoofDims::EDGE_H / 2.0;
    let under = half - reveal;
    let meet = |p: Vec3, hp: f64, q: Vec3, hq: f64, at: Vec3| -> Vec3 {
        let c = dot(p, q);
        at + (p * ((hp - c * hq) / (1.0 - c * c)) + q * ((hq - c * hp) / (1.0 - c * c)))
    };
    Ok([meet(rise, half, slope, under, b), meet(UP, half, slope, under, a)])
}

/// The arrival run (`_Run`): the mouth's axis to its springer at E, the level station there and the return's root.
struct Run {
    axis: Vec<Vec3>,
    first: BeamEnd,
    meet: BeamEnd,
    root: BeamEnd,
    station: Vec3,
    joint: StationJoint,
    pull: f64,
    line: Vec<Vec3>,
}

/// `_run`.
fn run(s: &ShellData, k: usize, kit: &EdgeKit) -> Result<Run> {
    let nxt = (k + 1) % s.seats.len();
    let (a_key, b_key) = (seat_key(s, k)?, seat_key(s, nxt)?);
    let [_, j_pt] = s.return_edge(k).ok_or(EdgesError::NoReturn(k))?;
    let deck = s.seats[nxt].deck_z;
    let mut pts = s.mouth(k, RoofDims::EDGE_SAMPLES as usize)?;
    if pts.len() < 5 {
        return Err(EdgesError::ZeroLength("an arrival mouth of fewer than four chords"));
    }
    pts.remove(pts.len() - 2);
    let n = pts.len() - 1;
    let mut line: Vec<Vec2> = pts.iter().map(|p| p.plan()).collect();
    line.push(j_pt);
    let normals = line
        .windows(2)
        .map(|w| Ok(left(unit2(w[1] - w[0], "a mouth's chord")?)))
        .collect::<Result<Vec<_>>>()?;
    let mut off = line.clone();
    for i in 1..=n {
        let mt = mitre(&normals, i);
        off[i] = Vec2::new(
            line[i].x + mt.x * RoofDims::EDGE_W / 2.0,
            line[i].y + mt.y * RoofDims::EDGE_W / 2.0,
        );
    }
    let at = flat(off[n], deck - RoofDims::EDGE_H / 2.0);
    let root = root(s, k, b_key, deck)?;
    let back = unit2(off[n - 1] - off[n], "the arrival's last chord")?;
    let (pulls, turn) = joints(&[at + flat(back, 0.0), at, root.start])?;
    let joint = turn.into_iter().next().ok_or(EdgesError::NoReturn(k))?;
    let level_end = at + flat(back, 0.0) * pulls[1];
    let da = s.mouth_dir(k, Side::Left)?;
    let z = heights(
        &pts,
        &off[..=n],
        (end_face(pts[0], da, normals[0]).face, level_end),
        RoofDims::EDGE_H,
    );
    let (first, s1) = end(a_key, Role::EdgeL, pts[0], da, normals[0], flat(off[1], z[1]))?;
    let (meet, s2) = springer(b_key, at, back, normals[n - 1], flat(off[n - 1], z[n - 1]), pulls[1])?;
    let mut axis = vec![first.start, s1];
    axis.extend((2..n - 1).map(|i| flat(off[i], z[i])));
    axis.extend([s2, meet.start]);
    let mut light = axis[..axis.len() - 1].to_vec();
    light.extend(knee(&meet, kit.line_reveal())?);
    light.extend([at, root.start]);
    Ok(Run {
        axis,
        first,
        meet,
        root,
        station: at,
        joint,
        pull: pulls[1],
        line: light,
    })
}

/// `arrival`: mouth k and its return, laid as one run.
pub fn arrival(s: &ShellData, k: usize, shoes: &Shoes, kit: &EdgeKit) -> Result<(Mouth, Return)> {
    let r = run(s, k, kit)?;
    let (pulls, mouth_joints) = joints(&r.axis)?;
    let mut all = lengths(&r.axis, &pulls)?;
    let u = unit(r.root.start - r.station, "the return")?;
    let length = [r.station + u * r.pull, r.root.start];
    all.push(length);
    let (strip_list, fills) = strips(&r.line, &all, kit)?;
    all.pop();
    let e = r.line.len() - 2;
    let (mouth_fills, ret_fills): (Vec<_>, Vec<_>) = fills.into_iter().partition(|(j, _)| *j < e);
    let mouth = mouth_part(
        s,
        k,
        &r,
        (all, mouth_joints),
        (strip_list[..e].to_vec(), mouth_fills),
        shoes,
        kit,
    )?;
    let span = dist(plan0(r.station), plan0(r.root.face));
    let at = dist(r.station, (length[0] + length[1]) * 0.5);
    let ret = Return {
        k,
        name: tower_model(model::RETURN, &[r.root.tower]),
        tower: r.root.tower,
        end: r.root,
        length,
        joint: r.joint,
        strips: strip_list[e..].to_vec(),
        fills: ret_fills.into_iter().map(|(_, w)| w).collect(),
        at,
        lit: nearest(&[at], span, LIGHT_PITCH, 0..1),
        uplights: ups(length, span)?,
        span,
    };
    Ok((mouth, ret))
}

/// `_ups`: the return's housings, n = total / `UPLIGHT_PITCH` rounded (at least one), at (q + 1/2) L / n along its
/// length.
fn ups(length: [Vec3; 2], total: f64) -> Result<Vec<[Vec3; 2]>> {
    let span = dist(length[0], length[1]);
    let n = (total / RoofDims::UPLIGHT_PITCH).round_ties_even().max(1.0) as usize;
    (0..n)
        .map(|q| housing(length, (q as f64 + 0.5) * span / n as f64 - span / 2.0))
        .collect()
}

/// `_mouth_part`: the run's mouth part, its lights, uplights and the wall's shoes on its own run from A's end face to
/// the station at E (the plain mouth's rules).
fn mouth_part(
    s: &ShellData,
    k: usize,
    r: &Run,
    (lengths, joints): (Vec<[Vec3; 2]>, Vec<StationJoint>),
    (strips, fills): (Vec<[Vec3; 2]>, Vec<(usize, Wedge)>),
    shoes: &Shoes,
    kit: &EdgeKit,
) -> Result<Mouth> {
    let mut beam = vec![r.first.face];
    beam.extend(r.axis.iter().copied());
    beam.push(r.meet.face);
    let marks = slides::marks(&beam[1..]);
    let total = marks[marks.len() - 1] + END_PLATE_T;
    let at: Vec<f64> = (0..lengths.len())
        .map(|j| END_PLATE_T + (marks[j] + marks[j + 1]) / 2.0)
        .collect();
    let lit = nearest(&at, total, LIGHT_PITCH, 0..lengths.len());
    let wall = wall_shoes(s, &beam, shoes, kit);
    let name = tower_model(model::MOUTH, &[r.first.tower, r.meet.tower]);
    let picks = nearest(&at, total, RoofDims::UPLIGHT_PITCH, 1..lengths.len() - 1);
    let (uplights, windows) = uplights(&name, (&beam, &lengths), &picks, &wall.1, kit.line_reveal())?;
    Ok(Mouth {
        k,
        name,
        ends: [r.first.clone(), r.meet.clone()],
        lengths,
        joints,
        strips,
        fills: fills.into_iter().map(|(_, w)| w).collect(),
        at,
        lit,
        uplights,
        length: total,
        shoes: wall.0,
        windows,
        beam,
    })
}
