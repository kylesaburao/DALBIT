//! The hall package's offline tests: the table loads and its own counts hold; every class of v3 is built, row for row;
//! the built rows are the table's rows, clear their keep-outs, are parts the limits allow and are placed
//! by their layers; every finish built is Kit's and looks as the table draws it; every light has one host and a Kit
//! kind; the Seats are their hosts' share, face as the table says and are refused without a facing; each built
//! planting kind makes the parts its row counts; and every key has its own element, its `b` in the hall's range.
//!
//! Run: `cargo test -p seoul-facades hall` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::path::PathBuf;

use geom::Vec3;
use kit::{Key, Kit, Value};
use seoul_core::facts::tower_key::TowerKey;

use super::classes::RANKING;
use super::keep::{IN_KEEP_OUT, Reader, clear};
use super::keys::{ClassId, Group, HallKey, KeepId, LightKind, PlantKind};
use super::lift;
use super::lights::{Host, host};
use super::planting::{placement, rock_masses};
use super::seats::{NO_FACING, seats};
use super::status::{Package, PlantStatus, Status, plant_status, status};
use super::table::{DATA_FILE, HallTable, TableLight, parse, table};
use super::{Source, element_of_key, parts_and_lights, plant_parts, seat_parts, seats_of, table_parts};
use crate::FacadeError;
use crate::game::layers::{self, DetailLayer};
use crate::game::park::solids::Local;
use crate::lower::{Coplanar, PartRow, Placed, Placement};
use crate::names::{Builder, DetailOwner, ElementKind, ElementPart, Helper, StudyTower, detail_range};
use crate::study::PieceTag;
use crate::study::gust::sites::junction as sites;
use crate::study::site::SiteData;

/// Kit's light table, a kind's class field and a Seat's thickness.
const LIGHT: &str = "Light";
const CLASS: &str = "class";
const SEAT_T: [&str; 2] = ["Detail", "SEAT_T"];
/// A swatch's material and colour items.
const MATERIAL_ITEM: i64 = 1;
const COLOUR_ITEM: i64 = 2;

fn repo() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

pub(super) fn kit() -> Kit {
    Kit::load(&repo()).unwrap()
}

fn coplanar() -> Coplanar {
    Coplanar::read(&kit()).unwrap().0
}

fn tol() -> f64 {
    coplanar().tol
}

pub(super) fn gust_place() -> Placement {
    let site = &SiteData::load().unwrap().sites[StudyTower::Gust.as_str()];
    Placement {
        tower: TowerKey::Gust,
        centre: site.c,
        yaw_deg: site.yaw,
    }
}

fn tag() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: sites::JUNCTION,
        call: 0,
    }
}

fn t() -> &'static HallTable {
    table().unwrap()
}

/// The table's text with `from` replaced by `to` once (`from` empty: as it is).
fn edited(from: &str, to: &str) -> String {
    let text = std::fs::read_to_string(PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(DATA_FILE)).unwrap();
    assert!(from.is_empty() || text.contains(from), "{from}");
    text.replacen(from, to, 1)
}

/// Catches a data file that drifts from the artifact: its pieces, placements, Seats and lights number the page's own
/// totals, and every key's rows by class are the page's `perKey`.
#[test]
fn the_table_loads_and_its_counts_hold() {
    let t = t();
    assert_eq!(t.pieces.len(), t.totals.pieces);
    assert_eq!(t.plants.len(), t.totals.plants);
    assert_eq!(t.seats.len(), t.totals.seats);
    assert_eq!(t.lights.len(), t.totals.lights);
    for c in &t.classes {
        assert_eq!(t.pieces.iter().filter(|p| p.class == c.id).count(), c.count, "{}", c.id);
    }
}

/// Catches a loader that takes a miscounted class: a class whose `count` is not its rows' is refused.
#[test]
fn a_miscounted_class_is_refused() {
    let first = &t().classes[0];
    let from = format!("\"count\":{},\"fin\":\"{}\"", first.count, first.entry);
    let to = format!("\"count\":{},\"fin\":\"{}\"", first.count + 1, first.entry);
    assert!(matches!(parse(&edited(&from, &to)), Err(FacadeError::Data { .. })));
}

/// Catches a class left off or built by the wrong package: every class of the accepted v3 is built, the corridor's
/// deck classes by the tower in its element and by the corridor elsewhere, the facade's sub-mullions by the junction
/// package alone, so the hall's built rows by class are the table's counts, and none of the sub-mullions.
#[test]
fn every_class_is_built() {
    use ClassId as C;
    let t = t();
    let deck = [C::Deck, C::Board, C::Rod, C::Guard, C::Rail];
    for p in &t.pieces {
        let package = match status(p.class, p.key) {
            Status::Built(package) => package,
            Status::Junction => {
                assert!(matches!(p.key, HallKey::Facade(_)), "{} in {}", p.class, p.key);
                continue;
            }
            Status::RuntimeOwned => {
                assert_eq!(p.class, C::CabLight, "{} in {} is runtime-owned", p.class, p.key);
                continue;
            }
            Status::NotYet => panic!("{} in {} waits", p.class, p.key),
        };
        if deck.contains(&p.class) {
            let tower = p.key.group() == Some(super::keys::Group::Tower);
            assert_eq!(package == Package::Tower, tower, "{} in {}", p.class, p.key);
        }
    }
    let parts = table_parts(t, &gust_place(), TowerKey::Gust, tol()).unwrap();
    for c in &t.classes {
        let built = parts
            .iter()
            .filter(|p| matches!(p.source, Source::Piece(r) if t.pieces[r].class == c.id))
            .count();
        let want = if matches!(c.id, C::FacadeSub | C::CabLight) {
            0
        } else {
            c.count
        };
        assert_eq!(built, want, "{}", c.id);
    }
}

/// Catches a built row the package drops, adds or moves to another element: the built parts are the built rows, each
/// in its key's element, and every one clears the keep-outs it reads (an error otherwise).
#[test]
fn the_built_rows_are_the_tables_rows() {
    let t = t();
    let parts = table_parts(t, &gust_place(), TowerKey::Gust, tol()).unwrap();
    let built: Vec<usize> = (0..t.pieces.len())
        .filter(|r| matches!(status(t.pieces[*r].class, t.pieces[*r].key), Status::Built(_)))
        .collect();
    let made: Vec<usize> = parts
        .iter()
        .map(|p| match p.source {
            Source::Piece(r) => r,
            other => panic!("{other:?}"),
        })
        .collect();
    assert_eq!(made, built);
    for p in &parts {
        let Source::Piece(r) = p.source else { continue };
        assert_eq!(p.element, element_of_key(TowerKey::Gust, t.pieces[r].key).unwrap());
    }
}

/// Catches a keep-out assertion that never fires: a part standing in the plate is refused, one touching it is not.
#[test]
fn a_part_in_a_keep_out_is_refused() {
    let t = t();
    let plate = t.keep.iter().find(|k| k.id == KeepId::Plate).unwrap();
    let mid = Vec3::new(
        (plate.lo[0] + plate.hi[0]) / 2.0,
        (plate.lo[1] + plate.hi[1]) / 2.0,
        (plate.lo[2] + plate.hi[2]) / 2.0,
    );
    let inside = Local::turned(mid, 0.0, [1.0, 1.0, 1.0]);
    let refused = clear(&inside, Reader::Class(Package::Ground), &t.keep, tol());
    assert!(matches!(refused, Err(FacadeError::Junction(IN_KEEP_OUT))));
    let touching = Local::turned(Vec3::new(plate.lo[0] - 0.5, mid.y, mid.z), 0.0, [1.0, 1.0, 1.0]);
    let below = Local::turned(Vec3::new(mid.x, plate.lo[1] - 0.5, mid.z), 0.0, [1.0, 1.0, 1.0]);
    assert!(clear(&touching, Reader::Class(Package::Tower), &[*plate], tol()).is_ok());
    assert!(clear(&below, Reader::Class(Package::Tower), &[*plate], tol()).is_ok());
}

/// Catches a finish the build reads that Kit lacks or draws otherwise: every built class's, every built planting
/// kind's and the Seats' finish is a `Kit.SeoulTowers.Finish` swatch of the table's material and colour.
#[test]
fn every_built_finish_is_kits_and_looks_as_drawn() {
    let t = t();
    let kit = kit();
    let mut entries: BTreeSet<String> = t
        .pieces
        .iter()
        .filter(|p| matches!(status(p.class, p.key), Status::Built(_)))
        .map(|p| t.class(p.class).unwrap().entry.clone())
        .collect();
    for k in PlantKind::ALL
        .iter()
        .filter(|k| matches!(plant_status(**k), PlantStatus::Built(_)))
    {
        entries.extend(t.plant_kind(*k).unwrap().finishes().into_iter().map(str::to_owned));
    }
    for entry in &entries {
        let finish = crate::lower::finish::entry_finish(entry);
        let Ok(Value::Table(swatch)) = kit.value(&finish.path()) else {
            panic!("{entry} is no Kit swatch");
        };
        let drawn = &t.fin[entry];
        let Some(Value::Enum(material)) = swatch.get(&Key::Index(MATERIAL_ITEM)) else {
            panic!("{entry}'s material");
        };
        let Some(Value::Color3(colour)) = swatch.get(&Key::Index(COLOUR_ITEM)) else {
            panic!("{entry}'s colour");
        };
        assert_eq!(material.name, drawn.material, "{entry}");
        assert_eq!(colour.to_rgb8(), Some(drawn.colour), "{entry}");
    }
}

/// Catches a light hung on nothing or on two pieces, and a kind Kit lacks: every light has one host in its element,
/// every one is made but the two in the cab ceiling panels (runtime-owned with them), and every kind is a Kit.Light entry.
#[test]
fn every_light_has_one_host_and_a_kit_kind() {
    let t = t();
    let kit = kit();
    for kind in LightKind::ALL {
        // A kind's class is static where its colour may not be (`Kit.Light.LiftCar.Color` is Kit.Display's).
        let found = kit.str(&[LIGHT, kind.as_str(), CLASS]);
        assert!(found.is_ok(), "Kit.Light.{kind}: {found:?}");
    }
    let tol = tol();
    let mut owned = 0;
    for l in &t.lights {
        match host(t, l, tol).unwrap() {
            Host::Built(row) => {
                assert_eq!(t.pieces[row].key, l.key);
                assert_ne!(t.pieces[row].class, ClassId::CabLight);
            }
            Host::RuntimeOwned => {
                owned += 1;
                assert_eq!(l.kind, LightKind::LiftCar, "{} in {} is runtime-owned", l.kind, l.key);
            }
            Host::NotYet => panic!("{} in {} waits", l.kind, l.key),
        }
    }
    assert_eq!(owned, 2, "the two cab lights are runtime-owned");
    let (_, lights) = parts_and_lights(t, &gust_place(), TowerKey::Gust, tag(), seat_t(), coplanar()).unwrap();
    assert_eq!(lights.values().map(Vec::len).sum::<usize>(), t.lights.len() - owned);
}

/// Catches a light of an element whose pieces are all runtime-owned erroring or waiting: it is runtime-owned.
#[test]
fn a_light_of_a_runtime_owned_element_is_runtime_owned() {
    let mut table = t().clone();
    table.pieces.retain(|p| p.class == ClassId::CabLight);
    let key = table.pieces[0].key;
    table.pieces.retain(|p| p.key == key);
    // Past every piece along X: each piece's centre plus its three sizes reaches beyond it, turned or not.
    let x = table
        .pieces
        .iter()
        .map(|p| p.centre[0] + p.size.iter().sum::<f64>())
        .fold(f64::NEG_INFINITY, f64::max);
    let [_, y, z] = table.pieces[0].centre;
    let light = TableLight {
        kind: LightKind::LiftCar,
        key,
        at: [x, y, z],
    };
    assert_eq!(host(&table, &light, tol()).unwrap(), Host::RuntimeOwned);
}

pub(super) fn seat_t() -> f64 {
    kit().number(&SEAT_T).unwrap()
}

/// Catches a Seat sized or turned otherwise than its row and host say: each is its host's share, `SEAT_T` thick, its
/// top the row's place and its look the row's facing.
#[test]
fn seats_are_their_hosts_share_and_face_as_the_table_says() {
    let t = t();
    let tol = tol();
    let seat_t = seat_t();
    let made = seats(t, seat_t, tol).unwrap();
    assert_eq!(made.len(), t.seats.len(), "every Seat's host is built");
    for s in &made {
        let row = &t.seats[s.row];
        let host = &t.pieces[s.host];
        let on = made.iter().filter(|o| o.host == s.host).count() as f64;
        let mut size = s.local.size;
        size[..2].sort_by(f64::total_cmp);
        let mut want = [host.size[0] / on, host.size[2]];
        want.sort_by(f64::total_cmp);
        assert!(
            (size[0] - want[0]).abs() <= tol && (size[1] - want[1]).abs() <= tol,
            "{size:?}"
        );
        assert!((size[2] - seat_t).abs() <= tol);
        assert!((s.local.centre.y + seat_t / 2.0 - row.at[1]).abs() <= tol);
        let f = row.facing.unwrap().to_radians();
        assert!(
            (s.local.axes[1] - Vec3::new(f.cos(), 0.0, f.sin())).length() <= tol,
            "the look"
        );
    }
    let parts = seat_parts(t, &gust_place(), TowerKey::Gust, seat_t, tol).unwrap();
    assert!(parts.iter().all(|p| p.flags.seat && p.layer == DetailLayer::HallSeat));
}

/// Catches a guessed facing: a Seat row with no facing is an error.
#[test]
fn a_seat_without_a_facing_is_refused() {
    let text = edited("", "");
    let start = text.find(",\"facing\":").unwrap();
    let end = start + 1 + text[start + 1..].find([',', '}']).unwrap();
    let cut = format!("{}{}", &text[..start], &text[end..]);
    let refused = parse(&cut).unwrap();
    assert!(refused.seats.iter().any(|s| s.facing.is_none()));
    assert!(matches!(
        seats(&refused, seat_t(), tol()),
        Err(FacadeError::Junction(NO_FACING))
    ));
}

/// Catches a planting kind built with another part count than its row's: each built kind's placement makes its
/// `plantKinds[kind].parts`, exactly, and a kind that waits makes none.
#[test]
fn each_built_plant_kind_makes_its_rows_parts() {
    let (t, coplanar) = (t(), coplanar());
    let mut differ = Vec::new();
    for (row, p) in t.plants.iter().enumerate() {
        let parts = placement(t, row, p, tag(), coplanar).unwrap();
        let want = match plant_status(p.kind) {
            PlantStatus::Built(_) => t.plant_kind(p.kind).unwrap().parts,
            PlantStatus::NotYet => 0,
        };
        if parts.len() != want {
            differ.push((row, parts.len()));
        }
    }
    assert_eq!(differ, [], "the placements whose parts differ from their row's");
    plant_parts(t, &gust_place(), TowerKey::Gust, tag(), coplanar).unwrap();
}

/// Catches a part the limits refuse or two parts the layers can't part: every part the package makes is a part, and
/// the layers place them all against one another on the slab with no clash.
#[test]
fn every_part_is_a_part_and_the_layers_place_them() {
    let t = t();
    let kit = kit();
    let (coplanar, _) = Coplanar::read(&kit).unwrap();
    let place = gust_place();
    let (parts, _) = parts_and_lights(t, &place, TowerKey::Gust, tag(), seat_t(), coplanar).unwrap();
    // Each part its own call, so an error's tag names the part.
    let mut placed: Vec<Placed> = parts
        .iter()
        .enumerate()
        .map(|(call, p)| Placed {
            element: p.element,
            solid: p.solid,
            finish: p.finish.clone(),
            tag: PieceTag {
                call: u32::try_from(call).unwrap(),
                ..tag()
            },
        })
        .collect();
    let layers: Vec<DetailLayer> = parts.iter().map(|p| p.layer).collect();
    let seats = seats_of(t, &place).unwrap();
    let laid = layers::place_ranked(&mut placed, &layers, &[], coplanar, &seats, &RANKING, coplanar.set);
    match &laid {
        Err(crate::lower::LowerError::Thin { tag, size }) => {
            let part = &parts[tag.call as usize];
            panic!(
                "{:?} ({:?}, {:?}) left {size}",
                part.source, part.layer, part.solid.size
            );
        }
        Err(crate::lower::LowerError::Unmapped { tag, why }) => {
            let part = &parts[tag.call as usize];
            panic!(
                "{:?} ({:?}, {:?}, {:?}): {why}",
                part.source, part.layer, part.finish, part.local
            );
        }
        _ => {}
    }
    laid.unwrap();
    for (p, part) in placed.iter().zip(&parts) {
        let row = PartRow::of_min(&p.solid, &p.finish, p.tag, coplanar.set);
        assert!(
            row.is_ok(),
            "{:?} ({:?}): {:?} placed {:?}",
            part.source,
            part.layer,
            part.solid.size,
            p.solid.size
        );
    }
}

/// Catches two keys sharing an element, or a hall element landing on a facade one: every key of the table has its own
/// element, and only a facade key maps to the junction's.
#[test]
fn every_key_has_its_own_element() {
    let keys: BTreeSet<HallKey> = t().pieces.iter().map(|p| p.key).collect();
    let ids: BTreeSet<_> = keys
        .iter()
        .map(|k| element_of_key(TowerKey::Gust, *k).unwrap())
        .collect();
    assert_eq!(ids.len(), keys.len());
    let [first, last] = detail_range(DetailOwner::Hall);
    assert_eq!(
        Group::ALL.len(),
        usize::try_from(last - first + 1).unwrap(),
        "the groups fill the hall's range"
    );
    let (parts, _) = parts_and_lights(t(), &gust_place(), TowerKey::Gust, tag(), seat_t(), coplanar()).unwrap();
    for p in &parts {
        let ElementPart::Element { kind, b, .. } = p.element.part else {
            panic!("{:?}", p.element);
        };
        assert_eq!(kind, ElementKind::Detail);
        assert!(
            (first..=last).contains(&b),
            "{:?}: b {b} outside the hall's {first} to {last}",
            p.element
        );
    }
    for k in &keys {
        assert_eq!(HallKey::parse(&k.to_string()).unwrap(), *k, "{k} reads back");
    }
}

/// A level box in plan space (up is plan z) from `lo` to `hi`, of `finish`.
fn plan_box(lo: [f64; 3], hi: [f64; 3], finish: &str) -> Placed {
    let centre = Vec3::new((lo[0] + hi[0]) / 2.0, (lo[1] + hi[1]) / 2.0, (lo[2] + hi[2]) / 2.0);
    Placed {
        element: element_of_key(TowerKey::Gust, t().pieces[0].key).unwrap(),
        solid: crate::lower::solid::Solid {
            shape: seoul_core::rows::Shape::Box,
            centre,
            axes: [Vec3::X, Vec3::Y, Vec3::Z],
            size: [hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]],
        },
        finish: crate::lower::finish::entry_finish(finish),
        tag: tag(),
    }
}

/// A plane in plan space at height `z`, facing down into it.
fn floor_at(z: f64) -> layers::Seat {
    layers::Seat {
        normal: Vec3::new(0.0, 0.0, -1.0),
        offset: -z,
    }
}

/// Catches a hidden foot that steps or clashes: two parts of different finishes whose feet lie in one plane, on each
/// of the hall's declared grounds (the slab's top and the floor's, the courses', the lawns' and the beds'), neither
/// step nor fail; with no seat there, the later one's foot steps.
#[test]
fn a_foot_on_either_floor_neither_steps_nor_fails() {
    let t = t();
    let coplanar = Coplanar::read(&kit()).unwrap().0;
    let place = gust_place();
    let seats = seats_of(t, &place).unwrap();
    for name in super::GROUND_TOPS {
        let z = t.k(name).unwrap();
        // The seat's plane, as the hall declares it, at this height.
        assert!(
            seats
                .iter()
                .any(|s| (s.offset - s.normal.dot(junction_point(&place, z))).abs() <= coplanar.tol)
        );
        let parts = || {
            vec![
                plan_box([0.0, 0.0, z], [4.0, 4.0, z + 1.0], "TowerPave"),
                // Only its foot shares a plane with the first: its top and sides stand clear of the first's.
                plan_box([2.0, 1.0, z], [6.0, 3.0, z + 0.5], "TowerLawn"),
            ]
        };
        let order = [DetailLayer::HallFloor, DetailLayer::HallBed];
        let mut seated = parts();
        layers::place_ranked(&mut seated, &order, &[], coplanar, &[floor_at(z)], &order, coplanar.set).unwrap();
        assert_eq!(seated, parts(), "{name}: nothing steps");
        let mut bare = parts();
        layers::place_ranked(&mut bare, &order, &[], coplanar, &[], &order, coplanar.set).unwrap();
        assert_ne!(
            bare[1].solid,
            parts()[1].solid,
            "{name}: with no seat the later foot steps"
        );
    }
}

/// A point at height `y` of J's frame in plan space.
fn junction_point(place: &Placement, y: f64) -> Vec3 {
    crate::game::junction::frame::point(place, [0.0, y, 0.0])
}

/// Catches a step counted in the long default table: in a three-layer ranking, a face that shares a plane with a fixed
/// row of another finish steps its layer's place in the ranking, 1 to 3 sets, not its place in `DetailLayer::ALL` (27
/// and up for the hall's), and a layer the ranking lacks is an error.
#[test]
fn a_ranked_face_steps_its_place_in_the_ranking() {
    let coplanar = Coplanar::read(&kit()).unwrap().0;
    let ranking = [DetailLayer::HallFloor, DetailLayer::HallCourse, DetailLayer::HallBed];
    let fixed = plan_box([0.0, 0.0, -1.0], [10.0, 10.0, 0.0], "TowerConcrete");
    let fixed_row = PartRow::of(&fixed.solid, &fixed.finish, fixed.tag).unwrap();
    for (k, layer) in ranking.iter().enumerate() {
        let mut part = vec![plan_box([2.0, 2.0, -1.0], [4.0, 4.0, 0.0], "TowerLawn")];
        layers::place_ranked(
            &mut part,
            &[*layer],
            &[&fixed_row],
            coplanar,
            &[],
            &ranking,
            coplanar.set,
        )
        .unwrap();
        let top = part[0].solid.centre.z + part[0].solid.size[2] / 2.0;
        let sets = (k + 1) as f64;
        assert!(
            (top + sets * coplanar.set).abs() <= coplanar.tol / 2.0,
            "{layer:?}: its top steps {sets} sets"
        );
    }
    let mut part = vec![plan_box([2.0, 2.0, -1.0], [4.0, 4.0, 0.0], "TowerLawn")];
    let unranked = layers::place_ranked(
        &mut part,
        &[DetailLayer::HallGlow],
        &[&fixed_row],
        coplanar,
        &[],
        &ranking,
        coplanar.set,
    );
    assert!(matches!(
        unranked,
        Err(crate::lower::LowerError::Unmapped {
            why: layers::LAYER_UNRANKED,
            ..
        })
    ));
}

/// `Kit.Detail.COPLANAR_SET`: the set-back of the course ends at MOONLIGHT's kerb. gust-room's `Kit.Room.Proud` is the
/// same value from the same root; once gust-room-build's `Kit.Room` is on main this reads `Kit.Room.Proud` instead.
const KERB_SET: [&str; 2] = ["Detail", "COPLANAR_SET"];

/// Catches a course end that meets MOONLIGHT's kerb face, or stands off it by anything but one set: every course that
/// ends within two sets of the plate ends exactly `Kit.Detail.COPLANAR_SET` from its face, and some do.
#[test]
fn the_course_ends_stand_one_set_off_the_kerb() {
    let t = t();
    let set = kit().number(&KERB_SET).unwrap();
    let tol = tol();
    let plate = t.keep.iter().find(|k| k.id == KeepId::Plate).unwrap();
    let mut ends = 0;
    for p in t.pieces.iter().filter(|p| p.class == ClassId::Course) {
        let local = super::frame::piece_local(p);
        let half = |k: usize| {
            (0..3)
                .map(|a| (local.axes[a].to_array()[k] * local.size[a]).abs() / 2.0)
                .sum::<f64>()
        };
        let (lo, hi) = (
            [0, 2].map(|k| p.centre[k] - half(k)),
            [0, 2].map(|k| p.centre[k] + half(k)),
        );
        let (plo, phi) = ([plate.lo[0], plate.lo[2]], [plate.hi[0], plate.hi[2]]);
        // The gap along each ground axis to the plate's faces, where the course lies across the other axis's span.
        for (k, other) in [(0, 1), (1, 0)] {
            if hi[other] <= plo[other] || lo[other] >= phi[other] {
                continue;
            }
            for gap in [plo[k] - hi[k], lo[k] - phi[k]] {
                if (0.0..2.0 * set).contains(&gap) {
                    // Within the coplanar tolerance of one set back: off the kerb's plane, and no further.
                    assert!((gap - set).abs() <= tol, "{} at {:?}: {gap}", p.key, p.centre);
                    ends += 1;
                }
            }
        }
    }
    assert!(ends > 0, "the courses that end at the kerb");
}

/// Catches a part limit that moves for the study or lets a hall part through it shouldn't: `PartRow::of` is `of_min` at
/// the study's thinnest part, row for row, and still refuses the table's 0.1 rows; at the fit-out's minimum
/// (`Kit.Detail.COPLANAR_SET`) a 0.1 course is a row and a course a tenth as thick is refused.
#[test]
fn the_part_limit_is_the_studys_but_for_the_fit_out() {
    use crate::lower::limits::MIN_THICKNESS;
    let set = Coplanar::read(&kit()).unwrap().0.set;
    let place = gust_place();
    let mut thin = 0;
    for p in &t().pieces {
        let s = super::frame::solid(&place, p);
        let finish = crate::lower::finish::entry_finish(&t().class(p.class).unwrap().entry);
        let study = PartRow::of(&s, &finish, tag());
        assert_eq!(study, PartRow::of_min(&s, &finish, tag(), MIN_THICKNESS));
        let under = s.size.iter().copied().fold(f64::INFINITY, f64::min) < MIN_THICKNESS;
        assert_eq!(study.is_err(), under, "{} at {:?}", p.class, p.centre);
        assert!(
            PartRow::of_min(&s, &finish, tag(), set).is_ok(),
            "{} at {:?}",
            p.class,
            p.centre
        );
        thin += usize::from(under);
    }
    assert!(thin > 0, "some rows are under the study's thinnest part");
    let course = t().pieces.iter().find(|p| p.class == ClassId::Course).unwrap();
    let mut s = super::frame::solid(&place, course);
    let finish = crate::lower::finish::entry_finish(&t().class(ClassId::Course).unwrap().entry);
    let up = (0..3).min_by(|a, b| s.size[*a].total_cmp(&s.size[*b])).unwrap();
    s.size[up] /= 10.0;
    assert!(matches!(
        PartRow::of_min(&s, &finish, tag(), set),
        Err(crate::lower::LowerError::Thin { .. })
    ));
}

/// Catches a rock's moss pad run over its bed's edge stones: every pad (a square turned an eighth of a turn, its
/// corners its radius from its centre) stands no nearer any edge stone of its element than its radius, across the
/// ground, and every rock keeps its pad.
#[test]
fn a_rocks_moss_pad_stays_off_its_beds_edge_stones() {
    let (t, tol) = (t(), tol());
    let moss = t.plant_kind(PlantKind::Rock).unwrap().finishes()[1].to_owned();
    let mut pads = 0;
    let rocks = t.plants.iter().filter(|p| p.kind == PlantKind::Rock).count();
    for (row, plant) in t.plants.iter().enumerate().filter(|(_, p)| p.kind == PlantKind::Rock) {
        for pad in placement(t, row, plant, tag(), coplanar())
            .unwrap()
            .iter()
            .filter(|p| p.entry == moss)
        {
            pads += 1;
            let (x, z) = (pad.local.centre.x, pad.local.centre.z);
            let radius = pad.local.size[0] / std::f64::consts::SQRT_2;
            for edge in t
                .pieces
                .iter()
                .filter(|p| p.key == plant.key && p.class == ClassId::BedEdge)
            {
                let (s, c) = edge.yaw.to_radians().sin_cos();
                let (dx, dz) = (x - edge.centre[0], z - edge.centre[2]);
                let (u, w) = (dx * c + dz * s, -dx * s + dz * c);
                let out = |along: f64, size: f64| (along.abs() - size / 2.0).max(0.0);
                let gap = out(u, edge.size[0]).hypot(out(w, edge.size[2]));
                assert!(
                    gap >= radius - tol,
                    "rock row {row}: its pad reaches {radius}, an edge stone {gap} off"
                );
            }
        }
    }
    assert_eq!(pads, rocks);
}

/// The corners of the box `l`.
fn box_corners(l: &Local) -> Vec<Vec3> {
    let half = l.size.map(|s| s / 2.0);
    let mut out = Vec::new();
    for a in [-1.0, 1.0] {
        for b in [-1.0, 1.0] {
            for c in [-1.0, 1.0] {
                out.push(l.centre + l.axes[0] * (a * half[0]) + l.axes[1] * (b * half[1]) + l.axes[2] * (c * half[2]));
            }
        }
    }
    out
}

/// How deep the boxes `a` and `b` run into each other: their least overlap along their separating axes (each one's
/// three axes and the crossings of the two), none or less where they are apart.
fn box_depth(a: &Local, b: &Local) -> f64 {
    let (ca, cb) = (box_corners(a), box_corners(b));
    let mut axes: Vec<Vec3> = a.axes.iter().chain(&b.axes).copied().collect();
    for u in a.axes {
        for v in b.axes {
            if let Ok(n) = u.cross(v).normalise() {
                axes.push(n);
            }
        }
    }
    axes.iter()
        .map(|n| {
            let span = |c: &[Vec3]| {
                c.iter()
                    .map(|p| p.dot(*n))
                    .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), d| (lo.min(d), hi.max(d)))
            };
            let ((alo, ahi), (blo, bhi)) = (span(&ca), span(&cb));
            ahi.min(bhi) - alo.max(blo)
        })
        .fold(f64::INFINITY, f64::min)
}

/// Catches a rock run into its bed's edge stones: every part of every rock (its base, cap, skirt, crest and moss pad)
/// runs no deeper than `tol` into any edge stone of its element, no part of its mass reaches farther from the foot than
/// its base's corners as made (the rock's margin), and a rock whose parts as made are clear of the stones keeps them as made.
#[test]
fn a_rock_stays_off_its_beds_edge_stones() {
    let (t, tol) = (t(), tol());
    let (mut rocks, mut fitted) = (0, 0);
    for (row, plant) in t.plants.iter().enumerate().filter(|(_, p)| p.kind == PlantKind::Rock) {
        rocks += 1;
        let stones: Vec<Local> = t
            .pieces
            .iter()
            .filter(|p| p.key == plant.key && p.class == ClassId::BedEdge)
            .map(super::frame::piece_local)
            .collect();
        let made = rock_masses(plant, tag()).unwrap();
        let parts = placement(t, row, plant, tag(), coplanar()).unwrap();
        let [x, _, z] = plant.at;
        let reach = |l: &Local| {
            box_corners(l)
                .iter()
                .map(|p| (p.x - x).hypot(p.z - z))
                .fold(0.0, f64::max)
        };
        let most = reach(&made[0]);
        for (k, part) in parts.iter().enumerate() {
            for (s, stone) in stones.iter().enumerate() {
                let depth = box_depth(&part.local, stone);
                assert!(
                    depth <= tol,
                    "rock row {row}: its part {k} runs {depth} into edge stone {s}"
                );
            }
        }
        for (k, part) in parts.iter().take(made.len()).enumerate() {
            let far = reach(&part.local);
            assert!(
                far <= most + tol,
                "rock row {row}: its part {k} reaches {far}, its base {most}"
            );
        }
        let crossed = made.iter().any(|m| stones.iter().any(|s| box_depth(m, s) > tol));
        let kept = made.iter().zip(&parts).all(|(m, p)| *m == p.local);
        assert!(crossed || kept, "rock row {row}: clear of its stones, yet fitted");
        fitted += usize::from(crossed);
    }
    assert!(rocks > 0 && fitted < rocks, "{fitted} of {rocks} rocks fitted");
}

/// The lift note, whose names section lists the park lift's names (`Kit.Lifts.Park.Names`' strings).
const LIFT_NOTE: &str = "docs/detail-notes/66/hall-park-lift.md";

/// Catches a park lift part its runtime can't find: each stop's two door leaves carry the door name and its cab floor
/// its stop's floor name (the 151 stop's floor top the table's `MAIN_FLOOR`, the park's under it), the five markers
/// carry theirs, every name but the leaves' is on one part, and every name is the lift note's.
#[test]
fn the_park_lift_names_its_parts_as_its_runtime_finds_them() {
    let (t, tol) = (t(), tol());
    let names = lift::names(t, tol).unwrap();
    let on = |name: &str| {
        names
            .iter()
            .filter(|(_, n)| **n == name)
            .map(|(s, _)| *s)
            .collect::<Vec<_>>()
    };
    assert_eq!(on(lift::NAMES.door).len(), 4, "two leaves a stop");
    let stops = lift::stops(t, tol).unwrap();
    let main = t.k(lift::MAIN_FLOOR).unwrap();
    for stop in &stops {
        let names_of = stop.names();
        assert_eq!(on(names_of.floor), [Source::Piece(stop.floor)]);
        let p = &t.pieces[stop.floor];
        let top = p.centre[1] + p.size[1] / 2.0;
        assert_eq!((top - main).abs() <= tol, stop.upper, "{}", names_of.floor);
        for name in [names_of.call, names_of.display] {
            assert!(matches!(on(name).as_slice(), [Source::Marker(_)]), "{name}");
        }
    }
    assert!(matches!(on(lift::NAMES.panel).as_slice(), [Source::Marker(_)]));
    let note = std::fs::read_to_string(repo().join(LIFT_NOTE)).unwrap();
    let all = [
        lift::NAMES.door,
        lift::NAMES.seam,
        lift::NAMES.panel,
        lift::NAMES.upper.floor,
        lift::NAMES.upper.call,
        lift::NAMES.upper.display,
        lift::NAMES.park.floor,
        lift::NAMES.park.call,
        lift::NAMES.park.display,
    ];
    for name in all {
        assert!(note.contains(&format!("`{name}`")), "{name}: not the lift note's");
    }
}

/// Catches a marker off its wall, facing away from its user or in another part: each marker is centred on the face
/// of the one row it mounts on (it runs into that row by half its size) and into no other part the hall makes; a call
/// point and a display face their stop's landing, the panel faces into the 151 cab, along its door's wall.
#[test]
fn the_park_lift_markers_stand_on_their_walls_facing_their_users() {
    let (t, tol) = (t(), tol());
    let stops = lift::stops(t, tol).unwrap();
    let (parts, _) = parts_and_lights(t, &gust_place(), TowerKey::Gust, tag(), seat_t(), coplanar()).unwrap();
    let places = lift::marker_places(t, tol).unwrap();
    for (k, m) in places.iter().enumerate() {
        let local = m.local();
        assert!(
            parts.iter().any(|p| p.source == Source::Marker(k) && p.local == local),
            "{}: made",
            m.name
        );
        let into: Vec<(Source, f64)> = parts
            .iter()
            .filter(|p| p.source != Source::Marker(k))
            .map(|p| (p.source, box_depth(&local, &p.local)))
            .filter(|(_, d)| *d > tol)
            .collect();
        assert!(
            matches!(into.as_slice(), [(Source::Piece(_), d)] if (d - lift::MARKER / 2.0).abs() <= tol),
            "{}: in {into:?}",
            m.name
        );
        let stop = stops
            .iter()
            .find(|s| [s.names().call, s.names().display].contains(&m.name));
        match stop {
            Some(s) => assert!(m.facing.dot(s.landing) > 1.0 - tol, "{}: faces its landing", m.name),
            None => {
                let upper = stops.iter().find(|s| s.upper).unwrap();
                assert_eq!(m.name, lift::NAMES.panel);
                assert!(
                    m.facing.dot(upper.landing).abs() <= tol,
                    "the panel faces along its door's wall"
                );
                let to_door = upper.door - m.on;
                assert!(
                    to_door.dot(m.facing) > 0.0,
                    "the panel faces into the cab, toward its door"
                );
            }
        }
    }
    assert_eq!(places.len(), 5);
}

/// Catches a park lift name on the wrong part or shared with another: the door name is on the lift's leaves alone, the
/// seam name on no part, each cab floor's and marker's on one part, and none of them is a name the house's lift lobby
/// gives its parts.
#[test]
fn the_park_lift_names_are_its_own() {
    let (t, tol) = (t(), tol());
    let names = lift::names(t, tol).unwrap();
    for (source, name) in &names {
        if *name == lift::NAMES.door {
            assert!(
                matches!(source, Source::Piece(r) if t.pieces[*r].class == ClassId::LiftLeaf),
                "{source:?}"
            );
        } else {
            assert_ne!(*name, lift::NAMES.seam);
            assert_eq!(names.values().filter(|n| *n == name).count(), 1, "{name}: one part");
        }
    }
    let lobby = [
        crate::game::park::lobby::names::name::DOOR,
        crate::game::park::lobby::names::name::SEAM,
    ];
    assert!(names.values().all(|n| !lobby.contains(n)));
    assert!(!lobby.contains(&lift::NAMES.seam));
}
