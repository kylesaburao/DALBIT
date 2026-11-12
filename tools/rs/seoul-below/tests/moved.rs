//! The node's output, whether the committed Below pages already hold it or not: the node runs once on the committed
//! pages, its pages are written under a scratch repo beside the Kit files and the archive it read, and every test reads
//! that output. A run on its own output is the identity (every lift kept, the same pages and fact), and the committed
//! fact is the output's; NEEDLE's shaft and landing keep `CLEAR_PRIMARY` behind the north door's glass and the lobby
//! its least depth; the tables the lift runtime reads agree with the rows; and a splice keeps every row outside the
//! lift's block, its indices shifted.
//! Run: `cargo test -p seoul-below --test moved`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::OnceLock;

use geom::Milli;
use kit::Kit;
use luaupage::{Map, Value};
use seoul_below::block::{LIFT_ROLE, select, splice};
use seoul_below::doors::{FIXTURE, HallInputs, read};
use seoul_below::fact::{LIFT_ID_HEAD, PATH as FACT_PATH};
use seoul_below::house::House;
use seoul_below::names::Lift;
use seoul_below::node::{Outcome, PAGES_DIR, rebuild, run, shortened};
use seoul_below::pages::Pages;
use seoul_below::place::Rung;
use seoul_below::rule::{Hall, LOBBY, Rect};
use seoul_below::tables::{head_points, lobby_room};
use seoul_core::rows::schema::{Col, Target};
use seoul_core::rows::{Cell, Ref};

/// The scratch repo's folder under cargo's test scratch space.
const SCRATCH: &str = "seoul-below-moved";

/// The tower whose lift the tests read.
const NEEDLE: &str = "Needle";
/// The tower whose re-placed lift a run reports and doesn't apply without its rebuilt rows.
const GUST: &str = "Gust";
/// The archive the walls come from, under the repo.
const ARCHIVE: &str = seoul_core::archive::ARCHIVE;

/// NEEDLE's service lift.
fn needle() -> Lift {
    Lift::new("A")
}

/// The towers' hall inputs, from the crate's copy of b6's fact.
fn halls() -> BTreeMap<String, HallInputs> {
    read(&Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap()
}

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The node's run on the committed pages, and the scratch repo that holds its pages beside a copy of each Kit file.
struct Output {
    out: Outcome,
    root: PathBuf,
}

/// The node's output (struct doc), made once for every test.
fn output() -> &'static Output {
    static OUTPUT: OnceLock<Output> = OnceLock::new();
    OUTPUT.get_or_init(|| {
        let out = run(&repo(), &halls(), &BTreeMap::new()).unwrap();
        let root = Path::new(env!("CARGO_TARGET_TMPDIR")).join(SCRATCH);
        if root.exists() {
            std::fs::remove_dir_all(&root).unwrap();
        }
        for file in Kit::load(&repo()).unwrap().files() {
            let to = root.join(file);
            std::fs::create_dir_all(to.parent().unwrap()).unwrap();
            std::fs::copy(repo().join(file), to).unwrap();
        }
        copy_tree(&repo().join(ARCHIVE), &root.join(ARCHIVE));
        let pages = root.join(PAGES_DIR);
        std::fs::create_dir_all(&pages).unwrap();
        for (path, text) in &out.texts {
            std::fs::write(pages.join(path.file_name().unwrap()), text).unwrap();
        }
        Output { out, root }
    })
}

/// Copies a folder's files and folders under `to`.
fn copy_tree(from: &Path, to: &Path) {
    std::fs::create_dir_all(to).unwrap();
    for e in std::fs::read_dir(from).unwrap() {
        let e = e.unwrap();
        if e.file_type().unwrap().is_dir() {
            copy_tree(&e.path(), &to.join(e.file_name()));
        } else {
            std::fs::copy(e.path(), to.join(e.file_name())).unwrap();
        }
    }
}

/// The output's pages.
fn pages() -> Pages {
    Pages::read(&output().root.join(PAGES_DIR)).unwrap()
}

/// Each page's file name and text.
fn named(texts: &[(PathBuf, String)]) -> Vec<(&std::ffi::OsStr, &str)> {
    texts
        .iter()
        .map(|(p, t)| (p.file_name().unwrap(), t.as_str()))
        .collect()
}

/// A record of a list by a string field.
fn record<'m>(m: &'m Map, list: &str, key: &str, value: &str) -> &'m Map {
    let Some(Value::List(items)) = m.get(list) else {
        panic!("no {list}")
    };
    items
        .iter()
        .filter_map(Value::as_map)
        .find(|r| matches!(r.get(key), Some(Value::Str(s)) if s == value))
        .unwrap()
}

/// A number field.
fn num(m: &Map, key: &str) -> f64 {
    match m.get(key) {
        Some(Value::Number(n)) => n.value(),
        _ => panic!("no number {key}"),
    }
}

#[test]
fn a_run_on_its_own_output_is_the_identity() {
    let first = output();
    let again = run(&first.root, &halls(), &BTreeMap::new()).unwrap();
    for r in again.report.iter().filter(|r| r.place.tower != GUST) {
        assert_eq!(
            (r.place.rung, r.place.dx, r.place.dy),
            (Rung::Keep, Milli(0), Milli(0)),
            "{}",
            r.place.tower
        );
    }
    assert_eq!(named(&again.texts), named(&first.out.texts));
    assert_eq!(again.fact, first.out.fact);
    let fact = Path::new(env!("CARGO_MANIFEST_DIR")).join(FACT_PATH);
    assert_eq!(
        std::fs::read_to_string(fact).unwrap(),
        first.out.fact.text().unwrap(),
        "the committed fact is the node's"
    );
    assert_eq!(first.out.fact.towers.len(), 3);
    let p = pages();
    let banks = p.modules[0]
        .page
        .typed
        .iter()
        .find(|t| t.type_name == "LiftFields")
        .unwrap();
    let Value::List(banks) = &banks.value else { panic!() };
    let mut seen = 0;
    for bank in banks.iter().filter_map(Value::as_map) {
        let Some(Value::Str(id)) = bank.get("id") else { continue };
        if !id.starts_with(LIFT_ID_HEAD) {
            continue;
        }
        let floors = bank.get("floors").and_then(Value::as_map).unwrap();
        let tower = floors
            .iter()
            .filter_map(|(_, f)| match f.as_map().and_then(|f| f.get("lobby")) {
                Some(Value::Str(path)) if path.ends_with(".Lobby.Heads") => path.split('.').nth(2),
                _ => None,
            })
            .next()
            .unwrap();
        let doors = bank.get("doors").and_then(Value::as_map).unwrap();
        let shaft = &first.out.fact.towers[tower].shaft;
        assert_eq!(
            shaft.door_w,
            num(doors, "door"),
            "{id}: the fact's door width is LiftFields'"
        );
        assert!(
            (shaft.door_mid - (num(doors, "a0") + num(doors, "size") / 2.0)).abs() < 1e-9,
            "{id}: the fact's door middle is LiftFields' car centre"
        );
        seen += 1;
    }
    assert_eq!(
        seen,
        first.out.fact.towers.len(),
        "every tower's door is a LiftFields bank's"
    );
}

#[test]
fn the_heads_clear_the_north_door_and_the_lobby_keeps_its_depth() {
    let house = House::read(&Kit::load(&repo()).unwrap()).unwrap();
    let mut section = pages().section_mut().unwrap().clone();
    let shaft = Rect::of(&head_points(&mut section, &needle().head_shaft()).unwrap()).unwrap();
    let landing = Rect::of(&head_points(&mut section, &needle().head_landing()).unwrap()).unwrap();
    let stair = head_points(&mut section, &needle().stair()).unwrap();
    let hall = Hall::new(&halls()[NEEDLE], stair, &house).unwrap();
    let room = lobby_room(&mut section, &needle()).unwrap();
    assert_eq!(hall.fails(&[shaft, landing]), None);
    let shaft_doors: Vec<f64> = hall
        .clearances(&[shaft, landing])
        .into_iter()
        .filter(|&(_, head, _)| head == 0)
        .map(|(_, _, d)| d)
        .collect();
    assert!(!shaft_doors.is_empty(), "the north door's band crosses the shaft");
    assert_eq!(
        shaft_doors.iter().copied().fold(f64::INFINITY, f64::min),
        house.clear_primary,
        "it stands exactly CLEAR_PRIMARY behind the glass"
    );
    assert!(room.d >= LOBBY);
}

#[test]
fn the_tables_agree_with_the_rows() {
    let p = pages();
    let section = p.modules[0].page.ret.as_map().unwrap().clone();
    let banks = p.modules[0]
        .page
        .typed
        .iter()
        .find(|t| t.type_name == "LiftFields")
        .unwrap();
    let Value::List(banks) = &banks.value else { panic!() };
    let bank = banks
        .iter()
        .filter_map(Value::as_map)
        .find(|b| matches!(b.get("id"), Some(Value::Str(s)) if *s == needle().id()))
        .unwrap();
    let doors = bank.get("doors").and_then(Value::as_map).unwrap();
    let face = num(doors, "face");
    let shaft_rec = record(&section, "Lifts", "id", &needle().id())
        .get("shaft")
        .and_then(Value::as_map)
        .unwrap();
    let mut s2 = section.clone();
    let shaft = Rect::of(&head_points(&mut s2, &needle().head_shaft()).unwrap()).unwrap();
    let landing = Rect::of(&head_points(&mut s2, &needle().head_landing()).unwrap()).unwrap();
    let room = lobby_room(&mut s2, &needle()).unwrap();
    assert_eq!(
        num(shaft_rec, "cx") + num(shaft_rec, "w") / 2.0,
        face,
        "Lifts' shaft and LiftFields' face"
    );
    assert_eq!(shaft.x1.to_f64(), face, "the shaft head's door side");
    assert_eq!(landing.x0.to_f64(), face, "the landing head");
    assert_eq!(
        Milli::from_f64(room.cx - room.d / 2.0).unwrap().to_f64(),
        face,
        "the lobby's landing side"
    );
    let rows = p.decode().unwrap().rows;
    let block = select(&rows, &needle()).unwrap();
    let meta_of = |i: usize| &rows.meta[rows.parts[i].meta as usize - 1];
    assert!(block.lift.iter().all(|&i| meta_of(i).source_id.contains(LIFT_ROLE)));
    let landing_wall: Vec<usize> = block
        .lift
        .iter()
        .copied()
        .filter(|&i| meta_of(i).component == "landing_wall")
        .collect();
    assert!(!landing_wall.is_empty());
    for &i in &landing_wall {
        // a landing-wall piece is turned a quarter, so its own y (the wall's thickness) runs along plan x
        let east = rows.parts[i].centre[0].to_f64() + rows.parts[i].size[1].to_f64() / 2.0;
        assert!(
            (east - face).abs() < 1e-9,
            "the landing wall's room face is LiftFields' face"
        );
    }
    let names: Vec<usize> = rows.rows[&seoul_core::rows::RowKey::PartNames]
        .iter()
        .filter(|r| matches!(&r[1], Cell::Str(s) if s == "LiftDoor"))
        .filter_map(|r| match &r[0] {
            Cell::Ref(Ref::Local(p)) => Some(*p as usize - 1),
            _ => None,
        })
        .filter(|p| block.lift.contains(p))
        .collect();
    assert_eq!(names.len(), 2, "two LiftDoor leaves");
    let y0 = names
        .iter()
        .map(|&i| rows.parts[i].centre[1].to_f64() - rows.parts[i].size[1].to_f64() / 2.0)
        .fold(f64::MAX, f64::min);
    let y1 = names
        .iter()
        .map(|&i| rows.parts[i].centre[1].to_f64() + rows.parts[i].size[1].to_f64() / 2.0)
        .fold(f64::MIN, f64::max);
    let car = num(doors, "a0") + num(doors, "size") / 2.0;
    assert!(((y0 + y1) / 2.0 - car).abs() < 1e-9, "the leaves centre on the car");
    assert!(
        (y1 - y0 - num(doors, "door")).abs() < 1e-9,
        "the leaves span LiftFields' door"
    );
    for &i in &names {
        let x = rows.parts[i].centre[0].to_f64();
        assert!(
            x < face && x > face - num(doors, "wall"),
            "a leaf stands in the landing wall"
        );
    }
}

#[test]
fn a_splice_keeps_every_row_outside_the_block() {
    let p = pages();
    let house = House::read(&Kit::load(&repo()).unwrap()).unwrap();
    let rows = p.decode().unwrap().rows;
    let block = select(&rows, &needle()).unwrap();
    let room = lobby_room(&mut p.clone().section_mut().unwrap().clone(), &needle()).unwrap();
    // the most the lobby can still shorten: to its least depth
    let dx = Milli::from_f64(room.d - LOBBY).unwrap();
    let (short, _, end) = shortened(&room, dx).unwrap();
    let port = rebuild(&rows, &block, &house, &short, end, (&needle(), NEEDLE)).unwrap();
    let mut back = rows.clone();
    splice(&mut back, &block, &port, (dx, Milli(0))).unwrap();
    let old_end = block.first + block.lobby.len() + block.lift.len();
    let new_end = block.first + port.parts.len() + block.lift.len();
    assert_eq!(rows.parts[..block.first], back.parts[..block.first]);
    assert_eq!(rows.parts[old_end..], back.parts[new_end..]);
    assert_eq!((&rows.models, &rows.meta), (&back.models, &back.meta));
    let shift = |i: u32| {
        if i as usize > old_end {
            i as usize + new_end - old_end
        } else {
            i as usize
        }
    };
    for (key, list) in &rows.rows {
        let outside = |r: &&Vec<Cell>| {
            key.fields().iter().zip(r.iter()).all(|((_, c), cell)| match (c, cell) {
                (Col::Ref(Target::Part), Cell::Ref(Ref::Local(i))) => {
                    (*i as usize) <= block.first || (*i as usize) > old_end
                }
                _ => true,
            })
        };
        let moved: Vec<Vec<Cell>> = list
            .iter()
            .filter(outside)
            .map(|r| {
                key.fields()
                    .iter()
                    .zip(r)
                    .map(|((_, c), cell)| match (c, cell) {
                        (Col::Ref(Target::Part), Cell::Ref(Ref::Local(i))) => {
                            Cell::Ref(Ref::Local(u32::try_from(shift(*i)).unwrap()))
                        }
                        _ => cell.clone(),
                    })
                    .collect()
            })
            .collect();
        let kept: Vec<&Vec<Cell>> = back.rows[key]
            .iter()
            .filter(|r| {
                key.fields().iter().zip(r.iter()).all(|((_, c), cell)| match (c, cell) {
                    (Col::Ref(Target::Part), Cell::Ref(Ref::Local(i))) => {
                        (*i as usize) <= block.first || (*i as usize) > new_end
                    }
                    _ => true,
                })
            })
            .collect();
        assert_eq!(moved.iter().collect::<Vec<_>>(), kept, "{key:?}");
    }
    for (i, &k) in block.lift.iter().enumerate() {
        let (a, b) = (&rows.parts[k], &back.parts[block.first + port.parts.len() + i]);
        assert_eq!(b.centre[0].0 - a.centre[0].0, dx.0, "a lift row moves by dx");
        assert_eq!(
            (a.centre[1], a.centre[2], a.size, &a.finish),
            (b.centre[1], b.centre[2], b.size, &b.finish)
        );
    }
}
