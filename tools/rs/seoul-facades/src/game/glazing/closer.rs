//! W7, NEEDLE only: a closer over the step at a course joint. Each course's plan is smaller than the one below, so
//! the upper course's glass stands inside the lower's and the joint shows a level step between the two glass planes,
//! open into the lower course wherever nothing stands on it.
//!
//! Per joint (two course glass prisms, one's top the other's foot) and face, the step is the strip under the upper
//! glass's edge, from the lower glass's back face in to the upper glass plane. Whether it is open is computed, not
//! assumed: points along the strip's front, middle and rear, [`PROBE`] above and below the joint, are tried against
//! every fixed row ([`crate::game::DetailInputs::fixed`], each read by its box), and the strip is open where none is
//! inside a row. A closer is one steel plate [`CLOSER_T`] thick under the joint's level over each open run, its ends
//! found to [`RESOLVE`] and then [`END_SETS`] coplanar sets short, so an end lies in no plane of what parts the runs:
//!
//! - on a main face, runs parted by no more than a pier ([`bridge`]) are one closer, passing under the pier that
//!   stands on the step there;
//! - on a chamfer (a face with the corner piers' light lines, which play with the show), every run is its own
//!   closer, so none enters a pier.
//!
//! A closer lies behind the lower glass and under the upper glass's foot, the coplanar set clear of both, so it
//! covers no line and shares no plane with the glass. A joint whose upper glass does not stand inside the lower's by
//! more than a part's least thickness has no step and gets none.

use geom::Vec3;
use geom::frame::{Frame, RowAngles};

use super::pieces::{Basis, HALF, UP, by_site};
use super::sink::{Item, Sink};
use crate::game::elements::{Slice, Slot};
use crate::game::rooms::outline_sense;
use crate::lower::finish::finish;
use crate::lower::limits::{EPS, MIN_THICKNESS, PANEL_DEPTH};
use crate::lower::row::PartRow;
use crate::names::{Builder, Mat};
use crate::study::needle::sites;

/// The probes' height above and below the joint, studs.
const PROBE: f64 = 0.5;
/// The probes' spacing along a face, studs.
const STEP: f64 = 2.0;
/// How near a run's end is found, studs.
const RESOLVE: f64 = 0.05;
/// A closer's thickness, studs.
const CLOSER_T: f64 = 0.3;
/// A closer's ends short of its run's, in coplanar sets.
const END_SETS: f64 = 2.0;
/// The probes' places across the strip's depth, as shares of it: just inside its front, its middle and just inside its
/// rear, so a row that stands on any of the strip's depth parts the run.
const ACROSS: [f64; 3] = [0.02, 0.5, 0.98];
/// The shortest run that takes a closer, studs.
const MIN_RUN: f64 = 1.0;

/// A fixed row as a box to try points against.
struct Cover {
    /// Its frame.
    frame: Frame,
    /// Its half sizes.
    half: Vec3,
}

impl Cover {
    /// The row's box (a wedge by its box, so a wedge covers its whole box).
    fn of(row: &PartRow) -> Self {
        let [yaw, pitch, roll] = row.angles;
        Self {
            frame: Frame::from_row(row.centre, RowAngles { yaw, pitch, roll }),
            half: row.size * (1.0 / HALF),
        }
    }

    /// Whether `p` is inside.
    fn holds(&self, p: Vec3) -> bool {
        let l = self.frame.point_to_local(p);
        l.x.abs() <= self.half.x && l.y.abs() <= self.half.y && l.z.abs() <= self.half.z
    }

    /// Whether it comes within `r` of `p`, by its bounding ball.
    fn near(&self, p: Vec3, r: f64) -> bool {
        self.frame.position.distance(p) <= self.half.length() + r
    }
}

/// The open runs `[from, to]` of a strip from `from` to `to`, where `covered` says whether a place along it is
/// covered; two runs no more than `bridge` apart are one.
pub fn open_runs(from: f64, to: f64, bridge: f64, covered: &dyn Fn(f64) -> bool) -> Vec<[f64; 2]> {
    let edge = |mut open: f64, mut shut: f64| {
        while (shut - open).abs() > RESOLVE {
            let mid = (open + shut) / HALF;
            if covered(mid) {
                shut = mid;
            } else {
                open = mid;
            }
        }
        open
    };
    let mut runs: Vec<[f64; 2]> = Vec::new();
    let mut start: Option<f64> = None;
    let (mut u, mut last) = (from, from);
    loop {
        let open = !covered(u);
        match (start, open) {
            (None, true) => start = Some(if u > from { edge(u, last) } else { u }),
            (Some(s), false) => {
                runs.push([s, edge(last, u)]);
                start = None;
            }
            _ => {}
        }
        if u >= to {
            break;
        }
        last = u;
        u = (u + STEP).min(to);
    }
    if let Some(s) = start {
        runs.push([s, to]);
    }
    let mut joined: Vec<[f64; 2]> = Vec::new();
    for run in runs {
        match joined.last_mut() {
            Some(prev) if run[0] - prev[1] <= bridge => prev[1] = run[1],
            _ => joined.push(run),
        }
    }
    joined
}

/// The widest gap between two open runs on a main face that one closer passes: the tower's widest pier and a probe
/// spacing either side.
fn bridge(sink: &Sink<'_>) -> f64 {
    let widest = [sites::PIER, sites::PIER_STEP]
        .into_iter()
        .flat_map(|site| by_site(sink.inputs.t, (Builder::Needle, site)))
        .map(|pier| pier.size[0])
        .fold(0.0, f64::max);
    widest + STEP * HALF
}

/// The faces with the corner piers' light lines, as (block, face) of their slots.
fn chamfers(sink: &Sink<'_>) -> Vec<(u32, u32)> {
    by_site(sink.inputs.t, (Builder::Needle, sites::CORNER_LINE))
        .iter()
        .filter_map(|line| line.slot(sink.inputs.map))
        .map(|slot| (slot.b, slot.f))
        .collect()
}

/// Every course joint's closers.
pub fn closers(sink: &mut Sink<'_>) {
    let inputs = sink.inputs;
    let mut courses: Vec<&Slice> = inputs
        .map
        .slices()
        .all()
        .iter()
        .filter(|s| s.tag.builder == Builder::Needle && s.tag.site == sites::COURSE_GLASS)
        .collect();
    if courses.len() < 2 {
        return;
    }
    courses.sort_by(|a, b| a.y0.total_cmp(&b.y0));
    let covers: Vec<Cover> = inputs.fixed.iter().map(|row| Cover::of(row)).collect();
    let (bridge, chamfers) = (bridge(sink), chamfers(sink));
    for pair in courses.windows(2) {
        let (lo, hi) = (pair[0], pair[1]);
        if (lo.y1 - hi.y0).abs() > EPS || lo.outline.len() != hi.outline.len() {
            continue;
        }
        joint(sink, lo, hi, &covers, bridge, &chamfers);
    }
}

/// The closers of the joint between `lo` and `hi`.
fn joint(sink: &mut Sink<'_>, lo: &Slice, hi: &Slice, covers: &[Cover], bridge: f64, chamfers: &[(u32, u32)]) {
    let inputs = sink.inputs;
    let (place, set) = (inputs.place, inputs.coplanar.set);
    let steel = finish(Mat::Dark, place.tower);
    let sense = outline_sense(&lo.outline);
    let level = lo.y1;
    let n = lo.outline.len();
    for i in 0..n {
        let (a, b) = (lo.outline[i], lo.outline[(i + 1) % n]);
        let (a1, b1) = (hi.outline[i], hi.outline[(i + 1) % n]);
        let len = (b[0] - a[0]).hypot(b[1] - a[1]);
        if len <= EPS || sense == 0.0 {
            continue;
        }
        let e = [(b[0] - a[0]) / len, (b[1] - a[1]) / len];
        // The left of the edge is the inside of an outline with positive area (`game::rooms`' frame).
        let inward = [-e[1] * sense, e[0] * sense];
        let along = |p: [f64; 2]| (p[0] - a[0]) * e[0] + (p[1] - a[1]) * e[1];
        let step = (a1[0] - a[0]) * inward[0] + (a1[1] - a[1]) * inward[1];
        let (from, to) = (along(a1), along(b1));
        let front = PANEL_DEPTH + set;
        let deep = step - front;
        if deep < MIN_THICKNESS || to <= from {
            continue;
        }
        let basis = Basis {
            origin: place.point([a[0], level, a[1]]),
            along: place.vector([e[0], 0.0, e[1]]),
            up: place.vector(UP),
            out: place.vector([-inward[0], 0.0, -inward[1]]),
        };
        let middle = -(front + deep / HALF);
        let probe = |u: f64, y: f64, across: f64| {
            basis.origin + basis.along * u + basis.up * y - basis.out * (front + deep * across)
        };
        let centre = probe((from + to) / HALF, 0.0, 1.0 / HALF);
        let near: Vec<&Cover> = covers
            .iter()
            .filter(|c| c.near(centre, (to - from) / HALF + PROBE + deep))
            .collect();
        let covered = |u: f64| {
            [PROBE, -PROBE]
                .iter()
                .any(|y| ACROSS.iter().any(|a| near.iter().any(|c| c.holds(probe(u, *y, *a)))))
        };
        let face = u32::try_from(i + 1).unwrap_or(u32::MAX);
        let slot = Slot {
            tower: place.tower,
            kind: crate::game::elements::Kind::Detail,
            b: lo.block,
            f: face,
            t: lo.tier,
        };
        let join = if chamfers.contains(&(lo.block, face)) {
            0.0
        } else {
            bridge
        };
        for [u0, u1] in open_runs(from, to, join, &covered) {
            let (u0, u1) = (u0 + END_SETS * set, u1 - END_SETS * set);
            if u1 - u0 < MIN_RUN {
                continue;
            }
            let solid = basis.boxed(
                [(u0 + u1) / HALF, -set - CLOSER_T / HALF, middle],
                [u1 - u0, CLOSER_T, deep],
            );
            sink.add(Item::Closer, &slot, solid, &steel, lo.tag);
        }
    }
}
