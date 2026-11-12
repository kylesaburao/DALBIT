//! The stairs' treads and cheeks (the plan's section 6 item 4). The study draws each flight of the garden's stairs as
//! one paving block over its whole run at half its rise (html line 1181, `s[4] + s[5] * 0.5`), which stands in for the
//! flight's steps, and leaves out the flight's granite cheeks (`studio/context/skygarden_plan.py`'s `cheeks`), so a
//! slot as deep as the flight opens beside it where the stone terraces stop short of it.
//!
//! - **Treads:** from the block's top up to the walk at its high end is more than one riser
//!   (`studio/Workspace.README.lua` section 2: changes of level use 1-stud risers, [`ParkValues::riser`]), so the game
//!   adds the flight's upper steps on the block's high half: the rise left is split into the fewest equal steps of at
//!   most a riser, and each step but the last is a tread standing on the block, the high half cut into equal slices,
//!   the lowest nearest the middle. The high end is the side whose touching walk stands highest.
//! - **Cheeks:** along both sides of the run, a stone cheek [`ParkValues::cheek`] wide at the study's scale (or up to
//!   the next study piece, if nearer), from the block's foot, stepped with the flight: the block's top over its low
//!   half and each tread's top beside it.
//!
//! The block keeps its place and size.

use super::pieces::{ParkBox, box_row, tag};
use super::{ParkValues, WALK_FLAGS, WALK_SITES};
use crate::Result;
use crate::game::GameRow;
use crate::game::ceiling::finish;
use crate::lower::Placement;
use crate::lower::limits::EPS;
use crate::lower::row::PartRow;
use crate::study::park::{PS, site};

/// The treads' finish: the stairs' paving (`Kit.SeoulTowers.Finish.TowerPave`, the study's `pave`).
pub const TREAD_FINISH: &str = "K:SeoulTowers.TowerPave";
/// The cheeks' finish: granite, the study's `stone` (`Kit.SeoulTowers.Finish.TowerConcrete`).
pub const CHEEK_FINISH: &str = "K:SeoulTowers.TowerConcrete";
/// The plan axes of the study's frame a flight can run along: x and z.
const RUNS: [usize; 2] = [0, 2];
/// The study's up.
const UP: usize = 1;

/// One step of a flight along its run: the run's span and its top.
struct Step {
    run: [f64; 2],
    top: f64,
}

/// The treads and the cheeks of every flight among `boxes`.
pub fn treads(place: &Placement, boxes: &[ParkBox], v: &ParkValues) -> Result<Vec<GameRow>> {
    let (tread_fin, cheek_fin) = (finish(TREAD_FINISH)?, finish(CHEEK_FINISH)?);
    let walks: Vec<&ParkBox> = boxes.iter().filter(|b| WALK_SITES.contains(&b.site())).collect();
    let mut out = Vec::new();
    let push = |part: PartRow, out: &mut Vec<GameRow>| {
        out.push(GameRow {
            part,
            flags: WALK_FLAGS,
            name: None,
        });
    };
    for s in boxes.iter().filter(|b| b.site() == site::STAIRS) {
        let Some((axis, high_end, top)) = high_side(s, &walks) else {
            continue;
        };
        let steps = steps(s, axis, high_end, top, v.riser);
        for st in steps.iter().skip(1) {
            let (mut lo, mut hi) = (s.lo, s.hi);
            (lo[axis], hi[axis]) = (st.run[0], st.run[1]);
            (lo[UP], hi[UP]) = (s.top(), st.top);
            push(
                box_row(place, lo, hi, tread_fin.clone(), tag(site::STAIRS, out.len())),
                &mut out,
            );
        }
        let across = other(axis);
        for side_hi in [false, true] {
            let face = if side_hi { s.hi[across] } else { s.lo[across] };
            let width = (v.cheek * PS).min(gap(s, boxes, axis, across, face, side_hi));
            if width <= EPS {
                continue;
            }
            for st in &steps {
                let (mut lo, mut hi) = (s.lo, s.hi);
                (lo[axis], hi[axis]) = (st.run[0], st.run[1]);
                let out_face = if side_hi { face + width } else { face - width };
                (lo[across], hi[across]) = (face.min(out_face), face.max(out_face));
                hi[UP] = st.top;
                push(
                    box_row(place, lo, hi, cheek_fin.clone(), tag(site::STAIRS, out.len())),
                    &mut out,
                );
            }
        }
    }
    Ok(out)
}

/// The flight's steps along its run, low end first: the block's low half at its top, then the treads up to `top`
/// over the high half (the whole run, when the block's top is within a riser of `top`).
fn steps(s: &ParkBox, axis: usize, high_end: bool, top: f64, riser: f64) -> Vec<Step> {
    let (a, b) = (s.lo[axis], s.hi[axis]);
    let mid = (a + b) / 2.0;
    let span = |p: f64, q: f64| [p.min(q), p.max(q)];
    let rise = top - s.top();
    if rise <= riser + EPS {
        return vec![Step {
            run: [a, b],
            top: s.top(),
        }];
    }
    let n = (rise / riser - EPS).ceil();
    let step = rise / n;
    let treads = n as usize - 1;
    let (low, toward) = if high_end { (a, 1.0) } else { (b, -1.0) };
    let slice = (b - a) / 2.0 / treads as f64;
    let mut out = vec![Step {
        run: span(low, mid),
        top: s.top(),
    }];
    for j in 0..treads {
        let (p, q) = (mid + toward * slice * j as f64, mid + toward * slice * (j + 1) as f64);
        out.push(Step {
            run: span(p, q),
            top: s.top() + step * (j + 1) as f64,
        });
    }
    out
}

/// The other run axis.
fn other(axis: usize) -> usize {
    RUNS[usize::from(axis == RUNS[0])]
}

/// The clear distance from the flight's side `face` (its high side along `across` when `side_hi`) to the nearest other
/// study piece beyond it that overlaps the flight's run.
fn gap(s: &ParkBox, boxes: &[ParkBox], axis: usize, across: usize, face: f64, side_hi: bool) -> f64 {
    boxes
        .iter()
        .filter(|b| b.tag != s.tag)
        .filter(|b| b.hi[axis].min(s.hi[axis]) - b.lo[axis].max(s.lo[axis]) > EPS)
        .filter_map(|b| {
            let d = if side_hi {
                b.lo[across] - face
            } else {
                face - b.hi[across]
            };
            (d >= -EPS).then_some(d.max(0.0))
        })
        .fold(f64::INFINITY, f64::min)
}

/// The flight's high end: the run's axis, whether it is the axis's high side, and the top of the highest walk touching
/// that side; `None` when no walk touches the flight.
fn high_side(s: &ParkBox, walks: &[&ParkBox]) -> Option<(usize, bool, f64)> {
    let mut best: Option<(usize, bool, f64)> = None;
    for axis in RUNS {
        let across = other(axis);
        for high_end in [false, true] {
            let touching = walks.iter().filter(|w| {
                let face = if high_end {
                    w.lo[axis] - s.hi[axis]
                } else {
                    s.lo[axis] - w.hi[axis]
                };
                let overlap = w.hi[across].min(s.hi[across]) - w.lo[across].max(s.lo[across]);
                face.abs() <= EPS && overlap > EPS
            });
            if let Some(top) = touching.map(|w| w.top()).reduce(f64::max)
                && best.is_none_or(|(_, _, t)| top > t)
            {
                best = Some((axis, high_end, top));
            }
        }
    }
    best
}
