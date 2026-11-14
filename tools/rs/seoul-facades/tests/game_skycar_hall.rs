//! The hall's south balcony under the sky car's switch (`game::skycar::hall_cut`, brief 68): GUST's hall built with
//! `BAYS` off and on, against the same fixed rows. With it off, `hall.balcony.S` holds the table's 12 rows for it (its
//! deck, board, 3 guards, 3 rails and 4 rods) and their fine detail after them; with it on, that element is gone, with
//! no light or sign left in it, and every other element's rows, lights and signs are exactly those with it off (the cut
//! comes after the hall is placed, so no neighbour steps differently). No fine-detail part that meets a balcony row is
//! hosted first outside the balcony, so the cut leaves no fixing orphaned in a neighbour's element. Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test game_skycar_hall` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use ground_support::{built, repo};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::GameOut;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::hall::detail::{HallDetailValues, details};
use seoul_facades::game::hall::keys::HallKey;
use seoul_facades::game::hall::table::table;
use seoul_facades::game::hall::{HALL, HallInputs, element_of_key, hall};
use seoul_facades::game::junction::Switch;
use seoul_facades::game::skycar::hall_cut;
use seoul_facades::lower::Coplanar;
use seoul_facades::study::PieceTag;

/// The table's rows in the balcony the bay replaces (the hall table's perKey for it).
const BALCONY_ROWS: usize = 12;

/// GUST's hall with the sky car's switch `bays`, against no fixed rows.
fn built_hall(bays: Switch) -> (GameOut, TowerKey) {
    let b = built(TowerKey::Gust);
    let kit = Kit::load(&repo()).unwrap();
    let coplanar = Coplanar::read(&kit).unwrap().0;
    let detail = HallDetailValues::read(&kit).unwrap().0;
    let map = ElementMap::of(b.place.tower, &b.t, &b.t.prims).unwrap();
    let element_of = |tag: &PieceTag| map.element_of(tag);
    let out = hall(&HallInputs {
        switch: HALL,
        t: &b.t,
        place: &b.place,
        element_of: &element_of,
        fixed: &[],
        coplanar,
        seat_t: kit.number(&["Detail", "SEAT_T"]).unwrap(),
        detail,
        bays,
    })
    .unwrap();
    (out, b.place.tower)
}

#[test]
fn the_bay_takes_out_the_south_balcony_and_nothing_else() {
    let (off, tower) = built_hall(Switch::Off);
    let (on, _) = built_hall(Switch::On);
    assert_eq!(hall_cut(Switch::Off), None, "with BAYS off nothing is cut");
    let key: HallKey = hall_cut(Switch::On).unwrap();
    let cut = element_of_key(tower, key).unwrap();
    let t = table().unwrap();
    let table_rows = t.pieces.iter().filter(|p| p.key == key).count();
    assert_eq!(table_rows, BALCONY_ROWS, "the table's rows in {key}");
    let rows = off.rows.get(&cut).map_or(0, Vec::len);
    assert!(
        rows >= BALCONY_ROWS,
        "BAYS off: {cut} holds its {BALCONY_ROWS} rows and their detail ({rows})"
    );
    assert!(!on.rows.contains_key(&cut), "BAYS on: {cut} holds no rows");
    assert!(
        !on.lights.contains_key(&cut) && !on.signs.contains_key(&cut),
        "BAYS on: and no light or sign"
    );
    let mut rest = off.clone();
    rest.rows.remove(&cut);
    rest.lights.remove(&cut);
    rest.signs.remove(&cut);
    assert_eq!(on, rest, "BAYS on: every other element is as with it off");
}

#[test]
fn no_detail_meeting_the_balcony_is_hosted_outside_it() {
    let kit = Kit::load(&repo()).unwrap();
    let coplanar = Coplanar::read(&kit).unwrap().0;
    let values = HallDetailValues::read(&kit).unwrap().0;
    let t = table().unwrap();
    let key = hall_cut(Switch::On).unwrap();
    let orphans: Vec<_> = details(t, &values, coplanar)
        .unwrap()
        .into_iter()
        .filter(|p| p.hosts.iter().any(|h| t.pieces[*h].key == key) && t.pieces[p.hosts[0]].key != key)
        .map(|p| (p.class, p.hosts))
        .collect();
    assert!(
        orphans.is_empty(),
        "detail meeting {key} but hosted outside it: {orphans:?}"
    );
}
