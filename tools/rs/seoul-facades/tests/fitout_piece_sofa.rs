//! The sofa (`game::fitout::pieces::sofa`), the house waiting lounge's at its house size: its makeup against
//! `Fitout.loungeChair`'s (the plans' 35 parts), its Seats, its footprint and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_sofa` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_support;

use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, LoungeFinish, PieceOut, PieceValues, sofa};

/// `Kit.Plan.WAIT_LOUNGE`: the waiting lounge whose sofa is the house's, `{x0, y0, x1, y1}`.
const WAIT_LOUNGE: &str = "WAIT_LOUNGE";
/// Its x0 and x1 (Luau's list indices).
const X0: &str = "1";
const X1: &str = "3";
/// `Kit.Plan.WAIT_SOFA_D` and `WAIT_GAP`: the sofa's depth, and the gap between it and an armchair.
const WAIT_SOFA_D: [&str; 2] = ["Plan", "WAIT_SOFA_D"];
const WAIT_GAP: [&str; 2] = ["Plan", "WAIT_GAP"];
/// The house sofa's parts (the plans' count from the mock build of `Hall.waitingLounge`).
const HOUSE_PARTS: usize = 35;
/// The ends with an arm, and with an armchair and a gap beyond the sofa.
const ENDS: f64 = 2.0;
/// `loungeChair`'s parts before its arms and seats: the toe, four sabots, the body and the back.
const BASE_PARTS: usize = 7;
/// An arm's parts: its body, roll, front and welt.
const ARM_PARTS: usize = 4;
/// A seat's parts besides its tufts: a cushion of four (body, Seat panel, two welts), the back cushion, its welt
/// plate and the throw.
const SEAT_PARTS: usize = 7;
/// A seat's decor parts besides its tufts: the cushion's two welts, the back cushion's welt plate and the throw.
const SEAT_DECOR: usize = 4;

/// The house sofa's length and depth (`Hall.lounge`: the lounge's width less an armchair and a gap at each end).
fn house_size() -> (f64, f64) {
    let kit = s::kit();
    let w = |i: &str| kit.number(&["Plan", WAIT_LOUNGE, i]).unwrap();
    let (sd, g) = (kit.number(&WAIT_SOFA_D).unwrap(), kit.number(&WAIT_GAP).unwrap());
    (w(X1) - w(X0) - ENDS * (sd + g), sd)
}

fn finish() -> LoungeFinish {
    let key = |k: &str| FinishKey::parse(k).unwrap();
    LoungeFinish {
        frame: key(s::FRAME),
        trim: key(s::TRIM),
        seat: key(s::SEAT),
        piping: key(s::PIPING),
        throw: key(s::THROW),
    }
}

/// The house sofa in `frame`, with the house values, and its length and depth.
fn made(frame: &Frame) -> (PieceOut, PieceValues, f64, f64) {
    let v = s::values();
    let (length, depth) = house_size();
    let out = sofa(frame, length, depth, &finish(), &v, s::source()).unwrap();
    (out, v, length, depth)
}

/// Catches a sofa that isn't `loungeChair`'s at the house size: one seat per whole seat pitch between the arms, each
/// a four-part cushion with its Seat panel, a back cushion, its welt plate, its tufts and a leaning throw; with the
/// toe, four sabots, body, back and two arms of four (one a roll), the plans' 35 parts.
#[test]
fn a_sofa_is_the_house_lounge_chair_with_its_seats_tufts_and_throws() {
    let (out, v, length, _) = made(&s::LOCAL);
    let l = &v.lounge;
    let between = length - ENDS * l.arm_w;
    let seats = (between / v.seat_pitch).floor().max(1.0) as usize;
    let seat_w = between / seats as f64 - l.seam_w;
    let tall = l.back_z - l.cushion_top_gap - v.seat_z;
    let tufts = ((seat_w / l.tuft_pitch).round().max(1.0) * (tall / l.tuft_pitch).round().max(1.0)) as usize;
    let arms = ENDS as usize;
    assert_eq!(
        out.rows.len(),
        BASE_PARTS + arms * ARM_PARTS + seats * (SEAT_PARTS + tufts)
    );
    assert_eq!(out.rows.len(), HOUSE_PARTS, "the plans' count");
    assert!(out.lights.is_empty());
    let k = s::Kinds::of(&out);
    assert_eq!(k.seats, seats);
    assert_eq!(
        k.of_shape(Shape::Cyl),
        arms + seats * tufts,
        "the arm rolls and the tufts"
    );
    assert_eq!(
        k.decor,
        arms + seats * (SEAT_DECOR + tufts),
        "the welts, tufts and throws"
    );
    assert_eq!(k.tilted, seats, "a throw per seat");
    s::seats_at_the_seat(&out, &v, &s::LOCAL);
}

/// Catches a part outside the sofa's footprint: its rect grown a welt at the sides and an arm front at the front,
/// from the floor to the back's top.
#[test]
fn a_sofa_stays_in_its_footprint() {
    let (out, v, length, depth) = made(&s::LOCAL);
    let l = &v.lounge;
    let lo = Vec3::new(-length * s::HALF - l.welt_d, -depth * s::HALF, 0.0);
    let hi = Vec3::new(length * s::HALF + l.welt_d, depth * s::HALF + l.door_t, l.back_z);
    s::inside(&out, lo, hi);
}

/// Catches a turn that moves anything but by the frame: a sofa turned a quarter about a moved origin is the unturned
/// one with every part's centre and axes turned about that origin.
#[test]
fn turning_a_sofa_turns_its_parts_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0));
    let (turned, ..) = made(&s::moved(s::QUARTER));
    s::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
