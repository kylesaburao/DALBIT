//! The A7 low table (`game::fitout::pieces::low_table`), the house waiting lounge's at its house size: its makeup
//! against `Fitout.loungeTable`'s with its top and legs (the plans' 36 parts), its footprint and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_low_table` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_support;

use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, LowTableFinish, PieceOut, PieceValues, low_table};

/// `Kit.Plan.WAIT_LOUNGE`: the waiting lounge whose table is the house's, `{x0, y0, x1, y1}`.
const WAIT_LOUNGE: &str = "WAIT_LOUNGE";
/// Its x0 and x1 (Luau's list indices).
const X0: &str = "1";
const X1: &str = "3";
/// `Kit.Plan.WAIT_SOFA_D`, `WAIT_GAP` and `WAIT_TABLE_D`: an armchair's side, the gap beside it, the table's depth.
const WAIT_SOFA_D: [&str; 2] = ["Plan", "WAIT_SOFA_D"];
const WAIT_GAP: [&str; 2] = ["Plan", "WAIT_GAP"];
const WAIT_TABLE_D: [&str; 2] = ["Plan", "WAIT_TABLE_D"];
/// The house low table's parts (the plans' count from the mock build of `Hall.waitingLounge`).
const HOUSE_PARTS: usize = 36;
/// The ends with an armchair and a gap beyond the table.
const ENDS: f64 = 2.0;
/// The legs, at the top's corners.
const LEGS: usize = 4;
/// A ring's rails (the apron's, the stretchers').
const RING: usize = 4;
/// The rings: the apron and the stretchers.
const RINGS: usize = 2;
/// The joinery: a tenon and its wedge where each of the two stretchers along local x meets each of its two legs.
const JOINERY: usize = 2 * 2 * 2;
/// The A7 top's parts: the edge band, the border, the inlay and the field; the inlay is decor.
const TOP_PARTS: usize = 4;
const TOP_DECOR: usize = 1;

/// The house low table's length and depth (`Hall.lounge`: between the armchairs and their gaps).
fn house_size() -> (f64, f64) {
    let kit = s::kit();
    let w = |i: &str| kit.number(&["Plan", WAIT_LOUNGE, i]).unwrap();
    let (sd, g) = (kit.number(&WAIT_SOFA_D).unwrap(), kit.number(&WAIT_GAP).unwrap());
    (w(X1) - w(X0) - ENDS * (sd + g), kit.number(&WAIT_TABLE_D).unwrap())
}

fn finish() -> LowTableFinish {
    let key = |k: &str| FinishKey::parse(k).unwrap();
    LowTableFinish {
        field: key(s::FRAME),
        border: key(s::SEAT),
        inlay: key(s::TRIM),
        frame: key(s::FRAME),
        trim: key(s::TRIM),
        joinery: key(s::PIPING),
    }
}

/// The house low table in `frame`, with the house values, and its length and depth.
fn made(frame: &Frame) -> (PieceOut, PieceValues, f64, f64) {
    let v = s::values();
    let (length, depth) = house_size();
    let out = low_table(frame, length, depth, &finish(), &v, s::source()).unwrap();
    (out, v, length, depth)
}

/// Catches a low table that isn't `loungeTable`'s with its A7 top and slim legs: four legs of a section per post
/// segment on a sabot each, the apron and stretcher rings, a tenon and wedge at each stretcher along local x where it
/// meets a leg (decor), and the four-part top with its decor inlay, its field's top at the table's height: the plans'
/// 36 parts.
#[test]
fn a_low_table_is_the_house_a7_table_on_slim_legs() {
    let (out, v, ..) = made(&s::LOCAL);
    let legs = LEGS * (v.post_segs as usize + 1);
    assert_eq!(out.rows.len(), legs + RINGS * RING + JOINERY + TOP_PARTS);
    assert_eq!(out.rows.len(), HOUSE_PARTS, "the plans' count");
    assert!(out.lights.is_empty());
    let k = s::Kinds::of(&out);
    assert_eq!(k.seats, 0);
    assert_eq!(k.of_shape(Shape::Box), HOUSE_PARTS, "every part a box");
    assert_eq!(k.decor, JOINERY + TOP_DECOR, "the tenons, wedges and inlay");
    assert_eq!(k.tilted, 0);
    let field = out.rows.last().unwrap();
    assert!(
        (field.part.centre.z + field.part.size.z * s::HALF - v.table_z).abs() < s::EPS,
        "the top at its height"
    );
}

/// Catches a part outside the low table's footprint: the top's rect, from the floor to the top.
#[test]
fn a_low_table_stays_in_its_footprint() {
    let (out, v, length, depth) = made(&s::LOCAL);
    let (hx, hy) = (length * s::HALF, depth * s::HALF);
    s::inside(&out, Vec3::new(-hx, -hy, 0.0), Vec3::new(hx, hy, v.table_z));
}

/// Catches a turn that moves anything but by the frame: a low table turned a quarter about a moved origin is the
/// unturned one with every part's centre and axes turned about that origin.
#[test]
fn turning_a_low_table_turns_its_parts_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0));
    let (turned, ..) = made(&s::moved(s::QUARTER));
    s::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
