//! The guards' ends (the plan's section 6 item 4: guards at every edge players can reach). The study's two glass guards
//! (html line 1239: glass, a rail and a kerb, 323 long on the opening's axis) stop short of the legs: past each end a
//! gap opens between the guard and the first of SKY GATE's solids on its line (the leg's glass, set back from the
//! leg's inner face), and through it the ledge beyond the guard, which ends in the tower's face, is reachable. The game
//! closes each gap with the guard's own three pieces, in their finishes, from the guard's end to that solid. A solid
//! counts when it stands from the floor (its foot within a riser of the kerb's) to the rail's top.
//!
//! With the sky car's gate (`game::skycar::ParkGate`), the gated guard's three study pieces' lowered rows are each
//! parted at the gate ([`gate_split`]): from the guard's west end to the gate and from the gate to its east end, with
//! the lowering's section and set-back. The study is not cut, so the closers still stand at the guard's ends as
//! without the gate.
//!
//! The closing rail and kerb, over and under the glass that reaches through them, stop a set (`Kit.Detail.COPLANAR_SET`)
//! short of both ends (the glass runs the whole gap, so it closes it), and the closing kerb stands a set over the
//! guard's foot, where the forecourt paving's underside lies, so no face of a closer lies in another finish's plane
//! ("No z-fighting").

use super::ParkValues;
use super::pieces::{ParkBox, box_row, tag};
use crate::{FacadeError, Result};
use geom::Vec3;
use geom::frame::{Frame, RowAngles};

use crate::game::GameRow;
use crate::game::ceiling::finish;
use crate::game::skycar::ParkGate;
use crate::lower::Placement;
use crate::lower::boxes::study_boxes;
use crate::lower::limits::EPS;
use crate::names::{Builder, Mat};
use crate::study::park::site;
use crate::study::{PieceTag, Prim, Tower};

use super::WALK_FLAGS;

/// The guard's pieces and their finishes: the glass (`Kit.SeoulTowers.Finish.TowerGuardGlass`, the study's `bglass`),
/// the rail (`TowerAccentMetalSkyGate`, its `sig` on SKY GATE) and the kerb (`TowerSteel`, its `dark`) (the plan's
/// section 12).
pub const PIECES: [(Mat, &str); 3] = [
    (Mat::Bglass, "K:SeoulTowers.TowerGuardGlass"),
    (Mat::SigRail, "K:SeoulTowers.TowerAccentMetalSkyGate"),
    (Mat::Dark, "K:SeoulTowers.TowerSteel"),
];
/// The guard runs along the study's x (html line 1239: 351 along x on the axis, each at its z).
const ALONG: usize = 0;
/// Across it: the study's z.
const ACROSS: usize = 2;
/// The study's up.
const UP: usize = 1;
/// Why [`gate_split`] fails: the gate's ends lie at or past a gated guard run's own, which would leave a run with no
/// length or a negative one.
pub const GATE_PAST_RUN: &str = "the sky car's gate reaches past the end of a gated guard run";

/// The closing pieces at both ends of every guard in `boxes`, reaching to SKY GATE's solids in `t`.
pub fn closers(place: &Placement, t: &Tower, boxes: &[ParkBox], v: &ParkValues) -> Result<Vec<GameRow>> {
    let guards: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::GUARDS).collect();
    let mut out = Vec::new();
    for glass in guards.iter().filter(|b| b.mat == Mat::Bglass) {
        let line = glass.centre()[ACROSS];
        // The guard's pieces on this line, and its height band: the kerb's foot to the rail's top.
        let set: Vec<&&ParkBox> = guards
            .iter()
            .filter(|b| (b.centre()[ACROSS] - line).abs() <= EPS)
            .collect();
        let foot = set.iter().map(|b| b.lo[UP]).fold(f64::INFINITY, f64::min);
        let top = set.iter().map(|b| b.top()).fold(f64::NEG_INFINITY, f64::max);
        for (end, outward) in [(glass.lo[ALONG], -1.0), (glass.hi[ALONG], 1.0)] {
            let Some(wall) = nearest(t, line, end, outward, [foot + v.riser, top]) else {
                continue;
            };
            if (wall - end).abs() <= EPS {
                continue;
            }
            for (mat, key) in PIECES {
                let Some(piece) = set.iter().find(|b| b.mat == mat) else {
                    continue;
                };
                let (mut lo, mut hi) = (piece.lo, piece.hi);
                (lo[ALONG], hi[ALONG]) = (end.min(wall), end.max(wall));
                if mat != Mat::Bglass {
                    lo[ALONG] += v.lobby.set;
                    hi[ALONG] -= v.lobby.set;
                }
                if mat == Mat::Dark {
                    lo[UP] += v.lobby.set;
                }
                let row = box_row(place, lo, hi, finish(key)?, tag(site::GUARDS, out.len()));
                out.push(GameRow {
                    part: row,
                    flags: WALK_FLAGS,
                    name: None,
                });
            }
        }
    }
    Ok(out)
}

/// Along the line at study z `line`, from `end` going `outward` (-1 or +1 along x), where the first of SKY GATE's own
/// solids standing through `band` (study y: from below its low end to above its high end) begins; `None` when none
/// does.
fn nearest(t: &Tower, line: f64, end: f64, outward: f64, band: [f64; 2]) -> Option<f64> {
    let stands = |y0: f64, y1: f64| y0 <= band[0] && y1 >= band[1];
    let mut hits: Vec<f64> = Vec::new();
    for p in &t.prims {
        if let Prim::Prism { pb, y0, y1, tag, .. } = p
            && tag.builder != Builder::Park
            && stands(*y0, *y1)
        {
            let mut inside = false;
            for i in 0..pb.len() {
                let (a, b) = (pb[i], pb[(i + 1) % pb.len()]);
                if (a[1] > line) != (b[1] > line) && end < a[0] + (line - a[1]) / (b[1] - a[1]) * (b[0] - a[0]) {
                    inside = !inside;
                }
            }
            if inside {
                return Some(end);
            }
            for i in 0..pb.len() {
                let (a, b) = (pb[i], pb[(i + 1) % pb.len()]);
                if (a[1] - line) * (b[1] - line) <= 0.0 && (a[1] - b[1]).abs() > EPS {
                    hits.push(a[0] + (line - a[1]) / (b[1] - a[1]) * (b[0] - a[0]));
                }
            }
        }
    }
    for b in study_boxes(t).iter().filter(|b| b.tag.builder != Builder::Park) {
        let half = |k: usize| (0..3).map(|c| b.m[c * 4 + k].abs()).sum::<f64>() / 2.0;
        let mid = |k: usize| b.m[12 + k];
        if stands(mid(UP) - half(UP), mid(UP) + half(UP)) && (mid(ACROSS) - line).abs() <= half(ACROSS) {
            hits.push(mid(ALONG) - outward * half(ALONG));
        }
    }
    hits.into_iter()
        .filter(|x| (x - end) * outward >= -EPS)
        .min_by(|a, b| ((a - end) * outward).total_cmp(&((b - end) * outward)))
}

/// The gated guard's study pieces ([`ParkGate::on_line`]): its glass, rail and kerb.
pub fn gated(boxes: &[ParkBox], gate: &ParkGate) -> Vec<PieceTag> {
    boxes
        .iter()
        .filter(|b| b.site() == site::GUARDS && gate.on_line(b.centre()[ACROSS]))
        .map(|b| b.tag)
        .collect()
}

/// Each lowered row of the gated guard's pieces in `rows` parted at the gate (module doc), in place, the west run
/// then the east: the glass to the posts' centres, the rail a set (`set`) short of them inside the posts, the kerb to
/// the gate's stone blocks ([`ParkGate::kerb`]). The rows keep their lowering's section and set-back; only their length
/// along the guard changes. A gate whose ends reach a run's own is an error ([`GATE_PAST_RUN`]).
pub fn gate_split(
    rows: &mut Vec<GameRow>,
    gated: &[PieceTag],
    place: &Placement,
    gate: &ParkGate,
    set: f64,
) -> Result<()> {
    let along = place.vector([1.0, 0.0, 0.0]);
    let origin = place.point([0.0, 0.0, 0.0]);
    let (glass, rail) = (finish(PIECES[0].1)?, finish(PIECES[1].1)?);
    let mut out = Vec::with_capacity(rows.len());
    for row in rows.drain(..) {
        if !gated.contains(&row.part.tag) {
            out.push(row);
            continue;
        }
        let p = &row.part;
        let [yaw, pitch, roll] = p.angles;
        let axes = Frame::from_row(p.centre, RowAngles { yaw, pitch, roll }).axes();
        let size = [p.size.x, p.size.y, p.size.z];
        let k = (0..3)
            .max_by(|a, b| axes[*a].dot(along).abs().total_cmp(&axes[*b].dot(along).abs()))
            .unwrap_or(0);
        let c = (p.centre - origin).dot(along);
        let (x0, x1) = (c - size[k] / 2.0, c + size[k] / 2.0);
        let ends = if p.finish == glass {
            gate.x
        } else if p.finish == rail {
            [gate.x[0] - set, gate.x[1] + set]
        } else {
            gate.kerb
        };
        if ends[0] <= x0 || ends[1] >= x1 {
            return Err(FacadeError::SkyCar(GATE_PAST_RUN));
        }
        for [a, b] in [[x0, ends[0]], [ends[1], x1]] {
            let mut part = p.clone();
            let mut s = size;
            s[k] = b - a;
            part.size = Vec3::new(s[0], s[1], s[2]);
            part.centre = p.centre + along * ((a + b) / 2.0 - c);
            out.push(GameRow { part, ..row.clone() });
        }
    }
    *rows = out;
    Ok(())
}
