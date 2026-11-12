//! A tower door's leaf on the page (`page::element`, `Hook::DoorLeaf`): its rows in its own Model named, tagged and
//! given its attributes from `names::doors` (`SeoulNames.StadiumDoors`), streamed atomic, its world pivot its open
//! pivot.
//!
//! `cargo test -p seoul-facades --test page_door_leaves`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::PathBuf;

use geom::Vec3;
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::{AttrValue, Ref, Shape, Stream, attr_number, cframe};
use seoul_facades::game::elements::Floor;
use seoul_facades::game::{GameRow, RowFlags};
use seoul_facades::lower::PartRow;
use seoul_facades::lower::finish::finish;
use seoul_facades::names::{Builder, Helper, Mat, doors};
use seoul_facades::page::element::write_element;
use seoul_facades::page::hooks::{DoorLeafHook, Hook, HookValues};
use seoul_facades::run::tower::ElementGame;
use seoul_facades::study::PieceTag;

/// The repo's root, from this crate.
fn repo() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// A one-stud glass cube at `x`.
fn row(x: f64) -> GameRow {
    GameRow {
        part: PartRow {
            shape: Shape::Box,
            centre: Vec3::new(x, 0.0, 0.0),
            size: Vec3::new(1.0, 1.0, 1.0),
            angles: [0.0; 3],
            finish: finish(Mat::GlassBox, TowerKey::Needle),
            tag: PieceTag {
                builder: Builder::Needle,
                helper: Helper::Inline,
                site: 0,
                call: 0,
            },
        },
        flags: RowFlags {
            collide: true,
            seat: false,
            shadow: true,
        },
        name: None,
    }
}

#[test]
fn a_leafs_rows_go_in_its_own_tagged_model_built_open() {
    let open = [1.0, 2.0, 3.0, 90.0, 0.0, 0.0];
    let closed = [4.0, 5.0, 3.0, 0.0, 0.0, 0.0];
    let leaf = DoorLeafHook {
        rows: vec![1, 2],
        entrance: doors::entrance(TowerKey::Needle.key(), 1),
        side: -1,
        track: doors::TRACK_OUTER,
        open: cframe("test", open).unwrap(),
        closed: cframe("test", closed).unwrap(),
    };
    let game = ElementGame {
        rows: vec![row(0.0), row(2.0), row(4.0)],
        lights: Vec::new(),
        signs: Vec::new(),
        show: Vec::new(),
        hooks: vec![Hook::DoorLeaf(Box::new(leaf.clone()))],
    };
    let id = Floor::Lobby.slot(TowerKey::Needle).id().unwrap();
    let values = HookValues::read(&Kit::load(&repo()).unwrap()).unwrap();
    let rows = write_element(&id, &game, &values).unwrap().rows;
    let at = rows.models.iter().position(|m| m.name == doors::LEAF).unwrap();
    let m = &rows.models[at];
    assert_eq!(m.stream, Stream::Atomic);
    assert_eq!(m.tags, vec![doors::TAG.to_owned()]);
    assert_eq!(m.parent, Ref::Local(1), "in the element's Model");
    let attrs = vec![
        (doors::ENTRANCE.to_owned(), AttrValue::Str("NeedleDoor1".to_owned())),
        (doors::SIDE.to_owned(), attr_number(-1.0).unwrap()),
        (
            doors::TRACK.to_owned(),
            attr_number(f64::from(doors::TRACK_OUTER)).unwrap(),
        ),
        (doors::OPEN_PIVOT.to_owned(), AttrValue::CFrame(leaf.open)),
        (doors::CLOSED_PIVOT.to_owned(), AttrValue::CFrame(leaf.closed)),
    ];
    assert_eq!(m.attrs, attrs);
    assert_eq!(m.world_pivot, Some(leaf.open), "built open");
    let own = Ref::Local(u32::try_from(at + 1).unwrap());
    let models: Vec<&Ref> = rows.parts.iter().map(|p| &p.model).collect();
    assert_eq!(
        models,
        vec![&Ref::Local(1), &own, &own],
        "the leaf's rows in its Model, the rest in the element's"
    );
}
