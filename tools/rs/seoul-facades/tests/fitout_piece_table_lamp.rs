//! The table lamp (`game::fitout::pieces::table_lamp`), the house's brass lamp: its makeup against
//! `Fitout.detailedLamp`'s square kind (the plans' 6 parts, every one a decor box, the shade the one casting no
//! shadow, with the one `Lamp` light), its footprint and height from Kit, and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_table_lamp` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_light_support;
mod fitout_piece_support;

use fitout_piece_light_support as l;
use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, PieceOut, PieceValues, TableLampFinish, table_lamp};

/// The house lamp's parts (the plans' count from the mock build of `Fitout.lamp`, its brass kind).
const HOUSE_PARTS: usize = 6;
/// The shade's row: after the foot, the stem and the collar.
const SHADE: usize = 3;
/// A collar stands proud on both sides of its stem.
const SIDES: f64 = 2.0;

/// The house lamp in `frame`.
fn made(frame: &Frame) -> (PieceOut, PieceValues, TableLampFinish) {
    let v = s::values();
    let finish = TableLampFinish {
        metal: FinishKey::parse(s::TRIM).unwrap(),
        shade: FinishKey::parse(s::SEAT).unwrap(),
    };
    (table_lamp(frame, &finish, &v, s::source()).unwrap(), v, finish)
}

/// Catches a part lost or added against the house's, a part not a decor box, the shade casting a shadow or another
/// part not, or the light not the house's `Lamp` in the shade.
#[test]
fn a_table_lamp_has_the_houses_parts_and_its_light_in_the_shade() {
    let (out, v, finish) = made(&s::LOCAL);
    assert_eq!(out.rows.len(), HOUSE_PARTS);
    let kinds = s::Kinds::of(&out);
    assert_eq!(kinds.of_shape(Shape::Box), HOUSE_PARTS);
    assert_eq!((kinds.decor, kinds.seats, kinds.tilted), (HOUSE_PARTS, 0, 0));
    for (k, r) in out.rows.iter().enumerate() {
        assert_eq!(r.flags.shadow, k != SHADE, "row {k}'s shadow");
    }
    assert_eq!(out.rows[SHADE].part.finish, finish.shade);
    l::lights_on(&out, &s::kit(), &v.table_lamp.light, &[SHADE]);
}

/// Catches a part outside the widest square (the foot, the collar or the shade), below the table top or past the
/// finial's top.
#[test]
fn a_table_lamp_stands_in_its_footprint() {
    let (out, v, _) = made(&s::LOCAL);
    let t = &v.table_lamp;
    let collar = t.stem + SIDES * v.collar_d;
    let half = t.base.max(t.shade).max(collar) * s::HALF;
    let top = t.base_h + t.shade_h + t.cap_t + t.finial;
    s::inside(&out, Vec3::new(-half, -half, 0.0), Vec3::new(half, half, top));
    let high = out
        .rows
        .iter()
        .map(|r| r.part.centre.z + r.part.size.z * s::HALF)
        .fold(f64::NEG_INFINITY, f64::max);
    assert!((high - top).abs() < s::EPS);
}

/// Catches a turn that moves a part or its light off the quarter turn about the origin.
#[test]
fn turning_a_table_lamp_turns_its_parts_and_light_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0));
    let (turned, ..) = made(&s::moved(s::QUARTER));
    l::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
