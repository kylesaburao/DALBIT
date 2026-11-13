//! The post lantern (`game::fitout::pieces::post_lantern`), the street's seokdeung lantern: its makeup against
//! `StreetKit.lantern`'s (the plans' 15 parts: the footing, shaft, band and cap, and the seokdeung's 11, every one a
//! box, the seokdeung's core the one decor part with the one `Seokdeung` light), its pedestal's values read from the
//! ground district's module, the fire's middle at a standing head's height, its footprint, and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_post_lantern` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_light_support;
mod fitout_piece_support;

use fitout_piece_light_support as l;
use fitout_piece_support as s;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{
    DISTRICT_NAME, DISTRICT_PATH, Frame, PieceOut, PieceValues, PostLanternFinish, PostLanternValues, SeokdeungFinish,
    cap_top, post_lantern,
};

/// The house post lantern's parts (the plans' count: `StreetKit.lantern`'s pedestal and `Hall.seokdeung`).
const HOUSE_PARTS: usize = 15;
/// The pedestal's parts, before the seokdeung's.
const PEDESTAL: usize = 4;
/// The seokdeung's core in its own rows: after its base, shaft, platform and four posts.
const SEOK_CORE: usize = 7;
/// The core in the post lantern's rows.
const CORE: usize = PEDESTAL + SEOK_CORE;
/// The band stands proud on both sides of its shaft.
const SIDES: f64 = 2.0;

/// The pedestal's values, from Kit and the ground district's module.
fn post_values() -> PostLanternValues {
    let repo = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let district = Kit::load_module(&repo, DISTRICT_PATH, DISTRICT_NAME).unwrap();
    PostLanternValues::read(&s::kit(), &district).unwrap().0
}

/// The house post lantern in `frame`.
fn made(frame: &Frame, post: &PostLanternValues) -> (PieceOut, PieceValues) {
    let v = s::values();
    let finish = PostLanternFinish {
        foot: FinishKey::parse(s::PIPING).unwrap(),
        band: FinishKey::parse(s::TRIM).unwrap(),
        seokdeung: SeokdeungFinish {
            stone: FinishKey::parse(s::FRAME).unwrap(),
            fire: FinishKey::parse(s::SEAT).unwrap(),
        },
    };
    (post_lantern(frame, &finish, &v, post, s::source()).unwrap(), v)
}

/// Catches a part lost or added against the house's, a part not a box, the core not the one decor part, its light
/// not the house's `Seokdeung` on it, or the fire's middle off a standing head's height.
#[test]
fn a_post_lantern_has_the_houses_parts_and_its_fire_at_head_height() {
    let post = post_values();
    let (out, v) = made(&s::LOCAL, &post);
    assert_eq!(out.rows.len(), HOUSE_PARTS);
    let kinds = s::Kinds::of(&out);
    assert_eq!(kinds.of_shape(Shape::Box), HOUSE_PARTS);
    assert_eq!((kinds.decor, kinds.seats, kinds.tilted), (1, 0, 0));
    assert!(!out.rows[CORE].flags.collide);
    l::lights_on(&out, &s::kit(), &v.seokdeung.light, &[CORE]);
    assert!((out.rows[CORE].part.centre.z - post.avatar_h).abs() < s::EPS);
}

/// Catches a part outside the widest square (the footing, the cap or the seokdeung's) or past the finial, or a
/// pedestal off its floor.
#[test]
fn a_post_lantern_stands_in_its_footprint() {
    let post = post_values();
    let (out, v) = made(&s::LOCAL, &post);
    let k = &v.seokdeung;
    let band = post.shaft + SIDES * post.recess;
    let widest = [post.foot, post.cap, band, k.side, k.deck, k.eave];
    let half = widest.into_iter().fold(0.0, f64::max) * s::HALF;
    let top = cap_top(&v, &post) + k.shaft_top + k.deck_t + k.box_h + k.eave_t + k.roof_t + k.finial_h;
    s::inside(&out, Vec3::new(-half, -half, 0.0), Vec3::new(half, half, top));
    let low = out
        .rows
        .iter()
        .map(|r| r.part.centre.z - r.part.size.z * s::HALF)
        .fold(f64::INFINITY, f64::min);
    assert!(low.abs() < s::EPS, "its footing on the floor");
}

/// Catches a turn that moves a part or its light off the quarter turn about the origin.
#[test]
fn turning_a_post_lantern_turns_its_parts_and_light_about_the_origin() {
    let post = post_values();
    let (still, _) = made(&s::moved(0.0), &post);
    let (turned, _) = made(&s::moved(s::QUARTER), &post);
    l::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
