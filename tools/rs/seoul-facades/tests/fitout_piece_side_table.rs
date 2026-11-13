//! The round side table (`game::fitout::pieces::side_table`), the house's HWA side table at its house size: its
//! makeup against `Fitout.roundTable`'s with a turned pedestal and a disc base (the plans' 12 parts, one more with
//! its rim), its footprint and its yaw turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_side_table` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_support;

use fitout_piece_support as s;
use geom::Vec3;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{Frame, PieceOut, PieceValues, SideTableFinish, side_table};

/// `Kit.Plan.WEST_NOOK_SIDE_R`: the house side table's radius (HWA's reading nook).
const WEST_NOOK_SIDE_R: [&str; 2] = ["Plan", "WEST_NOOK_SIDE_R"];
/// The house side table's parts without its rim (the plans' count for `Fitout.roundTable`).
const HOUSE_PARTS: usize = 12;
/// The disc base, its rim band and the top; the band is decor.
const DISCS: usize = 3;
/// The pedestal's collars, at its foot and its top (decor).
const COLLARS: usize = 2;
/// The rim, when the table has one (decor).
const RIM: usize = 1;

fn finish(rim: bool) -> SideTableFinish {
    let key = |k: &str| FinishKey::parse(k).unwrap();
    SideTableFinish {
        frame: key(s::FRAME),
        trim: key(s::TRIM),
        rim: rim.then(|| key(s::TRIM)),
    }
}

/// The house side table in `frame`, with or without its rim, the house values and its radius.
fn made(frame: &Frame, rim: bool) -> (PieceOut, PieceValues, f64) {
    let v = s::values();
    let r = s::kit().number(&WEST_NOOK_SIDE_R).unwrap();
    (side_table(frame, r, &finish(rim), &v, s::source()).unwrap(), v, r)
}

/// Catches a side table that isn't `roundTable`'s as the house's side table sets it: a disc base with its rim band
/// on its sabots, a turned pedestal of a section per post segment with its two collars, and the top, every part an
/// upright Cyl: the plans' 12 parts, and one more, the rim, when given.
#[test]
fn a_side_table_is_the_house_round_table_on_a_turned_pedestal() {
    for rim in [false, true] {
        let (out, v, _) = made(&s::LOCAL, rim);
        let parts = DISCS + v.side_table.sabots as usize + v.post_segs as usize + COLLARS + usize::from(rim) * RIM;
        assert_eq!(out.rows.len(), parts);
        assert_eq!(out.rows.len(), HOUSE_PARTS + usize::from(rim) * RIM, "the plans' count");
        assert!(out.lights.is_empty());
        let k = s::Kinds::of(&out);
        assert_eq!(k.seats, 0);
        assert_eq!(k.of_shape(Shape::Cyl), parts, "every part a Cyl");
        assert_eq!(
            k.decor,
            1 + COLLARS + usize::from(rim) * RIM,
            "the base's band, the collars and the rim"
        );
        assert_eq!(k.tilted, 0, "every Cyl upright");
        let top = out
            .rows
            .iter()
            .map(|r| r.part.centre.z + r.part.size.x * s::HALF)
            .fold(f64::MIN, f64::max);
        assert!((top - v.table_z).abs() < s::EPS, "the top at its height");
    }
}

/// Catches a part outside the side table's footprint: the top's circle (grown by the rim when there is one), from
/// the floor to the top.
#[test]
fn a_side_table_stays_in_its_footprint() {
    for rim in [false, true] {
        let (out, v, r) = made(&s::LOCAL, rim);
        let reach = r + if rim { v.side_table.brass_line_d } else { 0.0 };
        s::inside(&out, Vec3::new(-reach, -reach, 0.0), Vec3::new(reach, reach, v.table_z));
        for row in &out.rows {
            let c = row.part.centre;
            assert!(
                c.x.hypot(c.y) + row.part.size.y * s::HALF <= reach + s::EPS,
                "inside the circle"
            );
        }
    }
}

/// Catches a turn that moves anything but by the frame: a side table turned a quarter about a moved origin is the
/// unturned one with every part's centre and axes turned about that origin (the sabots off its axis among them).
#[test]
fn turning_a_side_table_turns_its_parts_about_the_origin() {
    let (still, ..) = made(&s::moved(0.0), true);
    let (turned, ..) = made(&s::moved(s::QUARTER), true);
    s::turned_a_quarter(&still, &turned, s::moved(0.0).origin);
}
