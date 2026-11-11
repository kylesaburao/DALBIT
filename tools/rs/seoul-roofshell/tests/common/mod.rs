//! Stand-in seats for the Shell's tests (after `seoul_roof_geom_test.py`'s): three towers round a root, each tower edge
//! a straight chain square to its bearing sampled every degree (collinear vertices: no corner but the ends), one with
//! a step out on one ray (a beak), and an arrival shell whose next tower carries a member the return lands on.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use geom::Vec2;
use seoul_core::facts::shell::{ChainSource, ChainVertex, Seat, ShellData, ShellParams};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{MemberFace, MemberSection, Truss};
use seoul_roofshell::build_shell;
use seoul_roofshell::outline::mouth_range;
use seoul_roofshell::turn::wrap;

pub const ROOT: Vec2 = Vec2::new(100.0, -50.0);
pub const BEARINGS_DEG: [f64; 3] = [0.0, 120.0, 240.0];
pub const KEYS: [TowerKey; 3] = [TowerKey::Needle, TowerKey::Gust, TowerKey::SkyGate];
/// Each tower edge's line stands this far from the root, its face SLOT further out.
pub const EDGE_D: f64 = 250.0;
pub const SLOT: f64 = 2.0;
/// Each face's half-angle about its bearing, and the chain's ray step.
pub const HALF_DEG: i32 = 17;
pub const DECK: f64 = 130.0;
/// The beak: tower 0's edge steps out this far on the ray STEP_AT_DEG off its bearing, the step's chord turning
/// STEP_TURN about the root.
pub const STEP_OUT: f64 = 10.0;
pub const STEP_AT_DEG: i32 = -9;
pub const STEP_TURN: f64 = 1e-5;
/// The arrival mouth (towers 1 to 2).
pub const ARRIVAL_MOUTH: usize = 1;
/// The landing member on tower 2, in the edge's own frame (u along its line counter-clockwise from its first point, v
/// in toward the root): its front face from MEMBER_A to MEMBER_B, MEMBER_V in front of the line; the tower edge leaves
/// the line at DETOUR_FROM, runs GAP in front of the member's corner, along its face and back to the line at
/// DETOUR_TO.
pub const MEMBER_A: f64 = 20.0;
pub const MEMBER_B: f64 = 30.0;
pub const MEMBER_V: f64 = 5.0;
pub const DETOUR_FROM: f64 = 12.0;
pub const DETOUR_TO: f64 = 38.0;
pub const GAP: f64 = 2.0;
pub const DEPTH: f64 = 3.3;
pub const WIDTH: f64 = 4.0;
pub const MARGIN: f64 = 1.0;

pub fn params() -> ShellParams {
    ShellParams {
        centre_z: 220.0,
        mouth_crown_z: 180.0,
        mouth_r: 282.0,
        crown_power: 2.0,
        arch_power: 0.5,
        arch_ease: 0.01,
        smooth_max: std::f64::consts::PI,
        smooth_grid: 720,
        normal_step: 0.25,
        focus_back: 120.0,
        rib_pitch: 16.0,
        fan_ref: 360.0,
        fan_max: 400,
        outline_band: 16.0,
        outline_slope: 2.0,
        arrival_axis: None,
        landing_gap: None,
        landing_depth: None,
        landing_width: None,
        landing_margin: None,
    }
}

/// The point where the ray at bearing `a` meets the line square to bearing `b` at distance `d` from the root.
fn on_line(b: f64, d: f64, a: f64) -> Vec2 {
    let r = d / (a - b).cos();
    Vec2::new(ROOT.x + r * a.cos(), ROOT.y + r * a.sin())
}

fn vertex(p: Vec2) -> ChainVertex {
    ChainVertex {
        p,
        source: ChainSource::Bridge,
    }
}

/// Tower n's seat, with or without the step.
pub fn seat(n: usize, step: bool, members: Vec<MemberFace>) -> Seat {
    let b = BEARINGS_DEG[n].to_radians();
    let mut edge = Vec::new();
    for k in -HALF_DEG..=HALF_DEG {
        let a = b + f64::from(k).to_radians();
        let out = if step && k > STEP_AT_DEG { STEP_OUT } else { 0.0 };
        edge.push(vertex(on_line(b, EDGE_D + out, a)));
        if step && k == STEP_AT_DEG {
            edge.push(vertex(on_line(b, EDGE_D + STEP_OUT, a + STEP_TURN)));
        }
    }
    let face = (-HALF_DEG..=HALF_DEG)
        .map(|k| on_line(b, EDGE_D + SLOT, b + f64::from(k).to_radians()))
        .collect();
    Seat {
        key: KEYS[n],
        truss: Truss {
            angle: b,
            z: 120.0,
            w: 4.0,
            h: 15.0,
        },
        spine_section: MemberSection { w: 5.2, h: 16.2 },
        spring: on_line(b, EDGE_D + SLOT, b),
        spring_z: DECK - 8.1,
        deck_z: DECK,
        face,
        edge,
        members,
    }
}

/// The plain shell, tower 0 stepped when `step`.
pub fn plain(step: bool) -> ShellData {
    let seats = (0..3).map(|n| seat(n, step && n == 0, Vec::new())).collect();
    build_shell(ROOT, seats, params()).unwrap()
}

/// Tower 2's edge frame: its first point, the unit along its line and the unit in toward the root.
fn frame2() -> (Vec2, Vec2, Vec2) {
    let b = BEARINGS_DEG[2].to_radians();
    let first = on_line(b, EDGE_D, b - f64::from(HALF_DEG).to_radians());
    (first, Vec2::new(-b.sin(), b.cos()), Vec2::new(-b.cos(), -b.sin()))
}

/// The landing member on tower 2, facing the root.
pub fn member() -> MemberFace {
    let (o, u, v) = frame2();
    let at = |a: f64| o + u * a + v * MEMBER_V;
    MemberFace {
        a: at(MEMBER_A),
        b: at(MEMBER_B),
        out: v,
        z0: 90.0,
        z1: 140.0,
        id: "rig.test.001".into(),
    }
}

/// The arrival shell: mouth ARRIVAL_MOUTH's middle as the axis, the return landing on tower 2's member, tower 2's edge
/// detouring GAP round it.
pub fn arrival() -> ShellData {
    let plain = plain(false);
    let (start, width) = mouth_range(&plain, ARRIVAL_MOUTH).unwrap();
    let mut p = params();
    p.arrival_axis = Some(wrap(start + width / 2.0));
    p.landing_gap = Some(GAP);
    p.landing_depth = Some(DEPTH);
    p.landing_width = Some(WIDTH);
    p.landing_margin = Some(MARGIN);
    let mut t2 = seat(2, false, vec![member()]);
    let (o, u, v) = frame2();
    let along = |q: Vec2| (q - o).dot(u);
    let front = MEMBER_V + GAP;
    let mut edge: Vec<ChainVertex> = t2.edge.iter().filter(|c| along(c.p) <= DETOUR_FROM).cloned().collect();
    edge.push(vertex(o + u * MEMBER_A + v * front));
    edge.push(vertex(o + u * MEMBER_B + v * front));
    edge.extend(t2.edge.iter().filter(|c| along(c.p) >= DETOUR_TO).cloned());
    t2.edge = edge;
    let seats = vec![seat(0, false, Vec::new()), seat(1, false, Vec::new()), t2];
    build_shell(ROOT, seats, p).unwrap()
}
