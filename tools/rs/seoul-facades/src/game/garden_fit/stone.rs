//! The park's stonework detail (the plan's G1, G3 and the pool's coping of G6), overlaid on the study's pieces, which
//! keep their place and size:
//!
//! - **The stone facing** ([`facing`]): a thin coursed-stone facing in the stone bodies' finish in front of each
//!   raised lawn's side over the height that shows, with a joint strip at each course line (the study's lawns stand
//!   as boxes from the ledge up, against nearly all of every stone body's face, so the terraces' sides show lawn).
//! - **Paving joints** ([`paving`]): each path slab takes cross joints every [`PAVE_JOINT`] along its length and one
//!   joint down its middle; the forecourts by the lift doors take none (another builder's).
//! - **Deck board joints** ([`deck`]): the oak deck takes a joint between boards [`DECK_BOARD`] wide, running its
//!   length as the Sky Garden's boards do.
//! - **Bed kerbs** ([`kerbs`]): where lawns lie along a path slab's side, a low stone kerb stands on the lawns' edge,
//!   one length per unbroken run of lawn.
//! - **Pool coping** ([`coping`]): a thin stone cap on each rim, overhanging the water, open where the landing
//!   crosses its rim.
//!
//! Joints are inset strips (`game::strips`) of the joint finish; no slab is split.

use geom::Vec3;

use super::fittings::study_extent;
use super::{FLAGS, Fit, SOLID, THIN, joint};
use crate::Result;
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::park::{ParkBox, park_boxes};
use crate::game::strips::{Axis, Face, Host, Lines, StripSpec, cut, strips};
use crate::lower::limits::{COINCIDENT, EPS};
use crate::names::{Builder, Mat};
use crate::study::PieceTag;
use crate::study::park::{PS, site};

/// A joint strip's width: wide enough to read from a walk's length away, well over the thinnest part.
pub const JOINT_W: f64 = 0.2;
/// How far a joint strip reaches into its host: the package's least size ([`THIN`]).
pub const JOINT_SINK: f64 = THIN;
/// The facing's thickness: thin enough to leave every walk its width, deep enough to hold a joint strip.
pub const FACING_T: f64 = 0.3;
/// A course's height, studs: one riser of the garden plan at the park's scale (the Sky Garden's stacked stone is
/// 1-stud courses, `skygarden_plan.py`'s `TERRACE_RISE = 2 * RISER`).
pub const COURSE_H: f64 = 0.9;
/// The least a lawn stands over the ledge to be a terrace whose sides are faced, studs: over the ground lawns' own
/// thickness.
pub const FACING_RISE: f64 = 1.0;
/// The least height and length of lawn side that takes a facing, studs.
pub const FACING_SHOWS: f64 = 0.3;
/// The cross joints' spacing along a path, in the garden plan's studs: one and a half of the Sky Garden's flags
/// (`skygarden_plan.py`'s `PAVE_GRID`), which keeps the joints within the part estimate.
pub const PAVE_JOINT: f64 = 6.0;
/// A deck board's width, in the garden plan's studs (`skygarden_plan.py`'s `DECK_BOARD`).
pub const DECK_BOARD: f64 = 1.0;
/// A bed kerb's width and its height over the lawn, in the garden plan's studs: a low edging a player steps over.
pub const KERB_W: f64 = 0.5;
pub const KERB_H: f64 = 0.3;
/// The shortest run of lawn that takes a kerb, in the garden plan's studs: shorter runs are the cuts round columns.
pub const KERB_MIN: f64 = 2.0;
/// The coping's thickness and its overhang over the water.
pub const COPING_T: f64 = THIN;
pub const COPING_OUT: f64 = 0.15;

/// The study's ground axes (x and z) and up.
const GROUND_AXES: [usize; 2] = [0, 2];
const UP: usize = 1;

/// The sites of the park's ground solids: what can stand against a terrace body's face.
pub const GROUND_SITES: [u32; 9] = [
    site::BEDS,
    site::BODIES,
    site::PAVING,
    site::STAIRS,
    site::DECK,
    site::CORE,
    site::PLINTH,
    site::LANDING,
    site::FORECOURT,
];

/// The park's stonework detail.
pub fn stone(fit: &mut Fit<'_>) -> Result<()> {
    let boxes = park_boxes(fit.inputs.t);
    facing(fit, &boxes)?;
    fit.mark("G1 stone facing and coursing");
    paving(fit, &boxes)?;
    deck(fit, &boxes)?;
    kerbs(fit, &boxes)?;
    fit.mark("G3 paving joints, deck joints, kerbs");
    coping(fit, &boxes)?;
    fit.mark("G6 pool coping");
    Ok(())
}

/// The face of `host` whose outward normal is the plan direction `out`, if one is.
pub(super) fn face_toward(host: &Host, out: Vec3) -> Option<Face> {
    [Axis::U, Axis::V, Axis::W].into_iter().find_map(|normal| {
        let dot = host.axes[normal.index()].dot(out);
        (dot.abs() > 1.0 - EPS).then_some(Face {
            normal,
            positive: dot > 0.0,
        })
    })
}

/// The axis of `host` along the plan direction `along`, either way, if one is.
pub(super) fn axis_along(host: &Host, along: Vec3) -> Option<Axis> {
    [Axis::U, Axis::V, Axis::W]
        .into_iter()
        .find(|a| host.axes[a.index()].dot(along).abs() > 1.0 - EPS)
}

/// A study direction along axis `k`, toward its high side when `positive`.
fn study_dir(k: usize, positive: bool) -> [f64; 3] {
    let mut d = [0.0; 3];
    d[k] = if positive { 1.0 } else { -1.0 };
    d
}

/// Lays joint strips on `host`, clear of what stands in their way, and adds them as decor detailing `b`.
fn lay(fit: &mut Fit<'_>, b: &ParkBox, host: &Host, spec: &StripSpec) -> Result<()> {
    let finish = joint()?;
    for strip in strips(host, spec, fit.inputs.coplanar)? {
        for piece in cut(
            &strip,
            spec.run,
            spec.width,
            &fit.keeps(b.tag, &strip)?,
            fit.inputs.coplanar.tol,
        ) {
            fit.solid(b.tag, piece, finish.clone(), FLAGS, DetailLayer::JointStrip)?;
        }
    }
    Ok(())
}

/// One piece of the park's ground in the study's frame.
struct Ground {
    tag: PieceTag,
    lo: [f64; 3],
    hi: [f64; 3],
    /// A stair's block or tread: what a facing never stands over.
    step: bool,
}

/// The park's ground: the study's ground pieces as drawn (so the facing doesn't follow the lowering's stepped faces,
/// which differ with the tower's turn), and the park package's treads and cheeks on the stairs.
fn ground_pieces(fit: &Fit<'_>, boxes: &[ParkBox]) -> Vec<Ground> {
    let place = *fit.inputs.place;
    let pave = fit.finish(Mat::Pave);
    let drawn = boxes
        .iter()
        .filter(|b| GROUND_SITES.contains(&b.site()))
        .map(|b| Ground {
            tag: b.tag,
            lo: b.lo,
            hi: b.hi,
            step: b.site() == site::STAIRS,
        });
    let stairs = fit
        .fixed()
        .iter()
        .filter(|r| r.tag.builder == Builder::Park && r.tag.site == site::STAIRS)
        .map(|r| {
            let (lo, hi) = study_extent(&place, r);
            Ground {
                tag: r.tag,
                lo,
                hi,
                step: r.finish == pave,
            }
        });
    drawn.chain(stairs).collect()
}

/// G1: the coursed stone facing on the raised lawns' sides that show (brief 64 item 31.3.6, "Face them in stone").
///
/// Along each side of a lawn that stands [`FACING_RISE`] or more over the ledge, the facing stands [`FACING_T`] in
/// front of the lawn's face from the top of whatever stands against that face there (a lower lawn, a path, a stair,
/// a stone body, a stair's cheek; the ledge where nothing does) up to the lawn's top, one length per run of one such
/// height, and none over a stair's block or tread. At a
/// lawn's own corner it returns [`FACING_T`] past the corner where nothing stands in the way, so the next side's
/// facing closes on it. Each length takes a joint strip at every course line ([`COURSE_H`] from the ledge) that
/// crosses it.
fn facing(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    let place = *fit.inputs.place;
    let stone = fit.finish(Mat::Rock);
    let ground = ground_pieces(fit, boxes);
    // Lengths this near are one: the stairs' rows come back from plan space.
    let slack = COINCIDENT;
    for bed in boxes.iter().filter(|b| b.site() == site::BEDS) {
        if bed.top() - bed.lo[UP] < FACING_RISE {
            continue;
        }
        for k in GROUND_AXES {
            let run = GROUND_AXES[usize::from(k == GROUND_AXES[0])];
            for positive in [false, true] {
                let side = if positive { 1.0 } else { -1.0 };
                let plane = if positive { bed.hi[k] } else { bed.lo[k] };
                // The facing's slab in front of the face.
                let (near, far) = (plane.min(plane + side * FACING_T), plane.max(plane + side * FACING_T));
                // What stands in that slab along the run: each piece's span and top.
                let against: Vec<([f64; 2], f64)> = ground
                    .iter()
                    .filter(|g| g.tag != bed.tag && g.lo[k] < far - EPS && g.hi[k] > near + EPS)
                    .map(|g| {
                        // A stair's block or tread is never faced over: it counts as tall as the lawn.
                        let top = if g.step { g.hi[UP].max(bed.top()) } else { g.hi[UP] };
                        ([g.lo[run].max(bed.lo[run]), g.hi[run].min(bed.hi[run])], top)
                    })
                    .filter(|(span, _)| span[1] - span[0] > slack)
                    .collect();
                let mut cuts: Vec<f64> = vec![bed.lo[run], bed.hi[run]];
                cuts.extend(against.iter().flat_map(|(span, _)| *span));
                cuts.sort_by(f64::total_cmp);
                cuts.dedup_by(|a, b| (*a - *b).abs() <= slack);
                // The runs of one height: where the facing starts along each.
                let mut runs: Vec<([f64; 2], f64)> = Vec::new();
                for pair in cuts.windows(2) {
                    let mid = (pair[0] + pair[1]) / 2.0;
                    let foot = against
                        .iter()
                        .filter(|(span, _)| span[0] <= mid && span[1] >= mid)
                        .map(|(_, top)| *top)
                        .fold(bed.lo[UP], f64::max);
                    match runs.last_mut() {
                        Some((span, at)) if (*at - foot).abs() <= slack => {
                            span[1] = pair[1];
                            *at = at.max(foot);
                        }
                        _ => runs.push(([pair[0], pair[1]], foot)),
                    }
                }
                for ([from, to], foot) in runs {
                    if bed.top() - foot < FACING_SHOWS || to - from < FACING_SHOWS {
                        continue;
                    }
                    // The return past each of the lawn's own corners, where nothing stands in the corner.
                    let clear = |a: f64, b: f64| {
                        !ground.iter().any(|g| {
                            g.tag != bed.tag
                                && g.lo[k] < far - EPS
                                && g.hi[k] > near + EPS
                                && g.lo[run] < b - EPS
                                && g.hi[run] > a + EPS
                                && (g.step || g.hi[UP] > foot + slack)
                        })
                    };
                    let (mut from, mut to) = (from, to);
                    if (from - bed.lo[run]).abs() <= slack && clear(from - FACING_T, from) {
                        from -= FACING_T;
                    }
                    if (to - bed.hi[run]).abs() <= slack && clear(to, to + FACING_T) {
                        to += FACING_T;
                    }
                    let (mut lo, mut hi) = ([0.0; 3], [0.0; 3]);
                    (lo[k], hi[k]) = (near, far);
                    (lo[run], hi[run]) = (from, to);
                    (lo[UP], hi[UP]) = (foot, bed.top());
                    let solid = Local::upright(lo, hi).placed(&place);
                    if fit
                        .solid(bed.tag, solid, stone.clone(), FLAGS, DetailLayer::Facing)?
                        .is_none()
                    {
                        continue;
                    }
                    // The course lines that cross it, from the ledge up.
                    let host = Host::of_solid(&solid)?;
                    let tall = bed.top() - foot;
                    let mut lines = Vec::new();
                    let mut y = bed.lo[UP] + COURSE_H;
                    while y < bed.top() - JOINT_W {
                        if y > foot + JOINT_W {
                            lines.push(y - foot);
                        }
                        y += COURSE_H;
                    }
                    let face = face_toward(&host, place.vector(study_dir(k, positive)));
                    let along = axis_along(&host, place.vector(study_dir(run, true)));
                    let (Some(face), Some(run_axis)) = (face, along) else {
                        continue;
                    };
                    if lines.is_empty() || tall < 2.0 * JOINT_W {
                        continue;
                    }
                    let spec = StripSpec {
                        face,
                        run: run_axis,
                        lines: Lines::At(lines),
                        width: JOINT_W,
                        sink: JOINT_SINK,
                    };
                    lay(fit, bed, &host, &spec)?;
                }
            }
        }
    }
    Ok(())
}

/// The top face of `host` and its two ground axes, the longer first.
fn top(host: &Host) -> (Face, Axis, Axis) {
    let face = Face {
        normal: Axis::W,
        positive: true,
    };
    if host.size[Axis::U.index()] >= host.size[Axis::V.index()] {
        (face, Axis::U, Axis::V)
    } else {
        (face, Axis::V, Axis::U)
    }
}

/// G3: the paving joints on the path slabs.
fn paving(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    for b in boxes.iter().filter(|b| b.site() == site::PAVING) {
        let row = fit.row(&b.tag)?;
        let host = Host::of_row(row)?;
        let (face, long, short) = top(&host);
        let pitch = PAVE_JOINT * PS;
        let (length, width) = (host.size[long.index()], host.size[short.index()]);
        if length > pitch + JOINT_W {
            let cross = StripSpec {
                face,
                run: short,
                lines: Lines::Pitch(pitch),
                width: JOINT_W,
                sink: JOINT_SINK,
            };
            // A pitch line too near the far end leaves no whole strip: the helper lays only whole ones.
            lay(fit, b, &host, &cross)?;
        }
        if width > 2.0 * JOINT_W {
            let middle = StripSpec {
                face,
                run: long,
                lines: Lines::At(vec![width / 2.0]),
                width: JOINT_W,
                sink: JOINT_SINK,
            };
            lay(fit, b, &host, &middle)?;
        }
    }
    Ok(())
}

/// G3: the board joints on the oak deck.
fn deck(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    for b in boxes.iter().filter(|b| b.site() == site::DECK) {
        let row = fit.row(&b.tag)?;
        let host = Host::of_row(row)?;
        let (face, long, _) = top(&host);
        let boards = StripSpec {
            face,
            run: long,
            lines: Lines::Pitch(DECK_BOARD * PS),
            width: JOINT_W,
            sink: JOINT_SINK,
        };
        lay(fit, b, &host, &boards)?;
    }
    Ok(())
}

/// G3: the kerbs on the lawns' edges along the path slabs.
fn kerbs(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    let finish = fit.finish(Mat::Stone);
    let beds: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::BEDS).collect();
    for slab in boxes.iter().filter(|b| b.site() == site::PAVING) {
        for k in GROUND_AXES {
            let run = GROUND_AXES[usize::from(k == GROUND_AXES[0])];
            for positive in [false, true] {
                let plane = if positive { slab.hi[k] } else { slab.lo[k] };
                // The lawns against this side, along its run, low end first.
                let mut along: Vec<(&ParkBox, [f64; 2])> = beds
                    .iter()
                    .filter(|bed| {
                        let face = if positive { bed.lo[k] } else { bed.hi[k] };
                        (face - plane).abs() <= EPS && bed.top() >= slab.top() - EPS
                    })
                    .filter_map(|bed| {
                        let span = [bed.lo[run].max(slab.lo[run]), bed.hi[run].min(slab.hi[run])];
                        (span[1] - span[0] > EPS).then_some((*bed, span))
                    })
                    .collect();
                along.sort_by(|a, b| a.1[0].total_cmp(&b.1[0]));
                // One kerb per unbroken run of lawns of one height.
                let mut runs: Vec<(&ParkBox, [f64; 2])> = Vec::new();
                for (bed, span) in along {
                    match runs.last_mut() {
                        Some((first, joined))
                            if span[0] <= joined[1] + EPS && (first.top() - bed.top()).abs() <= EPS =>
                        {
                            joined[1] = joined[1].max(span[1]);
                        }
                        _ => runs.push((bed, span)),
                    }
                }
                for (bed, mut span) in runs {
                    // A kerb stops a facing short of a higher lawn at its end, where that lawn's facing stands.
                    let higher = |at: f64| {
                        beds.iter().any(|o| {
                            let face = if positive { o.lo[k] } else { o.hi[k] };
                            o.top() > bed.top() + EPS
                                && (face - plane).abs() <= EPS
                                && o.lo[run] <= at + EPS
                                && o.hi[run] >= at - EPS
                        })
                    };
                    if higher(span[0] - 2.0 * EPS) {
                        span[0] += FACING_T;
                    }
                    if higher(span[1] + 2.0 * EPS) {
                        span[1] -= FACING_T;
                    }
                    if span[1] - span[0] < KERB_MIN * PS {
                        continue;
                    }
                    let inner = if positive {
                        plane + KERB_W * PS
                    } else {
                        plane - KERB_W * PS
                    };
                    let (mut lo, mut hi) = ([0.0; 3], [0.0; 3]);
                    (lo[k], hi[k]) = (plane.min(inner), plane.max(inner));
                    (lo[run], hi[run]) = (span[0], span[1]);
                    (lo[UP], hi[UP]) = (bed.top(), bed.top() + KERB_H * PS);
                    fit.add(
                        bed.tag,
                        Local::upright(lo, hi),
                        finish.clone(),
                        SOLID,
                        DetailLayer::Kerb,
                    )?;
                }
            }
        }
    }
    Ok(())
}

/// The coping on the pool's rims.
fn coping(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    let Some(pool) = boxes.iter().find(|b| b.site() == site::POOL_BED) else {
        return Ok(());
    };
    let mid = pool.centre();
    let landing = boxes.iter().find(|b| b.site() == site::LANDING);
    for rim in boxes
        .iter()
        .filter(|b| [site::RIMS_ALONG_X, site::RIMS_ALONG_Y].contains(&b.site()))
    {
        let (mut lo, mut hi) = (rim.lo, rim.hi);
        (lo[UP], hi[UP]) = (rim.top(), rim.top() + COPING_T);
        // The rim's narrow way is across it: the coping overhangs on the pool's side.
        let k = if rim.hi[0] - rim.lo[0] <= rim.hi[2] - rim.lo[2] {
            0
        } else {
            2
        };
        if mid[k] > rim.centre()[k] {
            hi[k] += COPING_OUT;
        } else {
            lo[k] -= COPING_OUT;
        }
        let finish = fit.finish(rim.mat);
        // The landing crosses its rim on the way to the stepping stones: the coping stops either side of it.
        let run = GROUND_AXES[usize::from(k == GROUND_AXES[0])];
        let crossing = landing.filter(|l| {
            l.lo[k] < rim.hi[k] - EPS
                && l.hi[k] > rim.lo[k] + EPS
                && l.lo[run] < hi[run] - EPS
                && l.hi[run] > lo[run] + EPS
        });
        let spans = match crossing {
            Some(l) => vec![[lo[run], l.lo[run]], [l.hi[run], hi[run]]],
            None => vec![[lo[run], hi[run]]],
        };
        for [from, to] in spans {
            if to - from < COPING_T {
                continue;
            }
            let (mut a, mut b) = (lo, hi);
            (a[run], b[run]) = (from, to);
            fit.add(rim.tag, Local::upright(a, b), finish.clone(), SOLID, DetailLayer::Kerb)?;
        }
    }
    Ok(())
}
