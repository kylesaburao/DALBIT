//! A stretch's plates as one chain of chords (`seoul_roof_skin._refine`, `_chain`, `_folds`, `_joints`): the cuts
//! refined for S's sagitta, each plate's centre line between joint points over the strip's centre so neighbours meet
//! in line, a joint the joints gate reads as turned made a fold, and each head joint opened by its end faces' overhang
//! and JOINT_HAIR, its widest opening recorded.

use geom::{Vec2, Vec3};
use seoul_core::consts::RoofDims;

use crate::error::RoofError;
use crate::skin::consts::{EPS, SAG_MIN_PIECE};
use crate::skin::laying::{Gap, Lay, LayOut};
use crate::skin::piece::{PieceEnds, end_xs, piece};
use crate::skin::plate::{Plate, Xz, chord, framed, joint_point, plate, sagitta};
use crate::skin::stretch::{Cut, Ends};
use crate::skin::strip::Strip;

/// A cell's two head rays (None at a strip's end or a split).
pub type CellRays = (Option<i64>, Option<i64>);

/// A refined cut: its t, its head ray and the cell of the piece it ends.
pub type Refined = (f64, Option<i64>, CellRays);

/// A shingle before it is written: its plate, x range and across half-width, and its cell.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Spec {
    /// The plate.
    pub pl: Plate,
    /// Its start x.
    pub x0: f64,
    /// Its end x.
    pub x1: f64,
    /// Its across half-width.
    pub hz: f64,
    /// Its cell.
    pub cell: CellRays,
    /// How far it lifted along its normal (decision 5; its end tapers and corner fill take it too).
    pub lift: f64,
}

/// `_refine(lay, strip, cuts)`: every cut with its piece's cell, pieces bisected (to SAG_MIN_PIECE) while S's sagitta
/// along them passes SAG_MAX.
pub fn refine(lay: &Lay, strip: &Strip, cuts: &[Cut]) -> Result<Vec<Refined>, RoofError> {
    let Some(&(t_first, j_first)) = cuts.first() else {
        return Ok(Vec::new());
    };
    let mut out = vec![(t_first, j_first, (None, None))];
    for w in cuts.windows(2) {
        let ((ta, ja), (tb, jb)) = (w[0], w[1]);
        let mut stack = vec![(ta, tb)];
        while let Some((a, b)) = stack.pop() {
            let sag = plate(lay.shell, strip.point(a)?, strip.point(b)?, 0.0, strip.half(b)?)?.sag;
            if sag > lay.rules.sag_max() && b - a > 2.0 * SAG_MIN_PIECE {
                stack.push(((a + b) / 2.0, b));
                stack.push((a, (a + b) / 2.0));
                continue;
            }
            #[allow(clippy::float_cmp)]
            let j = if b == tb { jb } else { None };
            out.push((b, j, (ja, jb)));
        }
    }
    Ok(out)
}

/// `_half_width(strip, ext)`: a plate's plan half-width over its stretch: the strip's at the stretch's wider end, or
/// on a lifted strip or a split half at its narrower end.
fn half_width(strip: &Strip, ext: (f64, f64)) -> Result<f64, RoofError> {
    let t = if strip.lift > 0.0 || !strip.whole {
        ext.0.min(ext.1)
    } else {
        ext.0.max(ext.1)
    };
    strip.half(t)
}

/// `_joint_raise(strip, sag_a, sag_b)`: on a high course the larger rise, on a low one their mean.
fn joint_raise(strip: &Strip, a: f64, b: f64) -> f64 {
    if strip.lift > 0.0 { a.max(b) } else { (a + b) / 2.0 }
}

/// `_reach(lay, strip, ends, ts, at_ends)`: the piece's stretch (its own, and every short end triangle beyond it at
/// the strip's ends) and which ends taper, judged on the plate fitted over its own stretch.
fn reach(
    lay: &Lay,
    strip: &Strip,
    ends: &Ends,
    ts: (f64, f64),
    at_ends: [bool; 2],
) -> Result<((f64, f64), [bool; 2]), RoofError> {
    let mut ext = [ts.0, ts.1];
    let mut tapers = [false, false];
    let hp = strip.half(ts.1)?;
    let pl = plate(
        lay.shell,
        strip.point(ts.0)?,
        strip.point(ts.1)?,
        lay.rules.mid(strip.lift),
        hp,
    )?;
    let zs = [
        pl.side(ends[0][0]) * pl.half_across(hp),
        pl.side(ends[1][0]) * pl.half_across(hp),
    ];
    for at in 0..2 {
        if !at_ends[at] {
            continue;
        }
        let xs = end_xs(&pl, ends, zs, at);
        if (xs[0] - xs[1]).abs() > lay.rules.end_max() {
            tapers[at] = true;
        } else {
            let (r0, r1) = (strip.t_of(ends[0][at])?, strip.t_of(ends[1][at])?);
            ext[at] = if at == 0 { r0.min(r1) } else { r0.max(r1) };
        }
    }
    Ok(((ext[0], ext[1]), tapers))
}

/// `_chain(lay, strip, ends, cuts, t0)`: a stretch's plates as one chain of chords (module doc); the end wedges and
/// tapers go to `out` as each piece is made.
pub fn chain(
    lay: &Lay,
    out: &mut LayOut,
    strip: &Strip,
    ends: &Ends,
    cuts: &[Refined],
    t0: f64,
) -> Result<Vec<Spec>, RoofError> {
    let last = cuts.len().saturating_sub(2);
    let mut pieces = Vec::new();
    for (n, w) in cuts.windows(2).enumerate() {
        let at_ends = [n == 0 && t0 > strip.t_min, n == last];
        let (ext, tapers) = reach(lay, strip, ends, (w[0].0, w[1].0), at_ends)?;
        pieces.push((ext, at_ends, tapers, w[1].2));
    }
    let (Some(first), Some(end)) = (pieces.first(), pieces.last()) else {
        return Ok(Vec::new());
    };
    let c = lay.rules.mid(strip.lift);
    let mut sags = Vec::with_capacity(pieces.len());
    let mut hps = Vec::with_capacity(pieces.len());
    for (ext, ..) in &pieces {
        let hp = half_width(strip, *ext)?;
        sags.push(sagitta(lay.shell, strip.point(ext.0)?, strip.point(ext.1)?, hp)?);
        hps.push(hp);
    }
    let fitted = |ext: (f64, f64)| -> Result<Plate, RoofError> {
        plate(
            lay.shell,
            strip.point(ext.0)?,
            strip.point(ext.1)?,
            c,
            half_width(strip, ext)?,
        )
    };
    let (pf, pe) = (fitted(first.0)?, fitted(end.0)?);
    let mut joints = vec![pf.o - pf.x * pf.half];
    for n in 1..pieces.len() {
        let raise = joint_raise(strip, sags[n - 1], sags[n]);
        joints.push(joint_point(lay.shell, strip.point(pieces[n].0.0)?, c, raise)?);
    }
    joints.push(pe.o + pe.x * pe.half);
    let (plates, lifts) = lifted(lay, &joints, &hps)?;
    let mut specs = Vec::with_capacity(pieces.len());
    for (n, w) in cuts.windows(2).enumerate() {
        let (_, at_ends, tapers, cell) = pieces[n];
        let pl = plates[n];
        let frame = (pl, pl.half_across(hps[n]));
        let end = PieceEnds {
            at_ends,
            tapers,
            lift: lifts[n],
        };
        specs.push(piece(lay, out, strip, ends, frame, (w[0].0, w[1].0), end, cell)?);
    }
    Ok(specs)
}

/// The chain's plates through its joints, folded (`_folds`), each with its lift: laid once, then, when a plate must
/// lift (`Lay::lift`, decision 5), each joint raised by the larger need of its two plates (over the vertical, each
/// plate's need along its normal) and the chain laid once more from the raised joints.
fn lifted(lay: &Lay, joints: &[Vec3], hps: &[f64]) -> Result<(Vec<Plate>, Vec<f64>), RoofError> {
    let lay_once = |js: &[Vec3]| -> Result<Vec<Plate>, RoofError> {
        let mut js = js.to_vec();
        let mut plates = Vec::with_capacity(hps.len());
        for (n, hp) in hps.iter().enumerate() {
            plates.push(chord(lay.shell, js[n], js[n + 1], *hp)?);
        }
        folds(lay, &mut js, &mut plates, hps)?;
        Ok(plates)
    };
    let plates = lay_once(joints)?;
    let Some(lifter) = lay.lift else {
        let none = vec![0.0; plates.len()];
        return Ok((plates, none));
    };
    let mut needs = Vec::with_capacity(plates.len());
    for (pl, hp) in plates.iter().zip(hps) {
        needs.push(lifter.need(pl, pl.half_across(*hp))?);
    }
    if needs.iter().all(|&l| l <= 0.0) {
        return Ok((plates, needs));
    }
    let up = |n: usize| plates.get(n).map_or(0.0, |pl| needs[n] / pl.y.z);
    let raised: Vec<Vec3> = joints
        .iter()
        .enumerate()
        .map(|(k, j)| *j + Vec3::new(0.0, 0.0, up(k.wrapping_sub(1)).max(up(k))))
        .collect();
    Ok((lay_once(&raised)?, needs))
}

/// `_half_along(pl, hz, t, u)`: a plate box's half extent along u (the joints gate's halfAlong).
fn half_along(pl: &Plate, hz: f64, t: f64, u: Vec3) -> f64 {
    pl.x.dot(u).abs() * pl.half + pl.y.dot(u).abs() * t / 2.0 + pl.z.dot(u).abs() * hz
}

/// `_reads_turned(a, b, hz, t)`: whether the joints gate reads two chained plates as turned rather than straight on.
fn reads_turned(lay: &Lay, a: &Plate, b: &Plate, hz: (f64, f64), t: f64) -> bool {
    let cr = a.x.cross(b.x);
    let sn = cr.length();
    if sn < EPS || (a.half / hz.0).min(b.half / hz.1) < lay.rules.joint_aspect {
        return false;
    }
    let n = cr * (1.0 / sn);
    let wide = half_along(a, hz.0, t, n.cross(a.x)).max(half_along(b, hz.1, t, n.cross(b.x)));
    wide * sn > lay.rules.joint_tol * (1.0 + a.x.dot(b.x).abs())
}

/// `_folds(lay, joints, plates, hps)`: each joint the gate reads as turned made a fold, in place: both plates take one
/// across axis and the joint point moves sideways into their common plane. A plate folded at its start keeps that
/// frame at its end.
fn folds(lay: &Lay, joints: &mut [Vec3], plates: &mut [Plate], hps: &[f64]) -> Result<(), RoofError> {
    let t = RoofDims::SHINGLE_T;
    let mut last = 0;
    for k in 1..plates.len() {
        let (a, b) = (plates[k - 1], plates[k]);
        let hz = (a.half_across(hps[k - 1]), b.half_across(hps[k]));
        if (last == k - 1 && k > 1) || !reads_turned(lay, &a, &b, hz, t) {
            continue;
        }
        let (ja, jb) = (joints[k - 1], joints[k + 1]);
        let span = (jb - ja).normalise()?;
        let z = a.z + b.z;
        let z = (z - span * z.dot(span)).normalise()?;
        joints[k] = joints[k] - z * (joints[k] - ja).dot(z);
        plates[k - 1] = framed(&a, ja, joints[k], z)?;
        plates[k] = framed(&b, joints[k], jb, z)?;
        last = k;
    }
    Ok(())
}

/// `_overhang(a, b, t)`: how far b's end face, turned a little from a's, reaches back along a's x past its centre.
fn overhang(a: &Spec, b: &Spec, t: f64) -> f64 {
    t / 2.0 * b.pl.y.dot(a.pl.x).abs() + b.hz * b.pl.z.dot(a.pl.x).abs()
}

/// `_reaches(a, b, t)`: how far each of a's end corners reaches past b's start face and each of b's start corners back
/// past a's end face (negative: short of it).
#[must_use]
pub fn reaches(a: &Spec, b: &Spec, t: f64) -> Vec<f64> {
    let (sa, sb) = (a.pl.at(Xz::new(a.x1, 0.0)), b.pl.at(Xz::new(b.x0, 0.0)));
    let mut out = Vec::with_capacity(8);
    for zs in [-1.0, 1.0] {
        for ys in [-t / 2.0, t / 2.0] {
            let pa = a.pl.at(Xz::new(a.x1, zs * a.hz)) + a.pl.y * ys;
            let pb = b.pl.at(Xz::new(b.x0, zs * b.hz)) + b.pl.y * ys;
            out.push((pa - sb).dot(b.pl.x));
            out.push(-(pb - sa).dot(a.pl.x));
        }
    }
    out
}

/// `_joints(lay, specs)`: each head joint opened at its joint point by the mean of its end faces' overhang and
/// JOINT_HAIR more, shared between the two ends; each joint's opening at its farther corners is recorded in `out`.
pub fn joints(lay: &Lay, out: &mut LayOut, specs: &[Spec]) -> Vec<Spec> {
    let mut s = specs.to_vec();
    let t = RoofDims::SHINGLE_T;
    for k in 0..s.len().saturating_sub(1) {
        let (a, b) = (s[k], s[k + 1]);
        let open = ((overhang(&a, &b, t) + overhang(&b, &a, t)) / 2.0 + lay.rules.joint_hair()) / 2.0;
        s[k].x1 = a.x1 - open;
        s[k + 1].x0 = b.x0 + open;
        let at: Vec2 = s[k].pl.plan(Xz::new(s[k].x1, 0.0));
        let widest = reaches(&s[k], &s[k + 1], t).into_iter().fold(f64::INFINITY, f64::min);
        out.gaps.push(Gap { opening: -widest, at });
    }
    s
}
