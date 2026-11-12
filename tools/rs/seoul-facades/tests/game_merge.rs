//! `GameOut::merge`: every light of the merged side survives, its row index moved by the rows already in its element,
//! also where this side has rows in an element and the other side only lights.
//!
//! Run: `cargo test -p seoul-facades --test game_merge` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;
use seoul_core::rows::names::LIGHT_POINT;
use seoul_facades::game::{GameLight, GameOut, GameRow, RowFlags};
use seoul_facades::lower::PartRow;
use seoul_facades::lower::finish::finish;
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat};
use seoul_facades::study::PieceTag;

const TOWER: TowerKey = TowerKey::Gust;

/// An element.
fn element(b: u32) -> ElementId {
    ElementId::new(TOWER, ElementKind::Detail, b, 0, 0)
}

/// A unit part, its call `call`.
fn row(call: u32) -> GameRow {
    GameRow {
        part: PartRow {
            shape: Shape::Box,
            centre: Vec3::new(0.0, 0.0, f64::from(call)),
            size: Vec3::new(1.0, 1.0, 1.0),
            angles: [0.0; 3],
            finish: finish(Mat::Stone, TOWER),
            tag: PieceTag {
                builder: Builder::Gust,
                helper: Helper::Inline,
                site: 1,
                call,
            },
        },
        flags: RowFlags::default(),
        name: None,
    }
}

/// A point light on row `part`.
fn light(part: usize) -> GameLight {
    GameLight {
        class: LIGHT_POINT.to_owned(),
        part,
        face: String::new(),
        range: 1.0,
        angle: 0.0,
        brightness: 1.0,
        colour: String::new(),
        shadows: false,
        enabled: true,
        at: Vec3::new(0.0, 0.0, 0.0),
    }
}

#[test]
fn a_light_with_no_rows_on_its_side_is_kept_where_this_side_has_rows() {
    let id = element(0);
    let mut out = GameOut::default();
    out.rows.insert(id, vec![row(0), row(1)]);
    let mut other = GameOut::default();
    other.lights.insert(id, vec![light(0)]);
    out.merge(other);
    assert_eq!(out.rows[&id].len(), 2);
    assert_eq!(
        out.lights
            .get(&id)
            .map(|l| l.iter().map(|l| l.part).collect::<Vec<_>>()),
        Some(vec![2])
    );
}

#[test]
fn lights_move_by_the_rows_already_in_their_element() {
    let (shared, own) = (element(0), element(1));
    let mut out = GameOut::default();
    out.rows.insert(shared, vec![row(0), row(1), row(2)]);
    out.lights.insert(shared, vec![light(1)]);
    let mut other = GameOut::default();
    other.rows.insert(shared, vec![row(3)]);
    other.lights.insert(shared, vec![light(0)]);
    other.rows.insert(own, vec![row(4)]);
    other.lights.insert(own, vec![light(0)]);
    out.merge(other);
    let parts = |id: &ElementId| out.lights[id].iter().map(|l| l.part).collect::<Vec<_>>();
    assert_eq!(parts(&shared), vec![1, 3]);
    assert_eq!(parts(&own), vec![0]);
    assert_eq!(out.rows[&shared].len(), 4);
}
