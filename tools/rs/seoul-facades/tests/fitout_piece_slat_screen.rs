//! The shared slat screen (`game::fitout::pieces::slat_screen`, the port of `Fitout.luau` `slatScreen`), with the house
//! values read from Kit, at each of the house's screens (`Plan.HWA_SCREENS`, `Plan.DOOR_H` high):
//! - its makeup: the plinth, the frame's four members and one slat per whole slat pitch between the posts, all solid,
//!   no light, its rows' calls counting up from the source's. It fails when a part is lost or added against
//!   `slatScreen`, or a slat count drifts from its rule;
//! - its footprint: every part inside its length, its thickness and its height. It fails when a member or slat
//!   overhangs the screen;
//! - its turn: turning the frame turns every part about the origin and changes nothing else. It fails when a part is
//!   laid outside the frame's turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_slat_screen` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use kit::Kit;
use kit::Value;
use seoul_core::finishes::FinishKey;
use seoul_facades::game::fitout::pieces::{Frame, PieceOut, PieceValues, SlatScreenFinish, slat_screen};
use seoul_facades::names::{Builder, Helper};
use seoul_facades::study::PieceTag;

/// `Kit.Plan.HWA_SCREENS`: the house's screens, plan rects.
const SCREENS: [&str; 2] = ["Plan", "HWA_SCREENS"];
/// `Kit.Plan.DOOR_H`: the house screens' height.
const DOOR_H: [&str; 2] = ["Plan", "DOOR_H"];
/// The parts besides the slats: the plinth and the frame's four members.
const FIXED: usize = 5;
/// Three finishes the screen takes (any palette keys).
const PLINTH: &str = "P:BlackStone";
const FRAME: &str = "P:Walnut";
const SLAT: &str = "P:Oak";
/// Positions agree to this.
const EPS: f64 = 1e-9;
/// A plan rect's fields: x0, y0, x1, y1.
const RECT: usize = 4;

/// The checkout's root.
fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The source tag the screen's rows take.
fn source() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 1,
        call: 10,
    }
}

/// The house values, the house screens' lengths (each rect's long side) and their height.
fn house() -> (PieceValues, Vec<f64>, f64) {
    let kit = Kit::load(&repo()).unwrap();
    let (v, _) = PieceValues::read(&kit).unwrap();
    let lengths = kit
        .list(&SCREENS)
        .unwrap()
        .iter()
        .map(|r| {
            let Value::Table(t) = r else {
                panic!("a screen is a rect")
            };
            let n: Vec<f64> = t
                .list()
                .iter()
                .map(|x| match x {
                    Value::Number(n) => *n,
                    _ => panic!("a rect holds numbers"),
                })
                .collect();
            assert_eq!(n.len(), RECT);
            (n[2] - n[0]).max(n[3] - n[1])
        })
        .collect();
    (v, lengths, kit.number(&DOOR_H).unwrap())
}

/// The screen `length` long and `height` high in `frame`.
fn made(frame: &Frame, length: f64, height: f64, v: &PieceValues) -> PieceOut {
    let finish = SlatScreenFinish {
        plinth: FinishKey::parse(PLINTH).unwrap(),
        frame: FinishKey::parse(FRAME).unwrap(),
        slat: FinishKey::parse(SLAT).unwrap(),
    };
    slat_screen(frame, length, height, &finish, v, source()).unwrap()
}

#[test]
fn a_slat_screen_has_its_plinth_frame_and_slats_inside_its_footprint() {
    let (v, lengths, height) = house();
    let s = &v.slat_screen;
    let frame = Frame {
        origin: Vec3::new(0.0, 0.0, 0.0),
        yaw: 0.0,
    };
    for length in lengths {
        let out = made(&frame, length, height, &v);
        let slats = ((length - 2.0 * s.mullion) / s.pitch).floor().max(1.0) as usize;
        assert_eq!(out.rows.len(), FIXED + slats, "a {length} screen");
        assert!(out.lights.is_empty());
        for (k, r) in out.rows.iter().enumerate() {
            assert!(r.flags.collide && r.flags.shadow && !r.flags.seat, "row {k} solid");
            assert_eq!(r.part.tag.call, source().call + u32::try_from(k).unwrap());
            let (c, h) = (r.part.centre, r.part.size * 0.5);
            assert!(
                c.x - h.x >= -length / 2.0 - EPS && c.x + h.x <= length / 2.0 + EPS,
                "row {k} in its length"
            );
            assert!(
                c.y - h.y >= -s.t / 2.0 - EPS && c.y + h.y <= s.t / 2.0 + EPS,
                "row {k} in its thickness"
            );
            assert!(c.z - h.z >= -EPS && c.z + h.z <= height + EPS, "row {k} in its height");
        }
        for r in &out.rows[FIXED..] {
            assert!((r.part.size.x - s.slat_w).abs() < EPS, "a slat's width");
            assert!((r.part.size.y - s.slat_t).abs() < EPS, "a slat's depth");
        }
    }
}

#[test]
fn turning_a_slat_screen_turns_its_parts_about_the_origin() {
    let (v, lengths, height) = house();
    let origin = Vec3::new(40.0, -12.0, 3.0);
    let length = lengths[0];
    let still = made(&Frame { origin, yaw: 0.0 }, length, height, &v);
    let turned = made(&Frame { origin, yaw: 90.0 }, length, height, &v);
    assert_eq!(still.rows.len(), turned.rows.len());
    for (a, b) in still.rows.iter().zip(&turned.rows) {
        let d = a.part.centre - origin;
        let quarter = origin + Vec3::new(-d.y, d.x, d.z);
        assert!(
            (b.part.centre - quarter).length() < EPS,
            "{:?} to {:?}",
            a.part.centre,
            b.part.centre
        );
        assert!((a.part.size - b.part.size).length() < EPS);
        assert_eq!(a.flags, b.flags);
        assert_eq!(a.part.finish, b.part.finish);
        assert_eq!(a.part.tag, b.part.tag);
    }
}
