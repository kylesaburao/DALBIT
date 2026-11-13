//! The seokdeung (`game::fitout::pieces::seokdeung`), the house's G5 stone lantern at its house base: its makeup
//! against `Hall.seokdeung`'s (the plans' 11 parts, every one a box, the glowing core the one decor part and the one
//! `Seokdeung` light on it), its footprint and height from Kit, a bed below the floor, and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_seokdeung` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_light_support;
mod fitout_piece_support;

use fitout_piece_light_support as l;
use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, PieceOut, PieceValues, SeokdeungFinish, seokdeung};

/// The house seokdeung's parts (the plans' count from the mock build of `Hall.seokdeung`).
const HOUSE_PARTS: usize = 11;
/// The core's row: after the base, the shaft, the platform and the four firebox posts.
const CORE: usize = 7;
/// A bed this far under the floor (a basin's).
const BED: f64 = -0.5;

/// The house seokdeung in `frame`, its base from `bed`.
fn made(frame: &Frame, bed: f64) -> (PieceOut, PieceValues, SeokdeungFinish) {
    let v = s::values();
    let finish = SeokdeungFinish {
        stone: FinishKey::parse(s::FRAME).unwrap(),
        fire: FinishKey::parse(s::TRIM).unwrap(),
    };
    let out = seokdeung(frame, v.seokdeung.side, bed, &finish, &v, s::source()).unwrap();
    (out, v, finish)
}

/// Catches a part lost or added against the house's, a part not a box, the core not the one lit decor part, or its
/// light not the house's `Seokdeung` on it.
#[test]
fn a_seokdeung_has_the_houses_parts_and_its_light_in_the_core() {
    let (out, v, finish) = made(&s::LOCAL, 0.0);
    assert_eq!(out.rows.len(), HOUSE_PARTS);
    let kinds = s::Kinds::of(&out);
    assert_eq!(kinds.of_shape(Shape::Box), HOUSE_PARTS);
    assert_eq!((kinds.decor, kinds.seats, kinds.tilted), (1, 0, 0));
    let core = &out.rows[CORE];
    assert!(!core.flags.collide && !core.flags.shadow, "the core is lit decor");
    assert_eq!(core.part.finish, finish.fire);
    assert!((core.part.size.x - v.seokdeung.core).abs() < s::EPS);
    l::lights_on(&out, &s::kit(), &v.seokdeung.light, &[CORE]);
}

/// Catches a part outside the widest square (the base, the platform or the eave) or past the finial's top, a base
/// that doesn't start at its bed, or the house's heights summed wrongly.
#[test]
fn a_seokdeung_stands_in_its_footprint_from_its_bed() {
    for bed in [0.0, BED] {
        let (out, v, _) = made(&s::LOCAL, bed);
        let k = &v.seokdeung;
        let half = k.side.max(k.deck).max(k.eave) * s::HALF;
        let top = k.shaft_top + k.deck_t + k.box_h + k.eave_t + k.roof_t + k.finial_h;
        s::inside(&out, Vec3::new(-half, -half, bed), Vec3::new(half, half, top));
        let low = out
            .rows
            .iter()
            .map(|r| r.part.centre.z - r.part.size.z * s::HALF)
            .fold(f64::INFINITY, f64::min);
        let high = out
            .rows
            .iter()
            .map(|r| r.part.centre.z + r.part.size.z * s::HALF)
            .fold(f64::NEG_INFINITY, f64::max);
        assert!((low - bed).abs() < s::EPS && (high - top).abs() < s::EPS);
    }
}

/// Catches a turn that moves a part or its light off the quarter turn about the origin.
#[test]
fn turning_a_seokdeung_turns_its_parts_and_light_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0), 0.0);
    let (turned, ..) = made(&s::moved(s::QUARTER), 0.0);
    l::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
