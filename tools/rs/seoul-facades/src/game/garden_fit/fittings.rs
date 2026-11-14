//! The park's fittings (the plan's G6, G7 and G8), beside the study's pieces, which keep their place and size:
//!
//! - **Guard posts** ([`guard_posts`]): [`GUARD_POSTS`] posts along each glass guard, from its kerb to its rail.
//! - **The seating wall** ([`SeatingWall`]): one free-standing low stone wall with Seats on the lawn's edge behind the
//!   garden walk, in line with the walk benches' backs, so the walk keeps its full width: it starts [`WALL_GAP`] past
//!   the first walk bench's end, is [`WALL_LEN`] long and as deep as a bench, and its Seats' tops are the benches'.
//! - **Tower plates** ([`plates`]): beside each telescope, a post and a panel tilted up toward its reader, who stands
//!   on the deck facing the view, as `SkyGarden.observatory`'s. The game layer has no route for a row's text, so a
//!   plate carries none.
//! - **Telescope detail** ([`scopes`]): on each drawn post and head, a base, a yoke, a round tube over the head, an
//!   objective ring at the view's end and an eyepiece at the viewer's.
//! - **Stair nosings and step lights** ([`stairs`]): a brass nosing on each step's edge, and a lit slot in each
//!   flight's first riser with a `GardenStep` light shining out of it.
//!
//! Sizes are the Sky Garden's (`studio/context/skygarden_plan.py`) at the park's scale ([`PS`]).

use geom::Vec3;
use geom::frame::{RowAngles, row_rotation};
use seoul_core::rows::Shape;

use super::{FLAGS, FOOT_SINK, FRONT, Fit, SEAT, SOLID, STEP_KIND, THIN, no_host, seat_finish};
use crate::Result;
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::park::{ParkBox, park_boxes};
use crate::game::skycar::ParkGate;
use crate::lower::limits::EPS;
use crate::lower::row::PartRow;
use crate::lower::{Placement, finish::finish};
use crate::names::{Builder, Mat};
use crate::study::park::{PS, site};

/// The posts along each glass guard: one to about 25 studs of guard.
pub const GUARD_POSTS: u32 = 13;
/// A guard post's size along the guard and across it: across, wider than the glass and narrower than the rail.
pub const GUARD_POST: [f64; 2] = [0.5, 0.55];
/// The seating wall's gap from the first walk bench's end, and its length (at most 40): it ends short of the
/// plants further along the lawn's edge (`tests/game_garden_fit.rs` checks its footprint is clear).
pub const WALL_GAP: f64 = 2.7;
pub const WALL_LEN: f64 = 18.0;
/// A telescope's base: its side and thickness (`skygarden_plan.py`'s `SCOPE["base"]`, `SCOPE["base_t"]`).
pub const SCOPE_BASE: [f64; 2] = [1.4, 0.2];
/// The yoke: along the tube, across it, and tall (`SCOPE["yoke"]`).
pub const SCOPE_YOKE: [f64; 3] = [0.9, 0.6, 0.8];
/// The tube's diameter over the drawn head's side: the round that holds the head's square section.
pub const SCOPE_TUBE: f64 = 1.45;
/// The objective ring's diameter over the tube's (`SCOPE["ring_r"]` over `SCOPE["tube_r"]`, to two places) and its
/// length (`SCOPE["ring_l"]`).
pub const SCOPE_RING: [f64; 2] = [1.22, 0.5];
/// The eyepiece's diameter and length (`SCOPE["eye_r"]` twice, `SCOPE["eye_l"]`).
pub const SCOPE_EYE: [f64; 2] = [0.36, 0.6];
/// A plate's set along the deck from its telescope (`skygarden_plan.py`'s `PLATE_SET`).
pub const PLATE_SET: f64 = 3.2;
/// A plate's panel: width, height, its top over the deck, its tilt from level in degrees, and its post's side
/// (`skygarden_plan.py`'s `PLATE_PANEL`).
pub const PLATE_W: f64 = 2.4;
pub const PLATE_H: f64 = 1.4;
pub const PLATE_TOP: f64 = 3.6;
pub const PLATE_TILT: f64 = 35.0;
pub const PLATE_POST: f64 = 0.25;
/// A plate panel's thickness: the package's least size.
pub const PLATE_T: f64 = THIN;
/// A nosing's depth along the run (a brass line's size, `Kit.Detail.BRASS_LINE`, which `tests/garden_constants.rs`
/// reads there) and its height (the package's least size).
pub const NOSING: [f64; 2] = [0.3, THIN];
/// A step light's slot: width, height and depth out of the riser (`skygarden_plan.py`'s `STEP_LIGHT`, the depth
/// brought up to a part's least).
pub const STEP_LIGHT: [f64; 3] = [2.0, 0.25, THIN];

/// The ground axes (the study's x and z) and up.
const GROUND_AXES: [usize; 2] = [0, 2];
const UP: usize = 1;

/// The park's fittings.
pub fn fittings(fit: &mut Fit<'_>) -> Result<()> {
    let boxes = park_boxes(fit.inputs.t);
    let gate = fit.inputs.gate;
    guard_posts(fit, &boxes, gate)?;
    seating_wall(fit, &boxes)?;
    fit.mark("G6 guard posts and seating wall");
    scopes(fit, &boxes)?;
    plates(fit, &boxes)?;
    fit.mark("G7 telescopes and plates");
    stairs(fit, &boxes)?;
    fit.mark("G8 nosings and step lights");
    Ok(())
}

/// A box of `boxes` at `at` of material `mat`.
fn pick(boxes: &[ParkBox], at: u32, mat: Mat) -> impl Iterator<Item = &ParkBox> {
    boxes.iter().filter(move |b| b.site() == at && b.mat == mat)
}

/// The longer ground axis of `b`.
fn long_axis(b: &ParkBox) -> usize {
    if b.hi[0] - b.lo[0] >= b.hi[2] - b.lo[2] { 0 } else { 2 }
}

fn other(k: usize) -> usize {
    GROUND_AXES[usize::from(k == GROUND_AXES[0])]
}

/// G6: the posts on the glass guards, none in the sky car's gate (`skycar::ParkGate::meets`).
fn guard_posts(fit: &mut Fit<'_>, boxes: &[ParkBox], gate: Option<ParkGate>) -> Result<()> {
    let steel = fit.finish(Mat::Dark);
    for glass in pick(boxes, site::GUARDS, Mat::Bglass) {
        let (k, mid) = (long_axis(glass), glass.centre());
        let across = other(k);
        let same = |b: &&ParkBox| (b.centre()[across] - mid[across]).abs() <= EPS;
        let (Some(kerb), Some(rail)) = (
            pick(boxes, site::GUARDS, Mat::Dark).find(same),
            pick(boxes, site::GUARDS, Mat::SigRail).find(same),
        ) else {
            return Err(no_host(glass.tag).into());
        };
        let (foot, head) = (kerb.top(), rail.lo[UP]);
        let step = (glass.hi[k] - glass.lo[k]) / f64::from(GUARD_POSTS);
        for n in 0..GUARD_POSTS {
            let mut c = [mid[0], (foot + head) / 2.0, mid[2]];
            c[k] = glass.lo[k] + (f64::from(n) + 0.5) * step;
            let size = if k == 0 {
                [GUARD_POST[0], GUARD_POST[1], head - foot]
            } else {
                [GUARD_POST[1], GUARD_POST[0], head - foot]
            };
            let gated = |g: &ParkGate| g.on_line(mid[across]) && g.meets(c[k] - size[0] / 2.0, c[k] + size[0] / 2.0);
            if gate.as_ref().is_some_and(gated) {
                continue;
            }
            let post = Local::turned(Vec3::new(c[0], c[1], c[2]), 0.0, size);
            fit.add(glass.tag, post, steel.clone(), FLAGS, DetailLayer::Fitting)?;
        }
    }
    Ok(())
}

/// The seating wall: where it stands, in the study's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SeatingWall {
    /// The lawn it stands on.
    pub bed: ParkBox,
    /// Its low corner: the lawn's top is its foot.
    pub lo: [f64; 3],
    /// Its high corner: its top is the benches' seat top.
    pub hi: [f64; 3],
    /// The ground axis it runs along.
    pub run: usize,
    /// The ground direction its sitters face: across the walk, as the walk benches'.
    pub facing: [f64; 3],
}

impl SeatingWall {
    /// The wall on the park `boxes` hold (module doc); `None` with no walk bench or no lawn under it.
    pub fn of(boxes: &[ParkBox]) -> Option<Self> {
        // The walk benches are the boards long across the park's axis (the study's z); the deck's run along it.
        let mut walk: Vec<&ParkBox> = pick(boxes, site::BENCHES, Mat::Oak)
            .filter(|b| long_axis(b) == 2)
            .collect();
        walk.sort_by(|a, b| b.lo[2].total_cmp(&a.lo[2]));
        let first = walk.first()?;
        let (run, across) = (2, 0);
        let depth = first.hi[across] - first.lo[across];
        let (mut lo, mut hi) = ([0.0; 3], [0.0; 3]);
        // Behind the benches' back line (they face +x, across the walk), on from the first bench's far end.
        (lo[across], hi[across]) = (first.lo[across] - depth, first.lo[across]);
        (lo[run], hi[run]) = (first.lo[run] - WALL_GAP - WALL_LEN, first.lo[run] - WALL_GAP);
        let mid = [(lo[0] + hi[0]) / 2.0, (lo[2] + hi[2]) / 2.0];
        let bed = boxes.iter().find(|b| {
            b.site() == site::BEDS
                && b.lo[0] <= lo[0] + EPS
                && b.hi[0] >= mid[0]
                && b.lo[2] <= lo[2]
                && b.hi[2] >= hi[2]
        })?;
        (lo[UP], hi[UP]) = (bed.top(), first.top());
        Some(Self {
            bed: *bed,
            lo,
            hi,
            run,
            facing: [1.0, 0.0, 0.0],
        })
    }
}

/// A row's extent in the study's frame, for a row square to the study's axes.
pub(super) fn study_extent(place: &Placement, row: &PartRow) -> ([f64; 3], [f64; 3]) {
    let (s, c) = place.yaw_deg.to_radians().sin_cos();
    // The placement's turn is its own inverse across the ground (`Placement::vector`).
    let back = |v: Vec3| Vec3::new(v.x * c + v.y * s, v.z, v.x * s - v.y * c);
    let centre = back(row.centre - Vec3::new(place.centre[0], place.centre[1], 0.0));
    let [yaw, pitch, roll] = row.angles;
    let r = row_rotation(RowAngles { yaw, pitch, roll });
    let axes = [
        r.column(0) * row.size.x,
        r.column(1) * row.size.y,
        r.column(2) * row.size.z,
    ]
    .map(back);
    let half = |k: usize| axes.iter().map(|a| a.to_array()[k].abs()).sum::<f64>() / 2.0;
    let c = centre.to_array();
    (
        std::array::from_fn(|k| c[k] - half(k)),
        std::array::from_fn(|k| c[k] + half(k)),
    )
}

/// The park benches' Seats among the fixed rows: one Seat's width along its bench and its thickness.
pub(super) fn bench_seat(fit: &Fit<'_>) -> Result<Option<[f64; 2]>> {
    let invisible = seat_finish()?;
    Ok(fit
        .fixed()
        .iter()
        .find(|r| r.tag.builder == Builder::Park && r.tag.site == site::BENCHES && r.finish == invisible)
        .map(|r| [r.size.x, r.size.z]))
}

/// G6: the seating wall and its Seats.
fn seating_wall(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    let Some(wall) = SeatingWall::of(boxes) else {
        return Ok(());
    };
    // The wall's Seats take the park benches' pitch and thickness: their rows must be there.
    let [pitch, seat_t] = bench_seat(fit)?.ok_or_else(|| no_host(wall.bed.tag))?;
    let (lo, mut hi) = (wall.lo, wall.hi);
    hi[UP] -= seat_t;
    let stone = fit.finish(Mat::Stone);
    fit.add(wall.bed.tag, Local::upright(lo, hi), stone, SOLID, DetailLayer::Fitting)?;
    let len = wall.hi[wall.run] - wall.lo[wall.run];
    let n = (len / pitch).floor().max(1.0);
    let step = len / n;
    let across = other(wall.run);
    let depth = wall.hi[across] - wall.lo[across];
    let invisible = seat_finish()?;
    for k in 0..n as usize {
        let mut c = [0.0; 3];
        c[across] = (wall.lo[across] + wall.hi[across]) / 2.0;
        c[wall.run] = wall.lo[wall.run] + (k as f64 + 0.5) * step;
        c[UP] = wall.hi[UP] - seat_t / 2.0;
        let [fx, fy, fz] = wall.facing;
        let seat = Local::facing(
            Vec3::new(c[0], c[1], c[2]),
            Vec3::new(fx, fy, fz),
            [step, depth, seat_t],
        );
        fit.add(wall.bed.tag, seat, invisible.clone(), SEAT, DetailLayer::Seat)?;
    }
    Ok(())
}

/// G7: the telescopes' detail.
fn scopes(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    let (steel, brass) = (fit.finish(Mat::Dark), fit.finish(Mat::Rail));
    let posts: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::SCOPE_POSTS).collect();
    let heads: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::SCOPE_HEADS).collect();
    for (post, head) in posts.iter().zip(&heads) {
        let (p, h) = (post.centre(), head.centre());
        let [base, base_t] = SCOPE_BASE.map(|v| v * PS);
        let foot = Vec3::new(p[0], post.lo[UP] + (base_t - FOOT_SINK) / 2.0, p[2]);
        fit.add(
            post.tag,
            Local::turned(foot, 0.0, [base, base, base_t + FOOT_SINK]),
            steel.clone(),
            FLAGS,
            DetailLayer::Fitting,
        )?;
        let k = long_axis(head);
        let across = other(k);
        let [along, wide, tall] = SCOPE_YOKE.map(|v| v * PS);
        let size = if k == 0 {
            [along, wide, tall]
        } else {
            [wide, along, tall]
        };
        // It stands on the post's top: as wide as the post, its sides would share the post's planes beside it.
        let yoke = Local::turned(Vec3::new(p[0], post.top() + tall / 2.0, p[2]), 0.0, size);
        fit.add(post.tag, yoke, brass.clone(), FLAGS, DetailLayer::Fitting)?;
        // The tube along the head, the objective at the end away from the park's axis, the eyepiece at the other.
        let side = (head.hi[across] - head.lo[across]).max(head.hi[UP] - head.lo[UP]);
        let end = |at: f64| {
            let mut e = h;
            e[k] = at;
            Vec3::new(e[0], e[1], e[2])
        };
        let (view, eye) = if head.hi[k].abs() >= head.lo[k].abs() {
            (head.hi[k], head.lo[k])
        } else {
            (head.lo[k], head.hi[k])
        };
        let out = (view - eye).signum();
        let tube = side * SCOPE_TUBE;
        let [ring, ring_l] = [tube * SCOPE_RING[0], SCOPE_RING[1] * PS];
        let [eye_w, eye_l] = SCOPE_EYE.map(|v| v * PS);
        let parts = [
            (Local::tube(end(eye), end(view), tube), &brass),
            (
                Local::tube(end(view - out * ring_l / 2.0), end(view + out * ring_l / 2.0), ring),
                &steel,
            ),
            (Local::tube(end(eye - out * eye_l), end(eye), eye_w), &steel),
        ];
        for (part, finish) in parts {
            if let Some(part) = part {
                fit.add(head.tag, part, finish.clone(), FLAGS, DetailLayer::Fitting)?;
            }
        }
    }
    Ok(())
}

/// G7: the tower plates beside the telescopes.
fn plates(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    let (steel, brass) = (fit.finish(Mat::Dark), fit.finish(Mat::Rail));
    let posts: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::SCOPE_POSTS).collect();
    let heads: Vec<&ParkBox> = boxes.iter().filter(|b| b.site() == site::SCOPE_HEADS).collect();
    let tilt = PLATE_TILT.to_radians();
    for (post, head) in posts.iter().zip(&heads) {
        let k = long_axis(head);
        let along = other(k);
        // The reader stands on the park's side of the plate, facing the view.
        let mut inward = [0.0; 3];
        inward[k] = -post.centre()[k].signum();
        let reader = Vec3::new(inward[0], inward[1], inward[2]);
        let mut c = post.centre();
        c[along] += PLATE_SET * PS;
        let deck = post.lo[UP];
        let (w, h, top, side) = (PLATE_W * PS, PLATE_H * PS, PLATE_TOP * PS, PLATE_POST * PS);
        let mid_y = deck + top - tilt.sin() * h / 2.0;
        let stand = Local::turned(
            Vec3::new(c[0], (deck + mid_y - PLATE_T) / 2.0, c[2]),
            0.0,
            [side, side, mid_y - PLATE_T - deck],
        );
        fit.add(post.tag, stand, steel.clone(), FLAGS, DetailLayer::Fitting)?;
        // The panel rises away from the reader at the tilt; its width is across the reader's view.
        let rise = Vec3::Y * tilt.sin() - reader * tilt.cos();
        let u = rise.cross(Vec3::Y).normalise().unwrap_or(Vec3::X);
        let panel = Local {
            shape: Shape::Box,
            centre: Vec3::new(c[0], mid_y, c[2]),
            axes: [u, rise, u.cross(rise)],
            size: [w, h, PLATE_T],
        };
        fit.add(post.tag, panel, brass.clone(), FLAGS, DetailLayer::Fitting)?;
    }
    Ok(())
}

/// G8: the stairs' nosings and step lights.
fn stairs(fit: &mut Fit<'_>, boxes: &[ParkBox]) -> Result<()> {
    let place = *fit.inputs.place;
    let pave = finish(Mat::Pave, place.tower);
    let (brass, lens) = (fit.finish(Mat::SigRail), fit.finish(Mat::Line));
    let set = fit.inputs.coplanar.set;
    // Every step: the flights' blocks and the treads the park package stands on them.
    let steps: Vec<([f64; 3], [f64; 3])> = fit
        .fixed()
        .iter()
        .filter(|r| {
            r.tag.builder == Builder::Park && r.tag.site == site::STAIRS && r.finish == pave && r.shape == Shape::Box
        })
        .map(|r| study_extent(&place, r))
        .collect();
    for s in boxes.iter().filter(|b| b.site() == site::STAIRS) {
        let within = |lo: &[f64; 3], hi: &[f64; 3]| {
            GROUND_AXES
                .iter()
                .all(|&k| lo[k] >= s.lo[k] - EPS && hi[k] <= s.hi[k] + EPS)
        };
        let treads: Vec<&([f64; 3], [f64; 3])> = steps
            .iter()
            .filter(|(lo, hi)| within(lo, hi) && lo[UP] >= s.top() - EPS)
            .collect();
        let Some(first) = treads.iter().min_by(|a, b| a.1[UP].total_cmp(&b.1[UP])) else {
            return Err(no_host(s.tag).into());
        };
        // The treads stand on the block's high half: the run's axis is the one they are short along.
        let k = if first.1[0] - first.0[0] < s.hi[0] - s.lo[0] - EPS {
            0
        } else {
            2
        };
        let across = other(k);
        let up_run = ((first.0[k] + first.1[k]) / 2.0 - s.centre()[k]).signum();
        let rise = first.1[UP] - s.top();
        let mut edges: Vec<(f64, f64)> = vec![(if up_run > 0.0 { s.lo[k] } else { s.hi[k] }, s.top())];
        edges.extend(
            treads
                .iter()
                .map(|(lo, hi)| (if up_run > 0.0 { lo[k] } else { hi[k] }, hi[UP])),
        );
        for (edge, top) in edges {
            let (mut lo, mut hi) = (s.lo, s.hi);
            let (a, b) = (edge - up_run * set, edge + up_run * NOSING[0]);
            (lo[k], hi[k]) = (a.min(b), a.max(b));
            (lo[across], hi[across]) = (s.lo[across] + set, s.hi[across] - set);
            (lo[UP], hi[UP]) = (top + set - NOSING[1], top + set);
            fit.add(
                s.tag,
                Local::upright(lo, hi),
                brass.clone(),
                SOLID,
                DetailLayer::Fitting,
            )?;
        }
        // The lit slot in the first riser, shining down the flight's approach.
        let [w, h, d] = STEP_LIGHT;
        let mut c = s.centre();
        c[k] = if up_run > 0.0 { s.lo[k] } else { s.hi[k] } - up_run * d / 2.0;
        c[UP] = s.top() - rise / 2.0;
        let mut out = [0.0; 3];
        out[k] = -up_run;
        let slot = Local::facing(
            Vec3::new(c[0], c[1], c[2]),
            Vec3::new(out[0], out[1], out[2]),
            [w, d, h],
        );
        if let Some(slot) = fit.add(s.tag, slot, lens.clone(), FLAGS, DetailLayer::Fitting)? {
            fit.light(slot, STEP_KIND, FRONT);
        }
    }
    Ok(())
}
