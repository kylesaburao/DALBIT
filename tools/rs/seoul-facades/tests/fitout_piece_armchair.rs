//! The armchair (`game::fitout::pieces::armchair`), the house waiting lounge's at its house size: its makeup against
//! `Fitout.loungeChair`'s (the plans' 22 parts), its Seat, its footprint and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_armchair` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_support;

use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, LoungeFinish, PieceOut, PieceValues, armchair};

/// `Kit.Plan.WAIT_SOFA_D`: the house armchair's side (`Hall.lounge`: a square at each end of the table).
const WAIT_SOFA_D: [&str; 2] = ["Plan", "WAIT_SOFA_D"];
/// The house armchair's parts (the plans' count from the mock build of `Hall.waitingLounge`).
const HOUSE_PARTS: usize = 22;
/// An armchair's arms.
const ARMS: usize = 2;
/// `loungeChair`'s parts before its arms and seats: the toe, four sabots, the body and the back.
const BASE_PARTS: usize = 7;
/// An arm's parts: its body, roll, front and welt.
const ARM_PARTS: usize = 4;
/// An untufted seat's parts: a cushion of four (body, Seat panel, two welts), the back cushion, its welt plate and
/// the throw.
const SEAT_PARTS: usize = 7;
/// An untufted seat's decor parts: the cushion's two welts, the back cushion's welt plate and the throw.
const SEAT_DECOR: usize = 4;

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

/// The house armchair in `frame`, with the house values, and its side.
fn made(frame: &Frame) -> (PieceOut, PieceValues, f64) {
    let v = s::values();
    let side = s::kit().number(&WAIT_SOFA_D).unwrap();
    (
        armchair(frame, side, side, &finish(), &v, s::source()).unwrap(),
        v,
        side,
    )
}

/// Catches an armchair that isn't `loungeChair`'s as the waiting lounge sets it: the house's seats between its narrow
/// arms, each a four-part cushion with its Seat panel, a back cushion, its welt plate and a leaning throw, no tufts;
/// with the toe, four sabots, body, back and two arms of four (one a roll), the plans' 22 parts.
#[test]
fn an_armchair_is_the_house_lounge_chair_with_its_seat_and_throw() {
    let (out, v, side) = made(&s::LOCAL);
    let l = &v.lounge;
    let seats = l.armchair_seats as usize;
    assert_eq!(out.rows.len(), BASE_PARTS + ARMS * ARM_PARTS + seats * SEAT_PARTS);
    assert_eq!(out.rows.len(), HOUSE_PARTS, "the plans' count");
    assert!(out.lights.is_empty());
    let k = s::Kinds::of(&out);
    assert_eq!(k.seats, seats);
    assert_eq!(k.of_shape(Shape::Cyl), ARMS, "the arm rolls, no tufts");
    assert_eq!(k.decor, ARMS + seats * SEAT_DECOR, "the welts and throws");
    assert_eq!(k.tilted, seats, "a throw per seat");
    s::seats_at_the_seat(&out, &v, &s::LOCAL);
    // the seat between the arms is the house's width less its two arms
    let seat = out.rows.iter().find(|r| r.flags.seat).unwrap();
    let between = side - ARMS as f64 * l.armchair_arm_w;
    assert!((seat.part.size.x - (between / seats as f64 - l.seam_w)).abs() < s::EPS);
}

/// Catches a part outside the armchair's footprint: its square grown a welt at the sides and an arm front at the
/// front, from the floor to the back's top.
#[test]
fn an_armchair_stays_in_its_footprint() {
    let (out, v, side) = made(&s::LOCAL);
    let l = &v.lounge;
    let h = side * s::HALF;
    s::inside(
        &out,
        Vec3::new(-h - l.welt_d, -h, 0.0),
        Vec3::new(h + l.welt_d, h + l.door_t, l.back_z),
    );
}

/// Catches a turn that moves anything but by the frame: an armchair turned a quarter about a moved origin is the
/// unturned one with every part's centre and axes turned about that origin.
#[test]
fn turning_an_armchair_turns_its_parts_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0));
    let (turned, ..) = made(&s::moved(s::QUARTER));
    s::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
