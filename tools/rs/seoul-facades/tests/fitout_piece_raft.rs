//! The raft with its hangers (`game::fitout::pieces::raft`), the house's south raft (`Kit.Plan.SOUTH_RAFT`, hung at
//! `Z_RAFT` from `Z_SOFFIT`): its makeup against `Raft.raft`'s (the plans' 70 parts: 4 fascias, 16 slats with their 32
//! caps, the diffuser, the top panel and 4 hangers of 4 parts) and `Raft.raftLights`' one carrier with its `RaftDown`
//! light; its slats at their pitch, as many as fit; its footprint; and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_raft` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_light_support;
mod fitout_piece_support;

use fitout_piece_light_support as l;
use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, PieceOut, PieceValues, RaftFinish, RaftHeights, raft};

/// `Kit.Plan.SOUTH_RAFT`, `{x0, y0, x1, y1}`, and its indices (Luau's).
const SOUTH_RAFT: [&str; 2] = ["Plan", "SOUTH_RAFT"];
const X0: &str = "1";
const Y0: &str = "2";
const X1: &str = "3";
const Y1: &str = "4";
/// `Kit.Plan.Z_MAIN`, `Z_RAFT` and `Z_SOFFIT`: the floor, the raft's underside and its hangers' tops.
const Z_MAIN: [&str; 2] = ["Plan", "Z_MAIN"];
const Z_RAFT: [&str; 2] = ["Plan", "Z_RAFT"];
const Z_SOFFIT: [&str; 2] = ["Plan", "Z_SOFFIT"];
/// The house raft's parts (the plans' count from the mock build of `Raft.raft` over the south raft).
const HOUSE_PARTS: usize = 70;
/// Its slats there, each with two caps.
const HOUSE_SLATS: usize = 16;
const PER_SLAT: usize = 3;
/// Its fascias, and its hangers of a rod, a turnbuckle and two nuts.
const FASCIAS: usize = 4;
const HANGERS: usize = 4;
const PER_HANGER: usize = 4;
/// A hanger's upright cylinders: its rod and its turnbuckle.
const CYLS: usize = HANGERS * 2;
/// The panels over the slats: the diffuser and the top panel, the solid one.
const PANELS: usize = 2;
/// The solid parts: the fascias and the top panel.
const SOLIDS: usize = FASCIAS + 1;
/// A slat is half its pitch wide.
const HALF_PITCH: f64 = 0.5;

/// The house's south raft's length, depth and heights over its floor.
fn house() -> (f64, f64, RaftHeights) {
    let kit = s::kit();
    let n = |path: [&str; 2]| kit.number(&path).unwrap();
    let r = |i: &str| kit.number(&[SOUTH_RAFT[0], SOUTH_RAFT[1], i]).unwrap();
    let floor = n(Z_MAIN);
    let heights = RaftHeights {
        underside: n(Z_RAFT) - floor,
        soffit: n(Z_SOFFIT) - floor,
    };
    (r(X1) - r(X0), r(Y1) - r(Y0), heights)
}

/// The house raft in `frame`.
fn made(frame: &Frame) -> (PieceOut, PieceValues, RaftFinish) {
    let v = s::values();
    let finish = RaftFinish {
        oak: FinishKey::parse(s::FRAME).unwrap(),
        brass: FinishKey::parse(s::TRIM).unwrap(),
        glow: FinishKey::parse(s::SEAT).unwrap(),
        hanger: FinishKey::parse(s::PIPING).unwrap(),
        carrier: FinishKey::parse(s::THROW).unwrap(),
    };
    let (length, depth, heights) = house();
    (
        raft(frame, length, depth, heights, &finish, &v, s::source()).unwrap(),
        v,
        finish,
    )
}

/// Catches a part lost or added against the house's (the house's slat count included), a part of the wrong shape or
/// flags, or the light not the house's `RaftDown` on the carrier, the last row.
#[test]
fn a_raft_has_the_houses_parts_and_its_light_on_the_carrier() {
    let (out, v, finish) = made(&s::LOCAL);
    assert_eq!(
        FASCIAS + PER_SLAT * HOUSE_SLATS + PANELS + HANGERS * PER_HANGER,
        HOUSE_PARTS
    );
    assert_eq!(out.rows.len(), HOUSE_PARTS + 1, "the house's parts and the carrier");
    let kinds = s::Kinds::of(&out);
    assert_eq!(kinds.of_shape(Shape::Cyl), CYLS);
    assert_eq!(kinds.of_shape(Shape::Box), out.rows.len() - CYLS);
    assert_eq!((kinds.seats, kinds.tilted), (0, 0));
    assert_eq!(kinds.decor, out.rows.len() - SOLIDS);
    let carrier = out.rows.len() - 1;
    assert_eq!(out.rows[carrier].part.finish, finish.carrier);
    l::lights_on(&out, &s::kit(), &v.raft.light, &[carrier]);
}

/// Catches slats off their pitch from the raft's end, a slat outside the fascia, or room left for one more.
#[test]
fn a_rafts_slats_fill_it_at_their_pitch() {
    let v = s::values();
    let r = &v.raft;
    let (length, ..) = house();
    let c = r.slat_centres(length);
    assert_eq!(c.len(), HOUSE_SLATS);
    let w = r.slat_pitch * HALF_PITCH * s::HALF;
    let (lo, hi) = (-length * s::HALF + r.fascia_t, length * s::HALF - r.fascia_t);
    for x in &c {
        let steps = (x + length * s::HALF) / r.slat_pitch;
        assert!((steps - steps.round()).abs() < s::EPS, "on the pitch from the end");
        assert!(x - w >= lo - s::EPS && x + w <= hi + s::EPS, "inside the fascia");
    }
    for pair in c.windows(2) {
        assert!((pair[1] - pair[0] - r.slat_pitch).abs() < s::EPS);
    }
    let (first, last) = (c[0], c[c.len() - 1]);
    assert!(first - r.slat_pitch - w < lo, "no room before the first");
    assert!(last + r.slat_pitch + w > hi, "no room after the last");
}

/// Catches a part outside the raft's plan or between its underside and the soffit.
#[test]
fn a_raft_hangs_in_its_footprint() {
    let (out, ..) = made(&s::LOCAL);
    let (length, depth, h) = house();
    let (hx, hy) = (length * s::HALF, depth * s::HALF);
    s::inside(&out, Vec3::new(-hx, -hy, h.underside), Vec3::new(hx, hy, h.soffit));
}

/// Catches a turn that moves a part or its light off the quarter turn about the origin.
#[test]
fn turning_a_raft_turns_its_parts_and_light_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0));
    let (turned, ..) = made(&s::moved(s::QUARTER));
    l::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
