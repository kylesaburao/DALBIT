//! The hanji lantern (`game::fitout::pieces::hanji_lantern`), the house's L5 lantern at its house size and place
//! (hung from the main floor's soffit): its makeup against `Hall.lantern`'s (the plans' 21 parts: 19 boxes and the two
//! cables, all decor, the paper and the cables casting no shadow, with the one `Lantern` light in the paper), the
//! standing form without its cables, the middle rail at the house's split, its footprint, and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_hanji_lantern` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_light_support;
mod fitout_piece_support;

use fitout_piece_light_support as l;
use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, HanjiHang, HanjiLanternFinish, PieceOut, PieceValues, hanji_lantern};

/// `Kit.Detail.LANTERN_Z0`: the house lantern's posts' foot over the main floor.
const LANTERN_Z0: [&str; 2] = ["Detail", "LANTERN_Z0"];
/// `Kit.Plan.Z_MAIN` and `Z_SOFFIT`: the main floor and the soffit its cables reach.
const Z_MAIN: [&str; 2] = ["Plan", "Z_MAIN"];
const Z_SOFFIT: [&str; 2] = ["Plan", "Z_SOFFIT"];
/// The house lantern's parts (the plans' count from the mock build of `Hall.lantern`).
const HOUSE_PARTS: usize = 21;
/// Its cables, which a standing lantern has none of.
const CABLES: usize = 2;
/// The paper's row: after the four posts and the twelve rails.
const PAPER: usize = 16;
/// The middle rails' rows: the second ring of four.
const MIDDLE: std::ops::Range<usize> = 8..12;

/// The house's hanging place over its floor: the foot plate's underside and the soffit.
fn house_hang(v: &PieceValues) -> HanjiHang {
    let kit = s::kit();
    let floor = kit.number(&Z_MAIN).unwrap();
    HanjiHang::Hanging {
        foot: kit.number(&LANTERN_Z0).unwrap() - v.hanji_lantern.cap_t,
        soffit: kit.number(&Z_SOFFIT).unwrap() - floor,
    }
}

/// The house-size lantern in `frame`, hung as the house's when `hung`, else standing.
fn made(frame: &Frame, hung: bool) -> (PieceOut, PieceValues, HanjiHang) {
    let v = s::values();
    let finish = HanjiLanternFinish {
        frame: FinishKey::parse(s::FRAME).unwrap(),
        paper: FinishKey::parse(s::SEAT).unwrap(),
        cable: FinishKey::parse(s::TRIM).unwrap(),
    };
    let hang = if hung { house_hang(&v) } else { HanjiHang::Standing };
    let h = &v.hanji_lantern;
    let out = hanji_lantern(frame, h.width, h.height, hang, &finish, &v, s::source()).unwrap();
    (out, v, hang)
}

/// Catches a part lost or added against the house's, a part of the wrong shape, a part that collides, the shadows on
/// the wrong parts, or the light not the house's `Lantern` in the paper; and a standing lantern keeping its cables.
#[test]
fn a_hanji_lantern_has_the_houses_parts_and_its_light_in_the_paper() {
    let (out, v, _) = made(&s::LOCAL, true);
    assert_eq!(out.rows.len(), HOUSE_PARTS);
    let kinds = s::Kinds::of(&out);
    assert_eq!(kinds.of_shape(Shape::Cyl), CABLES);
    assert_eq!(kinds.of_shape(Shape::Box), HOUSE_PARTS - CABLES);
    assert_eq!((kinds.decor, kinds.seats, kinds.tilted), (HOUSE_PARTS, 0, 0));
    for (k, r) in out.rows.iter().enumerate() {
        let unshadowed = k == PAPER || r.part.shape == Shape::Cyl;
        assert_eq!(r.flags.shadow, !unshadowed, "row {k}'s shadow");
    }
    l::lights_on(&out, &s::kit(), &v.hanji_lantern.light, &[PAPER]);
    let (standing, ..) = made(&s::LOCAL, false);
    assert_eq!(standing.rows.len(), HOUSE_PARTS - CABLES);
    assert_eq!(s::Kinds::of(&standing).of_shape(Shape::Cyl), 0);
    l::lights_on(&standing, &s::kit(), &v.hanji_lantern.light, &[PAPER]);
}

/// Catches a part outside the lantern's square or between its foot and its soffit, a standing lantern off its floor,
/// or the middle rail off the house's split.
#[test]
fn a_hanji_lantern_hangs_in_its_footprint_and_stands_on_its_floor() {
    let (out, v, hang) = made(&s::LOCAL, true);
    let h = &v.hanji_lantern;
    let half = h.width * s::HALF;
    let HanjiHang::Hanging { foot, soffit } = hang else {
        unreachable!()
    };
    s::inside(&out, Vec3::new(-half, -half, foot), Vec3::new(half, half, soffit));
    for r in &out.rows[MIDDLE] {
        let want = foot + h.cap_t + h.split;
        assert!((r.part.centre.z - want).abs() < s::EPS, "a middle rail at the split");
    }
    let (standing, ..) = made(&s::LOCAL, false);
    let top = h.cap_t + h.height + h.cap_t;
    s::inside(&standing, Vec3::new(-half, -half, 0.0), Vec3::new(half, half, top));
    let low = standing
        .rows
        .iter()
        .map(|r| r.part.centre.z - r.part.size.z * s::HALF)
        .fold(f64::INFINITY, f64::min);
    assert!(low.abs() < s::EPS, "its foot on the floor");
}

/// Catches a turn that moves a part or its light off the quarter turn about the origin.
#[test]
fn turning_a_hanji_lantern_turns_its_parts_and_light_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0), true);
    let (turned, ..) = made(&s::moved(s::QUARTER), true);
    l::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
