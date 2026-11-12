//! The lobby beside its passage (GUST's service lift C, `Room::beside`) through the room shell's port.
//!
//! - The oracle: the committed lobby C (the Python's rows) rebuilt from its Room record, the shaft's side kept, is the
//!   committed rows exactly: every part, Meta tuple and per-part row, cell for cell.
//! - `Room::beside` gives the committed record back from its own rect, landing side and passage side.
//! - With the passage on the lobby's other u side and the lobby moved by GUST's provisional offset, the shell is the
//!   committed lobby's parts in the same order and the same per-part rows: the slabs, walls and skirting (which follow
//!   the omitted side) mirrored across the lobby's axis, everything else (tiles, lining, ceiling, zone) translated.
//!
//! Run: `cargo test -p seoul-below --test beside`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::Milli;
use kit::Kit;
use luaupage::{Map, Value};
use seoul_below::block::{Block, LIFT_ROLE, page_id, port_form, seeds_of};
use seoul_below::house::House;
use seoul_below::names::part;
use seoul_below::node::{PAGES_DIR, node_id};
use seoul_below::pages::Pages;
use seoul_below::shell::frame::Sink;
use seoul_below::shell::room::{Room, RoomDoor, ShellModels, Side, room_shell};
use seoul_core::ElementRows;
use seoul_core::rows::{ElementWriter, Ref};

/// Lift C's top model.
const LIFT: &str = "ServiceLiftC";
/// Its B1 landing model, the lobby's placement.
const SERVICE: &str = "ServiceLiftC_SERVICE";
/// The lobby's Room record.
const LOBBY: &str = "Service lift lobby C";
/// The lobby's landing side (the shaft's), which the shell keeps.
const NEAR: Side = Side::VPlus;
/// GUST's provisional move of the shaft centre (the plan's R2 place), in thousandths.
const MOVE: (i64, i64) = (-38_000, 25_332);
/// A half turn in thousandths of a degree: a box turned by it is the same box.
const HALF_TURN: i64 = 180_000;
/// The components that follow the omitted sides: the slabs' pads, the walls' courses and their skirting.
const SIDED: [&str; 5] = [part::SLAB, part::ROOF, part::BAND, part::WALL, part::SKIRTING];

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The 1-based index of the one model named `name` under `parent`.
fn model(rows: &ElementRows, name: &str, parent: &Ref) -> u32 {
    let hits: Vec<usize> = (0..rows.models.len())
        .filter(|&i| rows.models[i].name == name && rows.models[i].parent == *parent)
        .collect();
    assert_eq!(hits.len(), 1, "{name}");
    u32::try_from(hits[0] + 1).unwrap()
}

/// A section number.
fn num(m: &Map, key: &str) -> f64 {
    match m.get(key) {
        Some(Value::Number(n)) => n.value(),
        other => panic!("{key}: {other:?}"),
    }
}

/// A side by its record name.
fn side(v: &Value) -> Side {
    match v {
        Value::Str(s) => Side::parse(s).unwrap(),
        other => panic!("a side {other:?}"),
    }
}

/// The committed lobby C: its Room record and its rows in the port's form, with its model.
fn committed() -> (Room, ElementRows, u32) {
    let mut pages = Pages::read(&repo().join(PAGES_DIR)).unwrap();
    let rows = pages.decode().unwrap().rows;
    let top = model(&rows, LIFT, &Ref::None);
    let room_model = model(&rows, SERVICE, &Ref::Local(top));
    assert!(
        rows.models.iter().all(|m| m.parent != Ref::Local(room_model)),
        "lobby C has no leaves"
    );
    let lobby: Vec<usize> = (0..rows.parts.len())
        .filter(|&i| rows.parts[i].model == Ref::Local(room_model))
        .filter(|&i| rows.meta[rows.parts[i].meta as usize - 1].source_id.split('.').nth(2) != Some(LIFT_ROLE))
        .collect();
    let block = Block {
        first: lobby[0],
        lobby,
        lift: Vec::new(),
        room_model,
        leaf_models: Vec::new(),
    };
    let form = port_form(&rows, &block, node_id().unwrap()).unwrap();
    let Some(Value::List(rooms)) = pages.section_mut().unwrap().get("Rooms").cloned() else {
        panic!("no Rooms")
    };
    let r = rooms
        .iter()
        .filter_map(Value::as_map)
        .find(|m| matches!(m.get("name"), Some(Value::Str(s)) if s == LOBBY))
        .unwrap();
    let Some(Value::List(doors)) = r.get("doors") else {
        panic!("no doors")
    };
    let Some(Value::List(omit)) = r.get("omit") else {
        panic!("no omit")
    };
    let room = Room {
        cx: num(r, "cx"),
        cy: num(r, "cy"),
        yaw: num(r, "yaw"),
        w: num(r, "w"),
        d: num(r, "d"),
        z: num(r, "z"),
        h: num(r, "h"),
        doors: doors
            .iter()
            .filter_map(Value::as_map)
            .map(|d| RoomDoor {
                side: side(d.get("side").unwrap()),
                s: num(d, "s"),
                width: num(d, "width"),
                kind: String::new(),
            })
            .collect(),
        omit: omit.iter().map(side).collect(),
    };
    (room, form, room_model)
}

/// The shell of `room` through the port, numbered from `seeds_from`'s house ids, on the page's model `room_model`.
fn shell(room: &Room, seeds_from: &ElementRows, room_model: u32) -> ElementRows {
    let house = House::read(&Kit::load(&repo()).unwrap()).unwrap();
    let mut sink = Sink::new(
        ElementWriter::new(node_id().unwrap()),
        seeds_of(&seeds_from.meta).unwrap(),
    );
    let model = Ref::Foreign(page_id().unwrap(), room_model);
    let models = ShellModels {
        room: &model,
        placement: SERVICE,
        leaves: &[],
    };
    room_shell(&mut sink, &house, room, &models, &[NEAR]).unwrap();
    sink.w.finish()
}

#[test]
fn the_shell_rebuilds_the_committed_beside_lobby_exactly() {
    let (room, form, room_model) = committed();
    let port = shell(&room, &form, room_model);
    assert_eq!(port.parts.len(), form.parts.len());
    for (i, (p, q)) in port.parts.iter().zip(&form.parts).enumerate() {
        assert_eq!(p, q, "part {}", i + 1);
    }
    assert_eq!(port.meta, form.meta);
    assert_eq!(port.models, form.models);
    assert_eq!(port.rows, form.rows);
}

#[test]
fn beside_gives_the_committed_record() {
    let (room, _, _) = committed();
    let [door] = room.doors.as_slice() else {
        panic!("lobby C has one door")
    };
    assert_eq!(room.beside(NEAR, door.side, door.width), room);
}

#[test]
fn the_passage_on_the_other_side_mirrors_the_lobby() {
    let (room, form, room_model) = committed();
    let at = room.omit.iter().copied().find(|s| *s != NEAR).unwrap();
    let other = if at == Side::UMinus { Side::UPlus } else { Side::UMinus };
    let mut moved = room.beside(NEAR, other, room.doors[0].width);
    moved.cx = Milli(Milli::from_f64(room.cx).unwrap().0 + MOVE.0).to_f64();
    moved.cy = Milli(Milli::from_f64(room.cy).unwrap().0 + MOVE.1).to_f64();
    let a = shell(&room, &form, room_model);
    let b = shell(&moved, &form, room_model);
    let sum_y = Milli::from_f64(room.cy).unwrap().0 + Milli::from_f64(moved.cy).unwrap().0;
    assert_eq!(a.parts.len(), b.parts.len());
    let mut mirrored = 0;
    for (i, (p, q)) in a.parts.iter().zip(&b.parts).enumerate() {
        let what = format!("part {}: {p:?} vs {q:?}", i + 1);
        assert_eq!(q.centre[0].0 - p.centre[0].0, MOVE.0, "{what}");
        assert_eq!(q.centre[2], p.centre[2], "{what}");
        assert_eq!(q.size, p.size, "{what}");
        assert_eq!(q.angles[1..], p.angles[1..], "{what}");
        if SIDED.contains(&a.meta[p.meta as usize - 1].component.as_str()) {
            mirrored += 1;
            assert_eq!(q.centre[1].0 + p.centre[1].0, sum_y, "{what}");
            assert_eq!((q.angles[0].0 + p.angles[0].0).rem_euclid(HALF_TURN), 0, "{what}");
        } else {
            assert_eq!(q.centre[1].0 - p.centre[1].0, MOVE.1, "{what}");
            assert_eq!(q.angles[0], p.angles[0], "{what}");
        }
        assert_eq!(
            (p.shape, &p.finish, &p.flags, &p.model),
            (q.shape, &q.finish, &q.flags, &q.model),
            "{what}"
        );
    }
    assert!(mirrored > 0, "the walls follow the passage's side");
    assert_eq!(a.meta, b.meta);
    assert_eq!(a.rows, b.rows);
}
