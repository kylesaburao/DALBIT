//! The keep-outs on the committed peer pages (`studio/context/SeoulPlan{Roof,Stadium,Production}*.luau`): every class
//! reserved from them, and `towers.clear-stadium-envelope`'s drum and roof part against known solids: one inside the
//! drum, one in the bowl under the roof, one clear outside the drum. The rig part is tested on synthetic solids
//! (`checks_planted.rs`): the committed Production page predates towerfix2's lowered columns.
//!
//! Run: `cargo test -p seoul-facades --test keep_peers` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::{Path, PathBuf};

use geom::{Vec2, Vec3};
use keepout::KeepOutClass;
use kit::Kit;
use seoul_core::consts::RoofDims;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::frames::Frames;
use seoul_core::rows::Shape;
use seoul_facades::checks::Values;
use seoul_facades::checks::envelope::{RoofSeat, clear_stadium_envelope};
use seoul_facades::keep::{Inputs, PeerPages, reserve};
use seoul_facades::lower::{KeepOutClass as Class, PartRow};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper};
use seoul_facades::study::PieceTag;
use seoul_towers::drum_line::outer_line;

/// The committed pages' folder, from the repo root.
const PAGES: &str = "studio/context";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn row(centre: Vec3, size: f64) -> PartRow {
    PartRow {
        shape: Shape::Box,
        centre,
        size: Vec3::new(size, size, size),
        angles: [0.0; 3],
        finish: FinishKey::parse("P:Hood").unwrap(),
        tag: PieceTag {
            builder: Builder::Gust,
            helper: Helper::Inline,
            site: 1,
            call: 0,
        },
    }
}

#[test]
fn the_committed_pages_reserve_the_stadium_and_the_check_finds_a_known_solid() {
    let root = repo();
    let peers = PeerPages::read(&root.join(PAGES)).unwrap();
    assert!(!peers.roof.is_empty() && !peers.rings.is_empty() && !peers.fixtures.is_empty());
    assert!(peers.drum_top > RoofDims::STREET_Z);
    let drum = outer_line(&Frames::load(&root).unwrap());
    let keep = reserve(
        &peers,
        &Inputs {
            drum: &drum,
            ..Inputs::default()
        },
    )
    .unwrap();
    let classes: BTreeSet<&KeepOutClass> = keep.registry.entries().iter().map(|e| e.keep_out.class()).collect();
    for c in [
        Class::StadiumDrumWall,
        Class::StadiumRoofSkin,
        Class::StadiumRigClearance,
    ] {
        assert!(classes.iter().any(|k| k.as_str() == c.as_str()), "{c}");
    }

    // The drum's centre (the drum's line is a regular polygon about it).
    let n = drum.len() as f64;
    let centre = drum
        .iter()
        .fold(Vec2::new(0.0, 0.0), |s, p| Vec2::new(s.x + p.x / n, s.y + p.y / n));
    let set = Values::load(&Kit::load(&root).unwrap()).unwrap().coplanar_set;
    let none = BTreeSet::new();
    let seat = RoofSeat {
        elements: &none,
        band_top: RoofDims::STREET_Z,
    };
    let e = ElementId::new(TowerKey::Gust, ElementKind::Slice, 0, 0, 0);
    let check = |r: PartRow| {
        let rows = [r];
        let out = clear_stadium_envelope(&[(e, &rows[..])], &keep, seat, set).unwrap();
        assert_eq!(out.len(), 1, "one line for the element near the stadium");
        out[0].clone()
    };
    // Inside the drum, under its top.
    let inside = check(row(centre.at_z(RoofDims::STREET_Z + 20.0), 4.0));
    assert!(!inside.passed, "{}", inside.message);
    // In the bowl, over the drum's top and under the roof.
    let bowl = check(row(centre.at_z(peers.drum_top + 10.0), 4.0));
    assert!(!bowl.passed, "{}", bowl.message);
    // Clear: outside the drum's line, away from the towers and the roof's mouths (north-east of the centre, half its
    // radius again beyond its line).
    let reach = drum
        .iter()
        .map(|p| (p.x - centre.x).hypot(p.y - centre.y))
        .fold(0.0, f64::max);
    let d = 1.5 * reach / std::f64::consts::SQRT_2;
    let clear = check(row(
        Vec3::new(centre.x + d, centre.y + d, RoofDims::STREET_Z + 4.0),
        4.0,
    ));
    assert!(clear.passed, "{}", clear.message);
}
