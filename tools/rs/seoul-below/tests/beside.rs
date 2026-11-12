//! A re-placed lift's lobby (`Room::fitted`, `Room::beside`) through the room shell's port, on GUST's service lift C.
//!
//! - The oracle: the committed lobby C (the Python's rows), rebuilt from its Room record with the shaft's side kept,
//!   is exactly the committed rows: every part, Meta tuple and per-part row, cell for cell.
//! - `Room::fitted` gives each committed record back from its own fit: lobby C's (beside its passage) and lobby A's
//!   (its passage leaving a side at its s).
//! - With the passage on the lobby's other u side and the lobby moved by GUST's provisional offset, the shell has the
//!   committed lobby's parts in the same order and the same per-part rows. The slabs, walls and skirting (which follow
//!   the omitted side) are mirrored across the lobby's axis, and everything else (tiles, lining, ceiling, zone) is
//!   translated.
//!
//! Run: `cargo test -p seoul-below --test beside`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::Milli;
use kit::Kit;
use seoul_below::block::{port_form, seeds, select};
use seoul_below::house::House;
use seoul_below::names::{Lift, part};
use seoul_below::node::{PAGES_DIR, node_id, rebuild_lobby};
use seoul_below::pages::Pages;
use seoul_below::place::{At, LiftFit, Lobby, Passage};
use seoul_below::shell::room::{Room, Side};
use seoul_below::tables::lobby_room;
use seoul_core::ElementRows;

/// GUST's lift's letter.
const GUST_LIFT: &str = "C";
/// GUST's tower key, the node's.
const GUST: &str = "Gust";
/// NEEDLE's lift's letter.
const NEEDLE_LIFT: &str = "A";
/// GUST's provisional move of the shaft centre (the plan's R2 place), in thousandths.
const MOVE: (i64, i64) = (-38_000, 25_332);
/// A half turn in thousandths of a degree: a box turned by it is the same box.
const HALF_TURN: i64 = 180_000;
/// The components that follow the omitted sides: the slabs' pads, the walls' courses and their skirting.
const SIDED: [&str; 5] = [part::SLAB, part::ROOF, part::BAND, part::WALL, part::SKIRTING];

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// A value on the lattice.
fn lat(v: f64) -> Milli {
    Milli::from_f64(v).unwrap()
}

/// A committed lobby: its Room record, and its rows in the port's form with its seeds and models.
struct Committed {
    room: Room,
    form: ElementRows,
    seeds: std::collections::BTreeMap<&'static str, u32>,
    models: (u32, Vec<u32>),
}

/// Lift `letter`'s committed lobby.
fn committed(letter: &str) -> Committed {
    let lift = Lift::new(letter);
    let mut pages = Pages::read(&repo().join(PAGES_DIR)).unwrap();
    let rows = pages.decode().unwrap().rows;
    let block = select(&rows, &lift).unwrap();
    Committed {
        room: lobby_room(pages.section_mut().unwrap(), &lift).unwrap(),
        form: port_form(&rows, &block, node_id(GUST).unwrap()).unwrap(),
        seeds: seeds(&rows, &block).unwrap(),
        models: (block.room_model, block.leaf_models),
    }
}

/// The record's own fit: its rect, its first omitted side as the shaft's, and its door as the passage's.
fn fit_of(room: &Room, beside: bool) -> LiftFit {
    let door = &room.doors[0];
    LiftFit {
        lobby: Lobby {
            c: At {
                x: lat(room.cx),
                y: lat(room.cy),
            },
            yaw: lat(room.yaw),
            w: lat(room.w),
            d: lat(room.d),
            near: room.omit[0],
            far: if room.omit[0] == Side::VPlus {
                Side::VMinus
            } else {
                Side::VPlus
            },
        },
        passage: Passage {
            side: door.side,
            s: lat(door.s),
            start: At {
                x: Milli(0),
                y: Milli(0),
            },
            end: At {
                x: Milli(0),
                y: Milli(0),
            },
            length: Milli(0),
            rate: 1.0,
            beside,
        },
    }
}

/// Lobby C's shell of `room` through the node's port.
fn shell(c: &Committed, room: &Room) -> ElementRows {
    let house = House::read(&Kit::load(&repo()).unwrap()).unwrap();
    rebuild_lobby(
        c.seeds.clone(),
        (c.models.0, &c.models.1),
        &house,
        room,
        room.omit[0],
        (&Lift::new(GUST_LIFT), GUST),
    )
    .unwrap()
}

#[test]
fn the_shell_rebuilds_the_committed_beside_lobby_exactly() {
    let c = committed(GUST_LIFT);
    assert!(c.models.1.is_empty(), "lobby C has no leaves");
    let port = shell(&c, &c.room);
    assert_eq!(port.parts.len(), c.form.parts.len());
    for (i, (p, q)) in port.parts.iter().zip(&c.form.parts).enumerate() {
        assert_eq!(p, q, "part {}", i + 1);
    }
    assert_eq!(port.meta, c.form.meta);
    assert_eq!(port.models, c.form.models);
    assert_eq!(port.rows, c.form.rows);
}

#[test]
fn fitted_gives_the_committed_records() {
    for (letter, beside) in [(GUST_LIFT, true), (NEEDLE_LIFT, false)] {
        let room = committed(letter).room;
        let width = room.doors[0].width;
        assert_eq!(room.fitted(&fit_of(&room, beside), width), room, "lobby {letter}");
    }
}

#[test]
fn the_passage_on_the_other_side_mirrors_the_lobby() {
    let c = committed(GUST_LIFT);
    let mut fit = fit_of(&c.room, true);
    fit.passage.side = if fit.passage.side == Side::UMinus {
        Side::UPlus
    } else {
        Side::UMinus
    };
    fit.lobby.c.x.0 += MOVE.0;
    fit.lobby.c.y.0 += MOVE.1;
    let moved = c.room.fitted(&fit, c.room.doors[0].width);
    let (a, b) = (shell(&c, &c.room), shell(&c, &moved));
    let sum_y = lat(c.room.cy).0 + lat(moved.cy).0;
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
