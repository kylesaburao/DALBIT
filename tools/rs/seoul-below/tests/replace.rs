//! R2's tables and rows on the Below pages with GUST's lift unmoved (`unmoved::UNMOVED`): at offset 0 (the fit at the committed place against itself)
//! every record GUST's lift names keeps its committed bytes, raft slots included; at GUST's place the records move by
//! (dx, dy) or take the fit (the lobby's centre, omitted sides and door, the passage's start, openings and zone), and
//! the lift's rows move by (dx, dy) with every row outside its block kept.
//! Run: `cargo test -p seoul-below --test replace`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod unmoved;

use std::path::{Path, PathBuf};

use geom::Milli;
use kit::Kit;
use luaupage::{Map, Value};
use seoul_below::block::{port_form, select, splice};
use seoul_below::doors::{FIXTURE, read};
use seoul_below::fit::Fits;
use seoul_below::house::House;
use seoul_below::keep::{Walls, find, num, point, points};
use seoul_below::names::Lift;
use seoul_below::node::node_id;
use seoul_below::pages::Pages;
use seoul_below::place::Place;
use seoul_below::rule::place;
use seoul_below::tables::apply_replace;

/// The scratch repo of the pages with GUST's lift unmoved.
const SCRATCH: &str = "seoul-below-replace";
/// GUST's tower key.
const GUST: &str = "Gust";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn m(v: f64) -> Milli {
    Milli::from_f64(v).unwrap()
}

/// The committed pages, GUST's place and its fits. Each test names its own scratch directory, since cargo runs
/// them in parallel.
fn setup(test: &str) -> (Pages, Place, Fits, Walls) {
    let repo = repo();
    let house = House::read(&Kit::load(&repo).unwrap()).unwrap();
    let walls = Walls::read(&repo, &house).unwrap();
    let halls = read(&Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap();
    let mut pages = unmoved::pages(&unmoved::root(&format!("{SCRATCH}-{test}")));
    let section = pages.section_mut().unwrap().clone();
    let (p, fits) = place(&section, &Lift::new("C"), GUST, &halls[GUST], &house, &walls).unwrap();
    (pages, p, fits.unwrap(), walls)
}

/// The section module's table.
fn section(pages: &Pages) -> &Map {
    pages.modules[0].page.ret.as_map().unwrap()
}

#[test]
fn at_offset_0_the_records_keep_their_bytes() {
    let (mut pages, p, fits, walls) = setup("keep_bytes");
    let before = pages.texts().unwrap();
    let still = Fits {
        at: fits.was.clone(),
        was: fits.was.clone(),
    };
    let records = seoul_below::fit::Records {
        lobby_c: (1493.232, 41.099),
        lobby_d: 12.0,
        start: (1487.232, 53.765),
        end: (1544.732, 53.765),
    };
    let zero = Place {
        dx: Milli(0),
        dy: Milli(0),
        shaft: p.shaft.moved_by(Milli(-p.dx.0), Milli(-p.dy.0)),
        landing: p.landing.moved_by(Milli(-p.dx.0), Milli(-p.dy.0)),
        fit: Some(still.lattice(&records).unwrap()),
        ..p
    };
    apply_replace(&mut pages.modules[0].page, &Lift::new("C"), &zero, &still, &walls).unwrap();
    for ((path, now), (_, was)) in pages.texts().unwrap().iter().zip(&before) {
        let changed: Vec<(usize, &str, &str)> = now
            .lines()
            .zip(was.lines())
            .enumerate()
            .filter(|(_, (a, b))| a != b)
            .map(|(i, (a, b))| (i + 1, a, b))
            .take(MAX_SHOWN)
            .collect();
        assert!(changed.is_empty() && now == was, "{}: {changed:?}", path.display());
    }
}

/// The changed lines a failure shows.
const MAX_SHOWN: usize = 12;

#[test]
fn at_gusts_place_the_records_move() {
    let (mut pages, p, fits, walls) = setup("gust_place");
    let l = Lift::new("C");
    let slots_before: Vec<Vec<(f64, f64)>> = gust_slots(section(&pages));
    apply_replace(&mut pages.modules[0].page, &l, &p, &fits, &walls).unwrap();
    let s = section(&pages);
    let shaft = find(s, "Lifts", "id", &l.id())
        .unwrap()
        .get("shaft")
        .unwrap()
        .as_map()
        .unwrap();
    assert_eq!(
        (m(num(shaft, "cx").unwrap()), m(num(shaft, "cy").unwrap())),
        (m(1474.232), m(66.432))
    );
    let room = find(s, "Rooms", "name", &l.lobby()).unwrap();
    assert_eq!(
        (
            m(num(room, "cx").unwrap()),
            m(num(room, "cy").unwrap()),
            m(num(room, "d").unwrap())
        ),
        (m(1458.232), m(66.432), m(12.0))
    );
    let omit: Vec<&str> = match room.get("omit") {
        Some(Value::List(items)) => items
            .iter()
            .map(|v| match v {
                Value::Str(t) => t.as_str(),
                _ => "",
            })
            .collect(),
        _ => Vec::new(),
    };
    assert_eq!(omit, ["v+", "u+"], "the shaft side and the passage's");
    let pas = find(s, "Corridors", "name", &l.passage()).unwrap();
    assert_eq!(point(pas.get("a")).unwrap(), (1452.232, 53.765));
    assert_eq!(point(pas.get("b")).unwrap(), (1544.732, 53.765));
    let Some(Value::List(openings)) = pas.get("openings") else {
        panic!()
    };
    let sides: Vec<(String, f64)> = openings
        .iter()
        .filter_map(Value::as_map)
        .map(|o| match o.get("side") {
            Some(Value::Str(side)) => (side.clone(), num(o, "s").unwrap()),
            _ => panic!(),
        })
        .collect();
    assert_eq!(sides, [("L".to_owned(), 6.0), ("B".to_owned(), 92.5)]);
    let zone = find(s, "Zones", "name", &l.passage()).unwrap();
    assert_eq!((num(zone, "cx").unwrap(), num(zone, "w").unwrap()), (1498.482, 92.5));
    let bank = pages.modules[0]
        .page
        .typed
        .iter()
        .find(|t| t.type_name == "LiftFields")
        .unwrap();
    let Value::List(banks) = &bank.value else { panic!() };
    let doors = banks
        .iter()
        .filter_map(Value::as_map)
        .find(|b| matches!(b.get("id"), Some(Value::Str(i)) if *i == l.id()))
        .unwrap()
        .get("doors")
        .unwrap()
        .as_map()
        .unwrap();
    assert_eq!(
        (
            num(doors, "face").unwrap(),
            num(doors, "a0").unwrap(),
            num(doors, "panel").unwrap()
        ),
        (1464.232, 61.032, 62.632)
    );
    let slots_after = gust_slots(s);
    assert_eq!(slots_after[0][0], slots_before[0][0], "the band keeps its entry");
    assert_ne!(slots_after[1], slots_before[1], "the pieces' rect follows the lift");
}

/// GUST's raft slots' outlines.
fn gust_slots(s: &Map) -> Vec<Vec<(f64, f64)>> {
    let Some(Value::List(items)) = s.get("RaftSlots") else {
        panic!()
    };
    items
        .iter()
        .filter_map(Value::as_map)
        .filter(|m| matches!(m.get("tower"), Some(Value::Str(t)) if t == "GUST"))
        .map(|m| points(m.get("poly")).unwrap())
        .collect()
}

#[test]
fn a_splice_by_dx_dy_moves_the_lift_rows_only() {
    let (pages, p, _, _) = setup("splice_rows");
    let rows = pages.decode().unwrap().rows;
    let l = Lift::new("C");
    let block = select(&rows, &l).unwrap();
    let port = port_form(&rows, &block, node_id(GUST).unwrap()).unwrap();
    let mut back = rows.clone();
    splice(&mut back, &block, &port, (p.dx, p.dy)).unwrap();
    let lobby_end = block.first + block.lobby.len();
    assert_eq!(rows.parts[..lobby_end], back.parts[..lobby_end]);
    let end = lobby_end + block.lift.len();
    assert_eq!(rows.parts[end..], back.parts[end..]);
    for i in lobby_end..end {
        let (a, b) = (&rows.parts[i], &back.parts[i]);
        assert_eq!(
            (
                b.centre[0].0 - a.centre[0].0,
                b.centre[1].0 - a.centre[1].0,
                b.centre[2]
            ),
            (p.dx.0, p.dy.0, a.centre[2])
        );
    }
    assert_eq!(rows.rows, back.rows, "every per-part row keeps its place");
}
