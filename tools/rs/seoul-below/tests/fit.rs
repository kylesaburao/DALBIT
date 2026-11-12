//! `lift_fit`'s oracle: at offset 0 on the committed Below pages, the port gives SKY GATE's and GUST's committed B1
//! lobbies (their Room records' centre and depth, on the page lattice) and passages (their Corridor records' `a` and
//! `b`, each within `OVERLAP_TOL`: the Python fitted from unrounded floats). SKY GATE's passage leaves the lobby's far side (`_passage_from`), GUST's runs beside it
//! (`_passage_beside`). NEEDLE's lobby is left out: its committed depth is the R1 slide's, off `lift_fit`'s steps.
//! Run: `cargo test -p seoul-below --test fit`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use geom::Milli;
use seoul_below::fit::{lift_fit, shaft_size};
use seoul_below::house::House;
use seoul_below::keep::{Walls, blocks, find, gallery, num, point};
use seoul_below::names::Lift;
use seoul_below::node::PAGES_DIR;
use seoul_below::pages::Pages;
use seoul_below::place::At;
use seoul_below::rule::Rect;
use seoul_below::tables::head_points;
use seoul_core::tolerance::OVERLAP_TOL;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// `OVERLAP_TOL` in thousandths: the Python fitted from its unrounded floats, the port from the page's rounded ones.
fn tol() -> i64 {
    m(OVERLAP_TOL).0
}

fn m(v: f64) -> Milli {
    Milli::from_f64(v).unwrap()
}

/// The fit at the committed place of lift `letter` against its committed records.
fn oracle(letter: &str, beside: bool) {
    let repo = repo();
    let house = House::read(&kit::Kit::load(&repo).unwrap()).unwrap();
    let walls = Walls::read(&repo, &house).unwrap();
    let mut pages = Pages::read(&repo.join(PAGES_DIR)).unwrap();
    let l = Lift::new(letter);
    let mut section = pages.section_mut().unwrap().clone();
    let shaft = Rect::of(&head_points(&mut section, &l.head_shaft()).unwrap()).unwrap();
    let c = (
        (shaft.x0.to_f64() + shaft.x1.to_f64()) / 2.0,
        (shaft.y0.to_f64() + shaft.y1.to_f64()) / 2.0,
    );
    let lobby = find(&section, "Rooms", "name", &l.lobby()).unwrap();
    let door_x = if num(lobby, "cx").unwrap() > c.0 { 1 } else { -1 };
    let g = gallery(&section, &l, &walls).unwrap();
    let keep = blocks(&section, &l, &walls).unwrap();
    let fit = lift_fit(&g, c, door_x, shaft_size(house.svc_shaft, &walls), &walls, &keep)
        .unwrap()
        .lattice()
        .unwrap();
    assert_eq!(
        (fit.lobby.c, fit.lobby.d),
        (
            At {
                x: m(num(lobby, "cx").unwrap()),
                y: m(num(lobby, "cy").unwrap())
            },
            m(num(lobby, "d").unwrap())
        ),
        "{letter}: the lobby"
    );
    let pas = find(&section, "Corridors", "name", &l.passage()).unwrap();
    let (a, b) = (point(pas.get("a")).unwrap(), point(pas.get("b")).unwrap());
    let near = |p: At, q: (f64, f64)| (p.x.0 - m(q.0).0).abs() <= tol() && (p.y.0 - m(q.1).0).abs() <= tol();
    assert!(
        near(fit.passage.start, a) && near(fit.passage.end, b),
        "{letter}: the passage {:?} to {:?}, not {a:?} to {b:?}",
        fit.passage.start,
        fit.passage.end
    );
    assert_eq!(fit.passage.beside, beside, "{letter}: beside");
}

#[test]
fn sky_gate_lift_fits_where_it_stands() {
    oracle("B", false);
}

#[test]
fn gust_lift_fits_where_it_stands() {
    oracle("C", true);
}
