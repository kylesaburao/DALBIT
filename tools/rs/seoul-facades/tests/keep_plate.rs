//! The building's plate as GUST's junction keep-out under the move (`keep::plate`): Kit's frame, plate and decks read
//! through the kit crate; the plate's outline counter-clockwise and its own size on the site; and, on the move's frame
//! as a fixture (Kit holds today's place until gust-sky's turn), the plate's corners where the move plan puts them and
//! its height the junction storey's, 2,000 to 2,092.
//!
//! Run: `cargo test -p seoul-facades --test keep_plate` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::Vec2;
use kit::Kit;
use seoul_facades::keep::plate::{BuildingFrame, PlateValues};
use seoul_facades::keep::{JUNCTION_FLOOR, JUNCTION_TOP};

/// The move's building frame (`docs/detail-notes/66/move-plan.md` section 4, "Placement"): the lift lobby's middle on
/// GUST's axis, turned with the storey, raised 12. A fixture: Kit takes these values at gust-sky's turn.
const MOVE_FRAME: BuildingFrame = BuildingFrame {
    plate: [68.0, 134.0],
    site: [1460.116, 231.491],
    yaw_deg: -30.928,
    y0: 12.0,
};
/// The plate's corners on the site under the move, from its south-west corner counter-clockwise (the move plan's
/// section 4, to its one decimal).
const MOVE_CORNERS: [[f64; 2]; 4] = [[1332.9, 151.5], [1538.8, 28.1], [1662.1, 234.0], [1456.3, 357.4]];
/// The move plan gives the corners to one decimal: half its last place.
const DOC_PLACE: f64 = 0.05;
/// Heights agree to this (studs).
const EPS: f64 = 1e-9;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Twice the outline's signed area: positive counter-clockwise.
fn twice_area(p: &[Vec2]) -> f64 {
    (0..p.len())
        .map(|i| {
            let (a, b) = (p[i], p[(i + 1) % p.len()]);
            a.x * b.y - b.x * a.y
        })
        .sum()
}

#[test]
fn kit_holds_the_frame_the_plate_and_the_decks() {
    let kit = Kit::load(&repo()).unwrap();
    let (values, _) = PlateValues::read(&kit).unwrap();
    assert_eq!(values.side, kit.number(&["Plan", "PLATE"]).unwrap());
    assert!(
        values.deck_bot < values.deck_top,
        "the lower deck's bottom stands under the upper deck's top"
    );
    let outline = values.outline();
    assert_eq!(outline.len(), 4);
    let area = twice_area(&outline) / 2.0;
    assert!(
        (area - values.side * values.side).abs() < EPS * values.side * values.side,
        "the plate keeps its size on the site, counter-clockwise: {area}"
    );
}

#[test]
fn the_moves_frame_stands_the_plate_in_the_storey() {
    let kit = Kit::load(&repo()).unwrap();
    let (today, _) = PlateValues::read(&kit).unwrap();
    let moved = PlateValues {
        frame: MOVE_FRAME,
        ..today
    };
    let keep = moved.keep_out();
    for (got, want) in keep.outline.iter().zip(MOVE_CORNERS) {
        assert!(
            (got.x - want[0]).abs() <= DOC_PLACE && (got.y - want[1]).abs() <= DOC_PLACE,
            "corner {got:?}, the move plan's {want:?}"
        );
    }
    assert!(twice_area(&keep.outline) > 0.0, "counter-clockwise");
    assert!(
        (keep.z0 - JUNCTION_FLOOR).abs() < EPS,
        "the lower deck's bottom at the storey's floor: {}",
        keep.z0
    );
    assert!(
        (keep.z1 - JUNCTION_TOP).abs() < EPS,
        "the upper deck's top at the storey's top: {}",
        keep.z1
    );
    let lobby = MOVE_FRAME.site_point(MOVE_FRAME.plate[0], MOVE_FRAME.plate[1]);
    assert!((lobby.x - MOVE_FRAME.site[0]).abs() < EPS && (lobby.y - MOVE_FRAME.site[1]).abs() < EPS);
}
