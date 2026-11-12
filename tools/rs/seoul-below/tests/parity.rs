//! The port's oracle and the page round trip.
//!
//! - The oracle is the Python's B1 lobby, `tests/fixtures/python_lobby.json`: its Room record, its models and its rows
//!   in the port's form, cut from the Python's committed Below pages (main 437c09ff6) by the ignored test below. The
//!   port rebuilds the same rows from the record: every row, Meta tuple and reference, each number within Below's
//!   `OVERLAP_TOL` (the Python placed the lobby from its record's unrounded floats, the port from the page's rounded
//!   ones).
//! - The pages written back from unchanged rows are the committed bytes.
//!
//! Run: `cargo test -p seoul-below --test parity`. To cut the fixture again, with `<dir>` holding the Python's
//! `SeoulPlanBelow*.luau` pages: `SEOUL_BELOW_PYTHON_PAGES=<dir> cargo test -p seoul-below --test parity -- --ignored`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::Milli;
use kit::Kit;
use seoul_below::block::{port_form, seeds_of, select};
use seoul_below::house::House;
use seoul_below::names::Lift;
use seoul_below::node::{PAGES_DIR, node_id, rebuild_lobby};
use seoul_below::pages::Pages;
use seoul_below::shell::room::Room;
use seoul_below::tables::lobby_room;
use seoul_core::ElementRows;
use seoul_core::rows::{Cell, Part};
use seoul_core::tolerance::OVERLAP_TOL;
use serde::{Deserialize, Serialize};

/// The fixture's path under the crate.
const FIXTURE: &str = "tests/fixtures/python_lobby.json";
/// The variable naming the Python's pages for the ignored test.
const PYTHON_PAGES: &str = "SEOUL_BELOW_PYTHON_PAGES";

/// The Python's lobby.
#[derive(Serialize, Deserialize)]
struct Fixture {
    /// Its Room record.
    room: Room,
    /// Its model and leaf models, 1-based on the page.
    models: (u32, Vec<u32>),
    /// Its rows, in the port's form.
    rows: ElementRows,
}

/// The lift the oracle is.
const NEEDLE: &str = "Needle";

/// NEEDLE's service lift.
fn needle() -> Lift {
    Lift::new("A")
}

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn fixture_path() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)
}

/// Whether two numbers agree within Below's tolerance.
fn near(a: Milli, b: Milli) -> bool {
    (a.0 - b.0).abs() <= Milli::from_f64(OVERLAP_TOL).unwrap().0
}

/// Whether two parts agree: every field (the Meta row compared by its tuple), each number within the tolerance.
fn same_part(a: &Part, ra: &ElementRows, b: &Part, rb: &ElementRows) -> bool {
    let nums = |p: &Part| [p.centre, p.size, p.angles].concat();
    let meta = |p: &Part, r: &ElementRows| r.meta[p.meta as usize - 1].clone();
    (a.shape, &a.finish, &a.flags, &a.model, meta(a, ra)) == (b.shape, &b.finish, &b.flags, &b.model, meta(b, rb))
        && nums(a).iter().zip(nums(b)).all(|(x, y)| near(*x, y))
}

#[test]
#[ignore = "cuts the oracle fixture from the Python's pages named by SEOUL_BELOW_PYTHON_PAGES"]
fn cut_the_python_fixture() {
    let dir = PathBuf::from(std::env::var(PYTHON_PAGES).unwrap());
    let pages = Pages::read(&dir).unwrap();
    let rows = pages.decode().unwrap().rows;
    let block = select(&rows, &needle()).unwrap();
    let room = lobby_room(&mut pages.clone().section_mut().unwrap().clone(), &needle()).unwrap();
    let fixture = Fixture {
        room,
        models: (block.room_model, block.leaf_models.clone()),
        rows: port_form(&rows, &block, node_id(NEEDLE).unwrap()).unwrap(),
    };
    let text = serde_json::to_string(&fixture).unwrap() + "\n";
    std::fs::create_dir_all(fixture_path().parent().unwrap()).unwrap();
    std::fs::write(fixture_path(), text).unwrap();
}

#[test]
fn the_port_rebuilds_the_python_lobby() {
    let f: Fixture = serde_json::from_str(&std::fs::read_to_string(fixture_path()).unwrap()).unwrap();
    let house = House::read(&Kit::load(&repo()).unwrap()).unwrap();
    let [end] = f.room.omit.as_slice() else {
        panic!("the lobby omits one side")
    };
    let seeds = seeds_of(&f.rows.meta).unwrap();
    let port = rebuild_lobby(
        seeds,
        (f.models.0, &f.models.1),
        &house,
        &f.room,
        *end,
        (&needle(), NEEDLE),
    )
    .unwrap();
    assert_eq!(port.parts.len(), f.rows.parts.len());
    let mut off = 0;
    for (i, (p, q)) in port.parts.iter().zip(&f.rows.parts).enumerate() {
        assert!(same_part(p, &port, q, &f.rows), "part {}: {p:?} vs {q:?}", i + 1);
        off += usize::from(p.centre != q.centre || p.size != q.size || p.angles != q.angles);
    }
    assert_eq!(
        port.rows.keys().collect::<Vec<_>>(),
        f.rows.rows.keys().collect::<Vec<_>>()
    );
    for (key, rows) in &port.rows {
        let other = &f.rows.rows[key];
        assert_eq!(rows.len(), other.len(), "{key:?}");
        for (r, s) in rows.iter().zip(other) {
            let ok = r.len() == s.len()
                && r.iter().zip(s).all(|(x, y)| match (x, y) {
                    (Cell::Num(m), Cell::Num(n)) => near(*m, *n),
                    _ => x == y,
                });
            assert!(ok, "{key:?}: {r:?} vs {s:?}");
            off += usize::from(r != s);
        }
    }
    println!("rows a lattice step off the Python's: {off}");
}

#[test]
fn unchanged_rows_write_the_committed_bytes() {
    let mut pages = Pages::read(&repo().join(PAGES_DIR)).unwrap();
    let rows = pages.decode().unwrap().rows;
    let block = select(&rows, &needle()).unwrap();
    pages.put_rows(&rows, block.first + 1).unwrap();
    for (path, text) in pages.texts().unwrap() {
        assert!(
            std::fs::read_to_string(&path).unwrap() == text,
            "{} differs",
            path.display()
        );
    }
}
