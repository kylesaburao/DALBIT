//! The fit-out's shared pieces (`game::fitout::pieces`), with the house values read from Kit: the bench at the house's
//! depth has its two kicked plinths and battens, an odd number of slats and one Seat per whole seat pitch on its middle
//! slat at the seat's height; every part stays inside its footprint; its rows' calls count up from the source's; and
//! turning its frame turns every part about the origin, nothing else.
//!
//! Run: `cargo test -p seoul-facades --test fitout_pieces` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_facades::game::fitout::pieces::{BenchFinish, Frame, PieceOut, PieceValues, bench};
use seoul_facades::names::{Builder, Helper};
use seoul_facades::study::PieceTag;

/// `Kit.Plan.LOBBY_BENCH_D`: the house lobby bench's depth.
const BENCH_D: [&str; 2] = ["Plan", "LOBBY_BENCH_D"];
/// The seats the test bench is long enough for.
const SEATS: f64 = 3.0;
/// Two finishes the bench takes (any palette keys).
const PLINTH: &str = "P:BlackStone";
const TIMBER: &str = "P:Walnut";
/// Positions agree to this.
const EPS: f64 = 1e-9;

/// The checkout's root.
fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The source tag the bench's rows take.
fn source() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 1,
        call: 10,
    }
}

/// The bench `length` long at the house depth, in `frame`, with the house values.
fn made(frame: &Frame, length: f64) -> (PieceOut, PieceValues, f64) {
    let kit = Kit::load(&repo()).unwrap();
    let (v, _) = PieceValues::read(&kit).unwrap();
    let depth = kit.number(&BENCH_D).unwrap();
    let finish = BenchFinish {
        plinth: FinishKey::parse(PLINTH).unwrap(),
        timber: FinishKey::parse(TIMBER).unwrap(),
    };
    (bench(frame, length, depth, &finish, &v, source()).unwrap(), v, depth)
}

#[test]
fn a_bench_has_its_plinths_slats_and_seats() {
    let kit = Kit::load(&repo()).unwrap();
    let (v, _) = PieceValues::read(&kit).unwrap();
    let frame = Frame {
        origin: Vec3::new(0.0, 0.0, 0.0),
        yaw: 0.0,
    };
    let length = SEATS * v.seat_pitch;
    let (out, v, depth) = made(&frame, length);
    let b = &v.bench;
    let fit = ((depth + b.slat_gap) / (b.slat_w + b.slat_gap)).floor() as usize;
    let slats = if fit.is_multiple_of(2) { fit - 1 } else { fit };
    // Per plinth its body, kick and batten; the slats but the middle; a Seat per pitch.
    let seats = SEATS as usize;
    assert_eq!(out.rows.len(), 2 * 3 + (slats - 1) + seats);
    assert!(out.lights.is_empty());
    let sitting: Vec<_> = out.rows.iter().filter(|r| r.flags.seat).collect();
    assert_eq!(sitting.len(), seats);
    for r in &sitting {
        assert!((r.part.centre.y).abs() < EPS, "a Seat on the middle slat");
        assert!(
            (r.part.centre.z + r.part.size.z / 2.0 - v.seat_z).abs() < EPS,
            "its top at the seat"
        );
        assert!((r.part.size.z - v.seat_t).abs() < EPS);
    }
    for (k, r) in out.rows.iter().enumerate() {
        assert_eq!(r.part.tag.call, source().call + u32::try_from(k).unwrap());
        let (c, h) = (r.part.centre, r.part.size * 0.5);
        assert!(
            c.x - h.x >= -length / 2.0 - EPS && c.x + h.x <= length / 2.0 + EPS,
            "row {k} in its length"
        );
        assert!(
            c.y - h.y >= -depth / 2.0 - EPS && c.y + h.y <= depth / 2.0 + EPS,
            "row {k} in its depth"
        );
        assert!(
            c.z - h.z >= -EPS && c.z + h.z <= v.seat_z + EPS,
            "row {k} in its height"
        );
    }
}

#[test]
fn turning_a_bench_turns_its_parts_about_the_origin() {
    let origin = Vec3::new(40.0, -12.0, 3.0);
    let length = 7.0;
    let (still, ..) = made(&Frame { origin, yaw: 0.0 }, length);
    let (turned, ..) = made(&Frame { origin, yaw: 90.0 }, length);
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
    }
}
