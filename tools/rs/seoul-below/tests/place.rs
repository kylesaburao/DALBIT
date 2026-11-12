//! The rule's rungs on the committed Below pages and b6's hall inputs (the crate's copy of the towers fact): NEEDLE's
//! and SKY GATE's lifts keep their places (R0) and the run leaves their pages, tables and fact as committed; GUST's
//! fails R0 (its shaft and landing enter the third door's zone) and R1 (its lobby is already `LOBBY` deep), and R2 re-places
//! it beside the stair with its passage on the committed line, its gallery end unchanged.
//! Run: `cargo test -p seoul-below --test place`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use geom::Milli;
use kit::Kit;
use seoul_below::doors::{FIXTURE, read};
use seoul_below::house::House;
use seoul_below::keep::Walls;
use seoul_below::names::Lift;
use seoul_below::node::{PAGES_DIR, run};
use seoul_below::pages::Pages;
use seoul_below::place::Rung;
use seoul_below::rule::{Hall, Rect, place, slide};
use seoul_below::tables::{head_points, lobby_room};

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn m(v: f64) -> Milli {
    Milli::from_f64(v).unwrap()
}

#[test]
fn needle_and_sky_gate_keep_their_places_and_pages() {
    let halls = read(&Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap();
    let out = run(&repo(), &halls, &BTreeMap::new()).unwrap();
    for (tower, letter) in [("Needle", "A"), ("SkyGate", "B")] {
        let r = out.report.iter().find(|r| r.place.tower == tower).unwrap();
        assert_eq!(
            (r.place.letter.as_str(), r.place.rung, r.place.dx, r.place.dy),
            (letter, Rung::Keep, Milli(0), Milli(0)),
            "{tower}"
        );
    }
    let committed = Pages::read(&repo().join(PAGES_DIR)).unwrap().texts().unwrap();
    assert_eq!(
        out.texts, committed,
        "a run with no rebuilt rows leaves the pages as committed"
    );
    let fact = std::fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join(seoul_below::fact::PATH)).unwrap();
    assert_eq!(out.fact.text().unwrap(), fact, "and the fact");
}

#[test]
fn gust_fails_r0_and_r1_and_takes_r2_beside_the_stair() {
    let repo = repo();
    let house = House::read(&Kit::load(&repo).unwrap()).unwrap();
    let walls = Walls::read(&repo, &house).unwrap();
    let halls = read(&Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap();
    let mut pages = Pages::read(&repo.join(PAGES_DIR)).unwrap();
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
