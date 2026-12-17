//! The rule's rungs on the Below pages with GUST's lift unmoved (`unmoved::UNMOVED`) and b6's hall inputs (the crate's copy of the towers fact): NEEDLE's
//! and SKY GATE's lifts keep their places (R0) and the run leaves their rows, tables and fact as committed; GUST's
//! fails R0 (its shaft and landing enter the third door's zone) and R1 (its lobby is already `LOBBY` deep), and R2 re-places
//! it beside the stair with its passage on the committed line, its gallery end unchanged, its moved lobby in its
//! Rooms row's frame.
//! Run: `cargo test -p seoul-below --test place`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod unmoved;

use std::path::{Path, PathBuf};

use geom::Milli;
use kit::Kit;
use luaupage::{Map, Value};
use seoul_below::block::{select, select_model};
use seoul_below::doors::{FACTS_PATH, FIXTURE, read};
use seoul_below::fact::PATH as FACT_PATH;
use seoul_below::house::House;
use seoul_below::keep::Walls;
use seoul_below::names::Lift;
use seoul_below::node::run;
use seoul_below::pages::Pages;
use seoul_below::place::Rung;
use seoul_below::rule::{Hall, Rect, place, slide};
use seoul_below::tables::{head_points, lobby_room};

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

#[test]
fn moving_a_published_jamb_onto_a_landing_blocks_it() {
    let root = repo();
    let live = read(&root.join(FACTS_PATH)).unwrap();
    let out = run(&root, &live).unwrap();
    let house = House::read(&Kit::load(&root).unwrap()).unwrap();
    let place = &out
        .report
        .iter()
        .find(|r| r.place.tower == seoul_core::facts::tower_key::TowerKey::Gust.key())
        .unwrap()
        .place;
    let mut inputs = live[&place.tower].clone();
    let heads = [place.shaft, place.landing];
    let mut pages = Pages::read(&root.join(seoul_below::node::PAGES_DIR)).unwrap();
    let stair = head_points(pages.section_mut().unwrap(), &Lift::new(&place.letter).stair()).unwrap();
    assert!(
        Hall::new(&inputs, stair.clone(), &house)
            .unwrap()
            .fails(&heads)
            .is_none()
    );
    inputs.jambs[0].outline = place.landing.poly().into_iter().map(|(x, y)| [x, y]).collect();
    assert!(Hall::new(&inputs, stair, &house).unwrap().fails(&heads).is_some());
}

fn m(v: f64) -> Milli {
    Milli::from_f64(v).unwrap()
}

/// The run's pages, written under cargo's test scratch space.
fn output_pages(texts: &[(PathBuf, String)], test: &str) -> Pages {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join(SCRATCH).join(test);
    std::fs::create_dir_all(&dir).unwrap();
    for (path, text) in texts {
        std::fs::write(dir.join(path.file_name().unwrap()), text).unwrap();
    }
    Pages::read(&dir).unwrap()
}

/// The scratch folder of the run's pages.
const SCRATCH: &str = "seoul-below-place";
/// The scratch repos of the unmoved pages, one per test.
const PIN: &str = "seoul-below-place-pin";
/// The frame test's.
const FRAME: &str = "seoul-below-place-frame";
/// The rungs test's.
const RUNGS: &str = "seoul-below-place-rungs";

/// The section table of pages.
fn table(p: &Pages) -> Map {
    p.modules[0].page.ret.as_map().unwrap().clone()
}

/// A list's records whose `key` is one of `values`.
fn records(m: &Map, list: &str, key: &str, values: &[String]) -> Vec<Value> {
    let Some(Value::List(items)) = m.get(list) else {
        panic!("no {list}")
    };
    items
        .iter()
        .filter(|v| matches!(v.as_map().and_then(|r| r.get(key)), Some(Value::Str(s)) if values.contains(s)))
        .cloned()
        .collect()
}

/// The LiftFields bank of a lift.
fn bank(p: &Pages, id: &str) -> Value {
    let local = p.modules[0]
        .page
        .typed
        .iter()
        .find(|t| t.type_name == "LiftFields")
        .unwrap();
    let Value::List(banks) = &local.value else { panic!() };
    banks
        .iter()
        .find(|b| matches!(b.as_map().and_then(|m| m.get("id")), Some(Value::Str(s)) if s == id))
        .unwrap()
        .clone()
}

#[test]
fn needle_and_sky_gate_keep_their_places_rows_tables_and_fact() {
    let halls = read(&Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap();
    let root = unmoved::root(PIN);
    let out = run(&root, &halls).unwrap();
    let before = unmoved::pages(&root);
    let after = output_pages(&out.texts, PIN);
    let (rows0, rows1) = (before.decode().unwrap().rows, after.decode().unwrap().rows);
    assert_eq!((&rows0.models, &rows0.meta), (&rows1.models, &rows1.meta));
    let (t0, t1) = (table(&before), table(&after));
    let committed_fact: serde_json::Value =
        serde_json::from_str(&std::fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join(FACT_PATH)).unwrap())
            .unwrap();
    let fact: serde_json::Value = serde_json::from_str(&out.fact.text().unwrap()).unwrap();
    for (tower, letter, name) in [("Needle", "A", "NEEDLE"), ("SkyGate", "B", "SKY GATE")] {
        let r = out.report.iter().find(|r| r.place.tower == tower).unwrap();
        assert_eq!(
            (r.place.letter.as_str(), r.place.rung, r.place.dx, r.place.dy),
            (letter, Rung::Keep, Milli(0), Milli(0)),
            "{tower}"
        );
        let l = Lift::new(letter);
        for (b0, b1) in [
            (select(&rows0, &l).unwrap(), select(&rows1, &l).unwrap()),
            (
                select_model(&rows0, &l.passage_model()).unwrap(),
                select_model(&rows1, &l.passage_model()).unwrap(),
            ),
        ] {
            let span = |b: &seoul_below::block::Block| b.first..b.first + b.lobby.len() + b.lift.len();
            assert_eq!(rows0.parts[span(&b0)], rows1.parts[span(&b1)], "{tower}'s rows");
        }
        let names = [l.head_shaft(), l.head_landing(), l.stair(), l.lobby(), l.passage()];
        for (list, key) in [
            ("Heads", "name"),
            ("Rooms", "name"),
            ("Zones", "name"),
            ("Corridors", "name"),
        ] {
            assert_eq!(
                records(&t0, list, key, &names),
                records(&t1, list, key, &names),
                "{tower}'s {list}"
            );
        }
        let id = [l.id()];
        assert_eq!(
            records(&t0, "Lifts", "id", &id),
            records(&t1, "Lifts", "id", &id),
            "{tower}'s Lifts"
        );
        let tw = [name.to_owned()];
        assert_eq!(
            records(&t0, "RaftSlots", "tower", &tw),
            records(&t1, "RaftSlots", "tower", &tw)
        );
        assert_eq!(bank(&before, &l.id()), bank(&after, &l.id()), "{tower}'s LiftFields");
        assert_eq!(fact["towers"][tower], committed_fact["towers"][tower], "{tower}'s fact");
    }
}

#[test]
fn gusts_moved_lobby_is_in_its_rooms_frame() {
    let halls = read(&Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap();
    let root = unmoved::root(FRAME);
    let out = run(&root, &halls).unwrap();
    let l = Lift::new("C");
    let (t0, t1) = (table(&unmoved::pages(&root)), table(&output_pages(&out.texts, FRAME)));
    let lobby = [l.lobby()];
    let (r0, r1) = (
        &records(&t0, "Rooms", "name", &lobby)[0],
        &records(&t1, "Rooms", "name", &lobby)[0],
    );
    let (r0, r1) = (r0.as_map().unwrap(), r1.as_map().unwrap());
    assert_eq!(r1.get("yaw"), r0.get("yaw"), "the Rooms row's yaw");
    let fit = out
        .report
        .iter()
        .find(|r| r.place.letter == "C")
        .unwrap()
        .place
        .fit
        .unwrap();
    assert_eq!(
        Some(fit.lobby.yaw.to_f64()),
        r0.get("yaw").and_then(|v| match v {
            Value::Number(n) => Some(n.value()),
            _ => None,
        })
    );
    let strs = |v: Option<&Value>| match v {
        Some(Value::List(items)) => items
            .iter()
            .map(|i| match i {
                Value::Str(s) => s.clone(),
                Value::Map(m) => match m.get("side") {
                    Some(Value::Str(s)) => s.clone(),
                    _ => String::new(),
                },
                _ => String::new(),
            })
            .collect::<Vec<_>>(),
        _ => Vec::new(),
    };
    assert_eq!(strs(r1.get("omit")), [fit.lobby.near.name(), fit.passage.side.name()]);
    assert_eq!(strs(r1.get("doors")), [fit.passage.side.name()]);
    assert_eq!(
        (fit.lobby.near.name(), fit.passage.side.name()),
        ("v+", "u+"),
        "the Room's own side names"
    );
}

#[test]
fn gust_fails_r0_and_r1_and_takes_r2_beside_the_stair() {
    let repo = repo();
    let house = House::read(&Kit::load(&repo).unwrap()).unwrap();
    let walls = Walls::read(&repo, &house).unwrap();
    let halls = read(&Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap();
    let mut pages = unmoved::pages(&unmoved::root(RUNGS));
    let section = pages.section_mut().unwrap().clone();
    let l = Lift::new("C");
    let mut s = section.clone();
    let shaft = Rect::of(&head_points(&mut s, &l.head_shaft()).unwrap()).unwrap();
    let landing = Rect::of(&head_points(&mut s, &l.head_landing()).unwrap()).unwrap();
    let hall = Hall::new(&halls["Gust"], head_points(&mut s, &l.stair()).unwrap(), &house).unwrap();
    for head in [shaft, landing] {
        let why = hall.fails(&[head]).unwrap();
        assert_eq!(
            why, "head 0 enters door 3's zone",
            "the shaft and the landing each enter the third door's zone"
        );
    }
    let room = lobby_room(&mut s, &l).unwrap();
    assert_eq!(room.d, seoul_below::rule::LOBBY);
    assert_eq!(
        slide(&hall, [shaft, landing], -1, room.d),
        None,
        "no slide: the lobby is LOBBY deep"
    );

    let (p, fits) = place(&section, &l, "Gust", &halls["Gust"], &house, &walls).unwrap();
    assert_eq!((p.rung, p.dx, p.dy), (Rung::Replace, m(-35.0), m(25.333)));
    assert!(fits.is_some());
    let heads = [p.shaft, p.landing];
    assert!(hall.fails(&heads).is_none());
    assert!(hall.stair_gap(&heads) >= house.clear_primary - house.joint_tol);
    let fit = p.fit.unwrap();
    assert_eq!(fit.lobby.d, m(seoul_below::rule::LOBBY));
    assert!(fit.passage.beside);
    let pas = seoul_below::keep::find(&section, "Corridors", "name", &l.passage()).unwrap();
    let (a, b) = (
        seoul_below::keep::point(pas.get("a")).unwrap(),
        seoul_below::keep::point(pas.get("b")).unwrap(),
    );
    assert_eq!(fit.passage.start.y, m(a.1), "the passage keeps the committed line");
    assert_eq!(
        (fit.passage.end.x, fit.passage.end.y),
        (m(b.0), m(b.1)),
        "and its gallery end"
    );
    assert_eq!(
        fit.passage.start.x, p.landing.x0,
        "it starts at the lobby's far end, under the landing's"
    );
}
