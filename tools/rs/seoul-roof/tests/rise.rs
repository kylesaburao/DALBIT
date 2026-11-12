//! `seoul_roof::rise` (`seoul_roof_deck_lay.rise`): how far a keep-out stands over a piece's underside inside its
//! footprint, on boxes whose answer is known.
//! cargo test -p seoul-roof --test rise
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::solid::Block;
use geom::{Frame, RowAngles, Solid, Vec3};
use seoul_roof::rise::rise;

/// A box centred at `c`, `size` along its plan-local u, v and w (w up), pitched `pitch` degrees.
fn block(c: Vec3, size: Vec3, pitch: f64) -> Solid {
    let angles = RowAngles {
        yaw: 0.0,
        pitch,
        roll: 0.0,
    };
    Solid::Block(Block::new(Frame::from_row(c, angles), size).unwrap())
}

const UP: Vec3 = Vec3::new(0.0, 0.0, 1.0);

/// A 4 x 4 piece 0.2 thick, its underside at z 1.
fn piece() -> Solid {
    block(Vec3::new(0.0, 0.0, 1.1), Vec3::new(4.0, 4.0, 0.2), 0.0)
}

fn near(a: f64, b: f64) -> bool {
    (a - b).abs() <= 1e-9
}

#[test]
fn a_member_under_the_footprint_lifts_by_its_top_over_the_underside() {
    let member = block(Vec3::new(0.5, 0.0, 0.75), Vec3::new(1.0, 1.0, 1.0), 0.0);
    assert!(near(rise(&piece(), UP, &member).unwrap(), 0.25));
}

#[test]
fn only_the_part_inside_the_footprint_counts() {
    // A member pitched up toward +x, centred under the piece's +x side: inside the footprint its top is highest on
    // that side, half its depth over the centre measured plumb.
    let pitch = 15.0_f64;
    let member = block(Vec3::new(2.0, 0.0, 1.0), Vec3::new(8.0, 8.0, 0.5), pitch);
    let want = 0.25 / pitch.to_radians().cos();
    assert!(near(rise(&piece(), UP, &member).unwrap(), want));
}

#[test]
fn nothing_beside_or_under_the_piece_lifts_it() {
    let beside = block(Vec3::new(5.0, 0.0, 2.0), Vec3::new(1.0, 1.0, 1.0), 0.0);
    let under = block(Vec3::new(0.0, 0.0, 0.0), Vec3::new(1.0, 1.0, 1.0), 0.0);
    assert!(near(rise(&piece(), UP, &beside).unwrap(), 0.0));
    assert!(near(rise(&piece(), UP, &under).unwrap(), 0.0));
}

#[test]
fn the_normal_need_not_be_unit() {
    let member = block(Vec3::new(0.5, 0.0, 0.75), Vec3::new(1.0, 1.0, 1.0), 0.0);
    assert!(near(rise(&piece(), UP * 3.0, &member).unwrap(), 0.25));
    assert!(rise(&piece(), Vec3::new(0.0, 0.0, 0.0), &member).is_err());
}
