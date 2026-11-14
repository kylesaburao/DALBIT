//! The garden detail (`game::garden_fit`, brief 64 item 31.3) on the three towers as stage 1 builds them, each
//! lowered and planted unturned, with the park's rows on SKY GATE:
//!
//! - **Counts:** each item's parts, Seats and lights (`garden_fit::tally`), printed for the builder's report: the
//!   park's items, the six terraces alike, and GUST's and NEEDLE's trees.
//! - **Cushion names:** the jeongja's four cushion Seats are named `TEA_CUSHIONS`, each once, and no other row is.
//! - **The tablet place:** the park's runtime hook (brief 67) names the tea table and stands its tablet place on the
//!   table's top at the plan's side, its seats the cushions; the table and the cushions are rows of the place's own
//!   element (the tea-table override), each where it stood.
//! - **Its own elements:** every row is in a `garden_fit` element, none in an element another package makes, and the
//!   only lowered row in one is the tea table; the Seats collide and are Seats; each light hangs on a row of its
//!   element.
//! - **Placement:** a turned and moved SKY GATE makes the same parts, item by item.
//! - **On the step:** on GUST, another finish's foot on a planted step inside a shrub's foot leaves the shrub on the
//!   step, unmoved; the shrub's element, its foot beside its soil ring's in the step's plane, passes `towers.coplanar`
//!   standing on the package's floors (`garden_fit::seats`), and fails it standing on none.
//! - **Inside the margins:** each rock's two more pieces stay within its blob's margin and each tree's spur lobes
//!   within its blob (`planting::shapes::margin`).
//! - **No shared planes:** on SKY GATE, the detail's rows with the rows they stand against share no face plane
//!   across looks (`towers.coplanar`).
//! - **The stone facing:** each facing stands in front of its raised lawn's side to the lawn's top, `FACING_T` thick,
//!   and enters no walk surface, stair or stone body.
//! - **Walks:** on SKY GATE's ledge with the detail's colliding rows as obstacles and its copings as floors, the flood
//!   from the lift lobby still reaches every bench's front, the jeongja's floor through its entry and the deck, and
//!   reaches the front of every Seat on the seating wall and a point beside every cushion.
//! - **The seating wall:** at most 40 long, its top the benches' seat top, on a lawn off every path slab, at least
//!   6 from the legs, the core, the guards and every stone terrace, and clear of every plant and bollard.
//!
//! - **The sky car's gate:** with the gate in the park's guard toward GUST (`game::skycar::park_gate`), the detail is
//!   the same less the one guard post that stood in the gate, and no post stands in it.
//!
//! Run: `cargo test -p seoul-facades --test game_garden_fit` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "game_park_support/mod.rs"]
mod support;

use std::collections::{BTreeMap, VecDeque};
use std::sync::OnceLock;

use geom::frame::{Frame as GeomFrame, RowAngles};
use geom::{Vec2, Vec3};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::checks::Values;
use seoul_facades::checks::coplanar::{COUNT_TEXTURED_SAME_FINISH, Looks, coplanar, coplanar_seated};
use seoul_facades::checks::grid::{
    Area, GRID, Grid as CheckGrid, Level, REACH_SLACK, START_REACH, Walk, distance2, inside,
};
use seoul_facades::checks::row_solid;
use seoul_facades::checks::walks::flood;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::garden_fit::fittings::{SeatingWall, WALL_LEN};
use seoul_facades::game::garden_fit::pavilion::host as cushion_host;
use seoul_facades::game::garden_fit::stone::{COURSE_H, FACING_T, GROUND_SITES};
use seoul_facades::game::garden_fit::terrace::gate_site;
use seoul_facades::game::garden_fit::{PARK_BLOCK, Tally, garden_fit, tally};
use seoul_facades::game::garden_fit::{TEA_CUSHIONS, element_of as fit_element, seats as fit_seats};
use seoul_facades::game::junction::Switch;
use seoul_facades::game::layers::{DetailLayer, Seat};
use seoul_facades::game::park::jeongja::{Frame, TEA_TABLE};
use seoul_facades::game::park::{ParkBox, ParkOut, WALK_SITES, lobby_element, park, park_boxes};
use seoul_facades::game::planting::planting_against;
use seoul_facades::game::planting::plants::{PlantKind, plants};
use seoul_facades::game::planting::shapes::{TREE_FOOT, margin, rock_extras, tree_extras};
use seoul_facades::game::skycar::{ParkGate, park_gate};
use seoul_facades::game::{DetailInputs, GameOut, GameRow};
use seoul_facades::lower::finish::finish as lower_finish;
use seoul_facades::lower::{Coplanar, PartRow, Placement, lower};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat, StudyTower};
use seoul_facades::page::hooks::Hook;
use seoul_facades::run::park_hooks::tablet_place;
use seoul_facades::run::park_runtime::TabletValues;
use seoul_facades::run::stage1::{self, Stage1};
use seoul_facades::study::park::{PY, site};
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{PieceTag, Prim, Tower};
use support::grid::{Foot, G, Grid, Solid, of_box, of_row};
use support::{kit, riser, values};

/// Lengths computed two ways agree this closely.
const CLOSE: f64 = 1e-6;
/// The clearance off a route that isn't primary (`studio/Workspace.README.lua` section 4).
const CLEAR: f64 = 6.0;
/// The seating wall's longest (the brief).
const WALL_MOST: f64 = 40.0;
/// The most a face stands off where it was laid after the coplanar set-back: a step of the set, taken at most twice
/// (`Kit.Detail.COPLANAR_SET` is 2 * COPLANAR_TOL; the check's own values come from Kit).
const STEPPED: f64 = 0.05;
/// SKY GATE's terraces.
const TERRACES: usize = 6;

/// One tower lowered and planted unturned, with its detail.
struct World {
    tower: StudyTower,
    place: Placement,
    /// The rows made before the detail pass, by element.
    made: GameOut,
    park: Option<ParkOut>,
    fit: GameOut,
    tally: Vec<Tally>,
}

fn stage() -> &'static Stage1 {
    static STAGE: OnceLock<Stage1> = OnceLock::new();
    STAGE.get_or_init(|| stage1::build(&SiteData::load().unwrap()).unwrap())
}

fn tower(which: StudyTower) -> &'static Tower {
    &stage().tower(which).unwrap().t
}

fn coplanar_values() -> Coplanar {
    Coplanar::read(kit()).unwrap().0
}

/// The most a detail face moves off a plane it shares (`game::layers`): past a stack of up to the table's length of
/// slots, by up to the table's length of sets.
fn layer_step_most() -> f64 {
    coplanar_values().set * (2 * DetailLayer::TOP) as f64
}

/// `which` lowered, planted and detailed: unturned on the study's axis, or `turned` and moved as SKY GATE stands.
fn world(which: StudyTower, turned: bool) -> World {
    world_gated(which, turned, None)
}

/// [`world`] with the sky car's gate in the park's guard (`game::skycar::ParkGate`), or none.
fn world_gated(which: StudyTower, turned: bool, gate: Option<ParkGate>) -> World {
    let t = tower(which);
    let key = which.tower_key();
    let place = if turned {
        Placement {
            tower: key,
            ..support::placed()
        }
    } else {
        Placement {
            tower: key,
            centre: [0.0, 0.0],
            yaw_deg: 0.0,
        }
    };
    let map = ElementMap::of(key, t, &t.prims).unwrap();
    let element_of = |tag: &PieceTag| map.element_of(tag);
    let park = (which == StudyTower::Gate).then(|| park(t, &place, &values()).unwrap());
    let core = park.as_ref().map_or(&[][..], |p| &p.replaced[..]);
    let finish_of = |m: Mat| lower_finish(m, key);
    let lowered = lower(t, &t.prims, &place, &finish_of, &element_of, core, coplanar_values()).unwrap();
    let mut made = GameOut::default();
    for (id, rows) in lowered.rows {
        let rows = rows
            .into_iter()
            .map(|part| GameRow {
                flags: map.flags(&part.tag),
                part,
                name: None,
            })
            .collect();
        made.rows.insert(id, rows);
    }
    let fixed: Vec<&PartRow> = made.rows.values().flatten().map(|r| &r.part).collect();
    let planted = planting_against(t, &place, &element_of, &fixed, coplanar_values()).unwrap();
    made.merge(planted);
    if let Some(p) = &park {
        made.merge(p.out.clone());
    }
    let fixed: Vec<&PartRow> = made.rows.values().flatten().map(|r| &r.part).collect();
    let inputs = DetailInputs {
        t,
        place: &place,
        map: &map,
        fixed: &fixed,
        stops: &[],
        coplanar: coplanar_values(),
        gate,
    };
    let fit = garden_fit(&inputs).unwrap();
    let tally = tally(&inputs).unwrap();
    World {
        tower: which,
        place,
        made,
        park,
        fit,
        tally,
    }
}

fn gate() -> &'static World {
    static GATE: OnceLock<World> = OnceLock::new();
    GATE.get_or_init(|| world(StudyTower::Gate, false))
}

fn print_tally(w: &World) {
    let (mut parts, mut seats, mut lights) = (0, 0, 0);
    for t in &w.tally {
        println!(
            "tally {:?} {}: {} parts, {} Seats, {} lights",
            w.tower, t.item, t.parts, t.seats, t.lights
        );
        parts += t.parts;
        seats += t.seats;
        lights += t.lights;
    }
    println!(
        "tally {:?} total: {parts} parts, {seats} Seats, {lights} lights",
        w.tower
    );
}

fn item<'a>(w: &'a World, name: &str) -> Vec<&'a Tally> {
    w.tally.iter().filter(|t| t.item.starts_with(name)).collect()
}

#[test]
fn the_counts_per_item() {
    let w = gate();
    print_tally(w);
    let rows: usize = w.fit.rows.values().map(Vec::len).sum();
    assert_eq!(
        rows,
        w.tally.iter().map(|t| t.parts).sum::<usize>(),
        "every part is a row"
    );
    let lights: usize = w.fit.lights.values().map(Vec::len).sum();
    assert_eq!(lights, w.tally.iter().map(|t| t.lights).sum::<usize>());
    let one = |name: &str| *item(w, name).first().unwrap();
    assert!(one("G1").parts > 0 && one("G3").parts > 0 && one("G2").parts > 0 && one("G5").parts > 0);
    let boxes = park_boxes(tower(StudyTower::Gate));
    let count = |at: u32, mat: Mat| boxes.iter().filter(|b| b.site() == at && b.mat == mat).count();
    // The jeongja: 4 lanterns lit and 4 cushion Seats.
    assert_eq!((one("G4").seats, one("G4").lights), (4, 4));
    // Five parts a telescope and two a plate.
    assert_eq!(one("G7").parts, 7 * count(site::SCOPE_POSTS, Mat::Dark));
    // A light a flight, and a nosing on each of its steps.
    let flights = count(site::STAIRS, Mat::Pave);
    assert_eq!(one("G8").lights, flights);
    assert!(one("G8").parts >= 3 * flights);
    // A coping a rim, the landing's rim in two.
    assert_eq!(one("G6 pool").parts, 5);
    assert!(one("G6 guard").seats > 0);
    // The six terraces are alike.
    let terraces = item(w, "terrace");
    assert_eq!(terraces.len(), TERRACES);
    for t in &terraces {
        assert_eq!((t.parts, t.seats, t.lights), (terraces[0].parts, terraces[0].seats, 0));
    }
    // 3 benches' Seats and 20 stools'.
    assert!(terraces[0].seats > 20);
    assert!(one("trees").parts.is_multiple_of(4), "four more parts a terrace tree");
}

/// The counts don't depend on where the tower stands: a turned and moved SKY GATE makes the same parts, item by
/// item, though its rows step back in other places.
/// Catches a cushion Seat losing its stable name, or two sharing one: each name in `TEA_CUSHIONS` is on exactly one
/// Seat row, and no other row carries one.
#[test]
fn the_jeongjas_cushions_are_named_in_order() {
    let named: Vec<&GameRow> = gate()
        .fit
        .rows
        .values()
        .flatten()
        .filter(|r| r.name.is_some())
        .collect();
    assert_eq!(named.len(), TEA_CUSHIONS.len(), "only the cushions are named");
    for name in TEA_CUSHIONS {
        let rows: Vec<&&GameRow> = named.iter().filter(|r| r.name == Some(name)).collect();
        assert_eq!(rows.len(), 1, "{name} is on exactly one row");
        assert!(rows[0].flags.seat, "{name} is a Seat");
    }
}

/// Catches the jeongja's tablet place standing anywhere but on its tea table at the plan's side (brief 67, the park's
/// runtime hooks): with their values read from Kit and SkyGardenPlan, `run::park_hooks::tablet_place` names exactly one
/// row `TEA_TABLE`, the study's centre block; its seats are the four cushions in `TEA_CUSHIONS`' order; and its foot
/// lies on the table's top, nearer the tablet side's cushion than any other, looking from that side across the table.
#[test]
fn the_tablet_place_stands_on_the_tea_table_at_its_side() {
    let w = gate();
    let mut out = w.made.clone();
    out.merge(w.fit.clone());
    let tablet = TabletValues::read(kit(), &support::repo()).unwrap();
    let t = tower(StudyTower::Gate);
    let (id, hook) = tablet_place(t, &w.place, &mut out, &tablet)
        .unwrap()
        .expect("SKY GATE's jeongja");
    let Hook::TabletPlace(place) = hook else {
        panic!("not a tablet place hook");
    };
    let named = out
        .rows
        .values()
        .flatten()
        .filter(|r| r.name == Some(TEA_TABLE))
        .count();
    assert_eq!(named, 1, "one {TEA_TABLE}");
    let table = &out.rows[&id][place.table];
    assert_eq!(table.name, Some(TEA_TABLE));
    assert_eq!(table.part.tag, Frame::of(t).unwrap().block.tag, "the centre block");
    let names: Vec<&str> = place.seats.iter().map(|s| s.name).collect();
    assert_eq!(names, TEA_CUSHIONS);
    let cushions: Vec<&GameRow> = place.seats.iter().map(|s| &out.rows[&id][s.row]).collect();
    for (c, name) in cushions.iter().zip(TEA_CUSHIONS) {
        assert_eq!(c.name, Some(name));
    }
    let p = &table.part;
    let [yaw, pitch, roll] = p.angles;
    let frame = GeomFrame::from_row(p.centre, RowAngles { yaw, pitch, roll });
    let o = place.offset.0.map(|m| m.to_f64());
    let local = Vec3::new(o[0], o[1], o[2]);
    assert!(
        local.x.abs() <= p.size.x / 2.0 && local.y.abs() <= p.size.y / 2.0,
        "on the table's top"
    );
    assert!((local.z - p.size.z / 2.0).abs() < CLOSE, "at the top's height");
    let foot = frame.compose(&GeomFrame::from_row(
        local,
        RowAngles {
            yaw: o[3],
            pitch: o[4],
            roll: o[5],
        },
    ));
    let look = foot.axes()[1];
    let nearest = cushions
        .iter()
        .min_by(|a, b| {
            let d = |r: &GameRow| (r.part.centre - foot.position).length();
            d(a).total_cmp(&d(b))
        })
        .unwrap();
    let toward = nearest.part.centre - p.centre;
    let side = Vec3::new(toward.x, toward.y, 0.0).normalise().unwrap();
    assert!(
        (look + side).length() < 1e-3,
        "looks from its side's cushion across the table"
    );
}

/// Catches a tablet place whose seats are rows of another element than its table's: each element is grafted on its own,
/// so its SeatList ObjectValues would point across elements and could dangle (the Seoul fingerprint gate's "Towers: no
/// cross-chunk reference", TabletPlace > SeatList > TeaCushion1..4 in `park` pointing into `garden_fit`); and catches
/// the tea-table override moving or changing a part. On SKY GATE the place's element is its cushions' `garden_fit`
/// element (their host's), its table and its four seats are rows of it, and lowering with every piece in its slot's
/// element (no override) makes the same rows, the table's alone in another element.
#[test]
fn the_tablet_places_table_and_seats_are_rows_of_its_element_where_they_stood() {
    let w = gate();
    let t = tower(StudyTower::Gate);
    let key = StudyTower::Gate.tower_key();
    let jeongja = Frame::of(t).unwrap();
    let map = ElementMap::of(key, t, &t.prims).unwrap();
    let cushions_at = fit_element(&map.placed(&cushion_host(&jeongja)).unwrap().slot);
    let mut out = w.made.clone();
    out.merge(w.fit.clone());
    let tablet = TabletValues::read(kit(), &support::repo()).unwrap();
    let (id, hook) = tablet_place(t, &w.place, &mut out, &tablet).unwrap().unwrap();
    let Hook::TabletPlace(place) = hook else {
        panic!("not a tablet place hook");
    };
    assert_eq!(id, cushions_at, "the place is in its cushions' element");
    assert_eq!(map.element_of(&jeongja.block.tag), id, "the table is in it");
    assert_eq!(out.rows[&id][place.table].part.tag, jeongja.block.tag);
    for (seat, name) in place.seats.iter().zip(TEA_CUSHIONS) {
        let row = &out.rows[&id][seat.row];
        assert_eq!(row.name, Some(name), "{name} a row of the place's element");
        assert!(row.flags.seat);
    }
    // The lowering both ways: the override moves the table's row and nothing else, and changes no row.
    let place = &w.place;
    let core = w.park.as_ref().map_or(&[][..], |p| &p.replaced[..]);
    let finish_of = |m: Mat| lower_finish(m, key);
    let slot_of = |tag: &PieceTag| {
        map.placed(tag)
            .map_or_else(|| map.element_of(tag), |p| p.slot.id().unwrap())
    };
    let after = lower(
        t,
        &t.prims,
        place,
        &finish_of,
        &|tag| map.element_of(tag),
        core,
        coplanar_values(),
    )
    .unwrap();
    let before = lower(t, &t.prims, place, &finish_of, &slot_of, core, coplanar_values()).unwrap();
    let was = slot_of(&jeongja.block.tag);
    assert_eq!(was.kind(), Some(ElementKind::Park), "the table's own element");
    let is_table = |r: &PartRow| r.tag == jeongja.block.tag;
    let [table] = before.rows[&was].iter().filter(|r| is_table(r)).collect::<Vec<_>>()[..] else {
        panic!("one lowered table row");
    };
    assert_eq!(
        after.rows[&id].as_slice(),
        std::slice::from_ref(table),
        "the table, as it stood, alone"
    );
    let kept: Vec<PartRow> = before.rows[&was].iter().filter(|r| !is_table(r)).cloned().collect();
    assert_eq!(after.rows[&was], kept, "its element's other rows as they were");
    assert!(
        !before.rows.contains_key(&id),
        "no lowered row in the cushions' element before"
    );
    for (e, rows) in &before.rows {
        if *e != was {
            assert_eq!(&after.rows[e], rows, "{e}");
        }
    }
    assert_eq!(after.rows.len(), before.rows.len() + 1);
}

#[test]
fn a_turned_tower_makes_the_same_parts() {
    let turned = world(StudyTower::Gate, true);
    assert_eq!(turned.tally, gate().tally);
    check_elements(&turned);
}

#[test]
fn gust_and_needle_gain_their_trees_detail_only() {
    for which in [StudyTower::Gust, StudyTower::Needle] {
        let w = world(which, false);
        print_tally(&w);
        let trees = plants(tower(which))
            .unwrap()
            .iter()
            .filter(|p| p.kind == PlantKind::Tree)
            .count();
        let made = item(&w, "trees")[0].parts;
        assert!(trees > 0);
        // Four more parts and a soil ring a tree; on GUST's planted steps a shrub of three more.
        assert!(
            made >= 5 * trees && (made - 5 * trees).is_multiple_of(3),
            "{made} for {trees} trees"
        );
        assert_eq!(made > 5 * trees, which == StudyTower::Gust);
        assert_eq!(
            w.tally.iter().map(|t| t.parts).sum::<usize>(),
            made,
            "nothing but the trees' detail"
        );
        assert_eq!(w.tally.iter().map(|t| t.seats + t.lights).sum::<usize>(), 0);
        check_elements(&w);
    }
}

/// The lowest point of a row, plan space (up is plan z).
fn row_foot(r: &PartRow) -> f64 {
    row_solid(r).unwrap().aabb().unwrap().min().z
}

/// Catches a shrub lifted off its step by another finish's foot in the step's plane (brief 66 21.41, "Seat plants on
/// the floor"): on GUST, a column of another finish standing on the step inside the first azalea shrub's foot leaves
/// the shrub as it was, its foot on its tree's foot, since the step's top is a floor the package stands on.
#[test]
fn a_shrub_stays_on_its_step_round_another_finishs_foot() {
    let which = StudyTower::Gust;
    let (t, key) = (tower(which), which.tower_key());
    let w = world(which, false);
    let azalea = lower_finish(Mat::Azalea, key);
    let shrub_of = |fit: &GameOut, tag: PieceTag| -> Vec<PartRow> {
        let rows = fit.rows.values().flatten().map(|r| &r.part);
        rows.filter(|r| r.tag == tag && r.finish == azalea).cloned().collect()
    };
    let tag = w
        .fit
        .rows
        .values()
        .flatten()
        .find(|r| r.part.finish == azalea)
        .unwrap()
        .part
        .tag;
    let shrub = shrub_of(&w.fit, tag);
    let foot = shrub.iter().min_by(|a, b| row_foot(a).total_cmp(&row_foot(b))).unwrap();
    let mass = plants(t)
        .unwrap()
        .into_iter()
        .flat_map(|p| p.masses)
        .find(|m| m.tag == tag)
        .unwrap();
    let step = mass.centre.y - TREE_FOOT * mass.semi.x;
    assert!(
        (row_foot(foot) - step).abs() < CLOSE,
        "the shrub stands on its tree's step"
    );
    // The column: a quarter of the disc's width square and as tall as the disc is wide, its foot on the step.
    let wide = foot.size.y.min(foot.size.z);
    let column = PartRow {
        shape: Shape::Box,
        centre: Vec3::new(foot.centre.x, foot.centre.y, step + wide / 2.0),
        size: Vec3::new(wide / 4.0, wide / 4.0, wide),
        angles: [0.0; 3],
        finish: lower_finish(Mat::Stone, key),
        tag: PieceTag {
            builder: Builder::Gust,
            helper: Helper::Inline,
            site: 0,
            call: 0,
        },
    };
    let map = ElementMap::of(key, t, &t.prims).unwrap();
    let fixed: Vec<&PartRow> = w
        .made
        .rows
        .values()
        .flatten()
        .map(|r| &r.part)
        .chain([&column])
        .collect();
    let inputs = DetailInputs {
        t,
        place: &w.place,
        map: &map,
        fixed: &fixed,
        stops: &[],
        coplanar: coplanar_values(),
        gate: None,
    };
    let with = garden_fit(&inputs).unwrap();
    assert_eq!(
        shrub_of(&with, tag),
        shrub,
        "the shrub is unmoved round the column's foot"
    );
}

/// Catches a shrub's foot left unseated in the check: on GUST, the first azalea shrub's element, whose shrub stands on
/// its step beside its tree's soil ring (their feet in the step's plane, as `towers.coplanar` reads round parts),
/// counts a shared plane with no seats and passes `towers.coplanar` standing on the package's floors
/// (`garden_fit::seats`).
#[test]
fn a_shrub_beside_its_soil_ring_passes_the_check_on_its_floor() {
    let which = StudyTower::Gust;
    let w = world(which, false);
    let azalea = lower_finish(Mat::Azalea, which.tower_key());
    let (id, rows) = w
        .fit
        .rows
        .iter()
        .find(|(_, rows)| rows.iter().any(|r| r.part.finish == azalea))
        .unwrap();
    let parts: Vec<PartRow> = rows.iter().map(|r| r.part.clone()).collect();
    let rows = [(*id, &parts[..])];
    let looks = Looks::load(&support::repo(), kit()).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = Values::load(kit()).unwrap().coplanar_tol;
    let failed = |seats: &BTreeMap<ElementId, Vec<Seat>>| {
        let out = coplanar_seated(&rows, tol, &look, COUNT_TEXTURED_SAME_FINISH, seats).unwrap();
        out.iter().any(|o| !o.passed)
    };
    let seats = fit_seats(tower(which), &w.place).unwrap();
    assert!(seats.contains_key(id), "the shrub's element stands on the floors");
    assert!(
        failed(&BTreeMap::new()),
        "the shrub's foot shares the step's plane with its soil ring's"
    );
    assert!(!failed(&seats), "on the floors, the check passes");
}

/// Every detail row is in a `garden_fit` element no other package writes; Seats collide; lights hang on rows.
fn check_elements(w: &World) {
    for (id, rows) in &w.fit.rows {
        assert_eq!(id.kind(), Some(ElementKind::GardenFit), "{id}");
        // A park element holds only the park's detail, and no other element any of it.
        let seoul_facades::names::ElementPart::Element { b, .. } = id.part else {
            panic!("{id} is no element");
        };
        let park = rows.iter().filter(|r| r.part.tag.builder == Builder::Park).count();
        assert_eq!(park, if b >= PARK_BLOCK { rows.len() } else { 0 }, "{id}");
        // The one lowered row in a package's element: the tea table, in its cushions' (the tea-table override).
        let made = w.made.rows.get(id).map_or(&[][..], Vec::as_slice);
        let table = Frame::of(tower(w.tower)).map(|f| f.block.tag);
        assert!(
            made.len() <= 1 && made.iter().all(|r| Some(r.part.tag) == table),
            "{id}"
        );
        assert!(rows.iter().all(|r| !r.flags.seat || r.flags.collide));
    }
    for (id, lights) in &w.fit.lights {
        let rows = &w.fit.rows[id];
        for l in lights {
            assert!(l.part < rows.len());
            assert!((rows[l.part].part.centre - l.at).length() < CLOSE);
        }
    }
}

#[test]
fn the_rows_are_in_the_packages_own_elements() {
    check_elements(gate());
}

/// A point's radius in a blob's ellipsoid (1 on its surface).
fn radius(p: Vec3, centre: Vec3, semi: Vec3) -> f64 {
    let d = p - centre;
    ((d.x / semi.x).powi(2) + (d.y / semi.y).powi(2) + (d.z / semi.z).powi(2)).sqrt()
}

#[test]
fn the_extra_pieces_stay_within_their_blobs_margins() {
    let (mut rocks, mut trees) = (0, 0);
    for which in [StudyTower::Gate, StudyTower::Gust, StudyTower::Needle] {
        for plant in plants(tower(which)).unwrap() {
            for mass in &plant.masses {
                match plant.kind {
                    PlantKind::Rock => {
                        rocks += 1;
                        for p in rock_extras(mass) {
                            for k in 0..8 {
                                let sign = |bit: usize| if k >> bit & 1 == 0 { -0.5 } else { 0.5 };
                                let corner = p.centre
                                    + p.axes[0] * (sign(0) * p.size[0])
                                    + p.axes[1] * (sign(1) * p.size[1])
                                    + p.axes[2] * (sign(2) * p.size[2]);
                                let r = radius(corner, mass.centre, mass.semi);
                                assert!(r <= 1.0 + margin(PlantKind::Rock) + CLOSE, "a rock piece reaches {r}");
                            }
                        }
                    }
                    PlantKind::Tree => {
                        trees += 1;
                        let extras = tree_extras(mass).unwrap();
                        assert_eq!(extras.len(), 4);
                        for p in extras.iter().filter(|p| p.shape == seoul_core::rows::Shape::Ball) {
                            // A Ball inside the ellipsoid: every point of it, sampled over its surface.
                            let r = p.size[0] / 2.0;
                            for i in 0..=12 {
                                for j in 0..24 {
                                    let (lat, lon) = (
                                        (f64::from(i) / 12.0 - 0.5) * std::f64::consts::PI,
                                        f64::from(j) / 24.0 * std::f64::consts::TAU,
                                    );
                                    let d = Vec3::new(lat.cos() * lon.cos(), lat.sin(), lat.cos() * lon.sin());
                                    let at = radius(p.centre + d * r, mass.centre, mass.semi);
                                    assert!(at <= 1.0 + margin(PlantKind::Tree) + CLOSE, "a spur reaches {at}");
                                }
                            }
                        }
                    }
                    _ => {}
                }
            }
        }
    }
    println!("checked {rocks} rocks and {trees} trees");
    assert!(rocks > 0 && trees > 0);
}

#[test]
fn the_detail_shares_no_plane_across_looks() {
    let w = gate();
    let repo = support::repo();
    let looks = Looks::load(&repo, kit()).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let tol = Values::load(kit()).unwrap().coplanar_tol;
    let mut parts: BTreeMap<ElementId, Vec<PartRow>> = BTreeMap::new();
    for (id, rows) in w.made.rows.iter().chain(&w.fit.rows) {
        if matches!(
            id.kind(),
            Some(ElementKind::Park | ElementKind::Garden | ElementKind::GardenFit | ElementKind::Terrace)
        ) {
            parts.insert(*id, rows.iter().map(|r| r.part.clone()).collect());
        }
    }
    let rows: Vec<(ElementId, &[PartRow])> = parts.iter().map(|(id, rows)| (*id, &rows[..])).collect();
    let out = coplanar(&rows, tol, &look, COUNT_TEXTURED_SAME_FINISH).unwrap();
    let failed: Vec<_> = out.iter().filter(|o| !o.passed).collect();
    assert!(failed.is_empty(), "{failed:#?}");
}

/// The ledge's grid with the detail on it, and the park's boxes.
struct Site {
    grid: Grid,
    boxes: Vec<ParkBox>,
}

/// Whether `solid` is what the Seat `seat` sits on or is (a bench's board, the seating wall, a stool, a cushion, the
/// Seat itself): it holds the Seat's centre and its top meets the Seat, which may sit a layer's step below it
/// ([`layer_step_most`]). The clearance standard reads a seat as a target, never as an obstacle (README section 4).
fn holds(solid: &Solid, seat: &Solid) -> bool {
    let (lo, hi) = seat.bounds();
    solid.covers((lo[0] + hi[0]) / 2.0, (lo[1] + hi[1]) / 2.0)
        && solid.y[1] >= seat.y[0] - CLOSE
        && solid.y[1] <= seat.y[1] + layer_step_most()
}

/// The ledge's grid with the detail on it, what each of `seats` sits on left out of what blocks ([`holds`]).
fn site_grid(w: &World, seats: &[Solid]) -> Site {
    let t = tower(StudyTower::Gate);
    let boxes = park_boxes(t);
    let park = w.park.as_ref().unwrap();
    let riser = riser();
    let ledge: Vec<Solid> = t
        .prims
        .iter()
        .filter_map(|p| match p {
            Prim::Prism {
                mat: Mat::Soffit,
                pb,
                y0,
                y1,
                ..
            } if (y1 - PY).abs() < CLOSE => Some(Solid {
                foot: Foot::Poly(pb.clone()),
                y: [*y0, *y1],
            }),
            _ => None,
        })
        .collect();
    assert_eq!(ledge.len(), 1, "one slab under the park");
    let (lo, hi) = ledge[0].bounds();
    let (nx, nz) = (((hi[0] - lo[0]) / G) as usize + 1, ((hi[1] - lo[1]) / G) as usize + 1);
    let mut grid = Grid {
        x0: lo[0],
        z0: lo[1],
        nx,
        nz,
        level: vec![None; nx * nz],
        walk: vec![false; nx * nz],
        blocked: vec![false; nx * nz],
    };
    let planted = [site::BEDS, site::BODIES, site::POOL_BED, site::WATER];
    let garden = &park.out.rows[&seoul_facades::game::park::garden(&w.place)];
    let mut floors: Vec<(Solid, bool)> = vec![(ledge.into_iter().next().unwrap(), true)];
    for b in &boxes {
        if WALK_SITES.contains(&b.site()) || planted.contains(&b.site()) {
            floors.push((of_box(b), WALK_SITES.contains(&b.site())));
        }
    }
    floors.extend(
        garden
            .iter()
            .filter(|r| r.part.tag.site == site::STAIRS)
            .map(|r| (of_row(r), true)),
    );
    // The detail's floors: what a player stands on over a walk surface (the copings on the rims, the nosings).
    let fit_rows: Vec<&GameRow> = w.fit.rows.values().flatten().collect();
    let stood_on = [site::RIMS_ALONG_X, site::RIMS_ALONG_Y, site::STAIRS];
    let on_walk = |r: &GameRow| stood_on.contains(&r.part.tag.site) && r.part.tag.builder == Builder::Park;
    floors.extend(
        fit_rows
            .iter()
            .filter(|r| r.flags.collide && !r.flags.seat && on_walk(r))
            .map(|r| (of_row(r), true)),
    );
    for (s, walk) in &floors {
        for k in grid.points(s) {
            if grid.level[k].is_none_or(|l| s.y[1] > l + CLOSE) {
                grid.level[k] = Some(s.y[1]);
                grid.walk[k] = *walk;
            }
        }
    }
    let mut solids: Vec<Solid> = boxes
        .iter()
        .filter(|b| {
            let s = b.site();
            !WALK_SITES.contains(&s)
                && !planted.contains(&s)
                && s != site::CORE_GLASS
                && !park.replaced.contains(&b.tag)
        })
        .map(of_box)
        .filter(|s| !seats.iter().any(|seat| holds(s, seat)))
        .collect();
    for p in &t.prims {
        if let Prim::Prism { pb, y0, y1, tag, .. } = p
            && tag.builder != Builder::Park
            && *y1 > PY + CLOSE
        {
            solids.push(Solid {
                foot: Foot::Poly(pb.clone()),
                y: [*y0, *y1],
            });
        }
    }
    let lobby = &park.out.rows[&lobby_element(&w.place)];
    solids.extend(lobby.iter().filter(|r| r.flags.collide).map(of_row));
    solids.extend(garden.iter().filter(|r| r.part.tag.site == site::GUARDS).map(of_row));
    // The detail's obstacles: every colliding row that is no floor, Seats included (the wall, the rails, kerbs).
    // Each grown by half a grid step: a rail is thinner than the step and would fall between its points.
    solids.extend(
        fit_rows
            .iter()
            .filter(|r| r.flags.collide && r.part.tag.builder == Builder::Park && !(on_walk(r) && !r.flags.seat))
            .filter(|r| !seats.iter().any(|seat| holds(&of_row(r), seat)))
            .map(|r| {
                let s = of_row(r);
                let (lo, hi) = s.bounds();
                Solid {
                    foot: Foot::Rect([lo[0] - G / 2.0, lo[1] - G / 2.0], [hi[0] + G / 2.0, hi[1] + G / 2.0]),
                    y: s.y,
                }
            }),
    );
    for s in &solids {
        for k in grid.points(s) {
            if let Some(l) = grid.level[k]
                && s.y[0] < l + riser - CLOSE
                && s.y[1] > l + riser + CLOSE
            {
                grid.blocked[k] = true;
            }
        }
    }
    Site { grid, boxes }
}

/// The flood from the lobby's hall over walk points a grid step and at most a riser apart, then on from the plinth
/// (the stepping stones' chain is `tests/game_garden_rebuilt.rs`'s).
fn reached(w: &World, s: &Site) -> Vec<bool> {
    let g = &s.grid;
    let ok = |k: usize| g.walk[k] && !g.blocked[k];
    let stop = w.park.as_ref().unwrap().stop.as_ref().unwrap();
    let start = g.index([stop.teleport.x, -stop.teleport.y]).unwrap();
    assert!(ok(start), "the lobby's hall is no walk");
    let mut seen = vec![false; g.level.len()];
    let mut queue = VecDeque::from([start]);
    seen[start] = true;
    let mut jumped = false;
    loop {
        while let Some(k) = queue.pop_front() {
            for n in g.neighbours(k).flatten() {
                let step = (g.level[n].unwrap_or(f64::INFINITY) - g.level[k].unwrap_or(0.0)).abs();
                if !seen[n] && ok(n) && step <= riser() + CLOSE {
                    seen[n] = true;
                    queue.push_back(n);
                }
            }
        }
        if jumped {
            break;
        }
        jumped = true;
        let plinth = s.boxes.iter().find(|b| b.site() == site::PLINTH).unwrap();
        for k in g.points(&of_box(plinth)) {
            if !seen[k] && ok(k) {
                seen[k] = true;
                queue.push_back(k);
            }
        }
    }
    seen
}

#[test]
fn the_walks_and_every_seat_are_still_reached() {
    let w = gate();
    let s = site_grid(w, &[]);
    let seen = reached(w, &s);
    let g = &s.grid;
    let any_in = |b: &ParkBox| g.points(&of_box(b)).into_iter().any(|k| seen[k]);
    for b in s
        .boxes
        .iter()
        .filter(|b| b.site() == site::BENCHES && b.mat == Mat::Oak)
    {
        let c = b.centre();
        let front = if b.hi[0] - b.lo[0] >= b.hi[2] - b.lo[2] {
            [c[0], b.hi[2] + G]
        } else {
            [b.hi[0] + G, c[2]]
        };
        assert!(
            seen[g.index(front).unwrap()],
            "bench {:?}'s front is not reached",
            b.tag
        );
    }
    let pick = |st: u32| s.boxes.iter().find(|b| b.site() == st).unwrap();
    // The jeongja through its entry: a point inside the rails (a stud inside the posts' lines) is reached, which the
    // floor's strip outside the rails doesn't give, and the rails block points of the floor's grid.
    let frame = Frame::of(tower(StudyTower::Gate)).unwrap();
    let post =
        |pick: fn(f64, f64) -> f64, k: usize, start: f64| frame.posts.iter().map(|p| p.centre()[k]).fold(start, pick);
    let inside = Solid {
        foot: Foot::Rect(
            [
                post(f64::min, 0, f64::INFINITY) + 1.0,
                post(f64::min, 2, f64::INFINITY) + 1.0,
            ],
            [
                post(f64::max, 0, f64::NEG_INFINITY) - 1.0,
                post(f64::max, 2, f64::NEG_INFINITY) - 1.0,
            ],
        ),
        y: [frame.floor.lo[1], frame.floor.top()],
    };
    assert!(
        g.points(&inside).into_iter().any(|k| seen[k]),
        "the jeongja's floor inside its rails is not reached through its entry"
    );
    let railed = g
        .points(&of_box(&frame.floor))
        .into_iter()
        .filter(|&k| g.blocked[k])
        .count();
    assert!(railed > 0, "the rails stand on the floor's grid");
    println!("jeongja: {railed} floor points under its rails and cushions");
    assert!(any_in(pick(site::DECK)), "the deck is not reached");
    // The park's new Seats: a reached point within three grid steps of a Seat's edge (in front of the wall's, beside
    // a cushion, past the half step its own solid is grown by).
    let mut seats = 0;
    for r in w
        .fit
        .rows
        .values()
        .flatten()
        .filter(|r| r.flags.seat && r.part.tag.builder == Builder::Park)
    {
        seats += 1;
        let solid = of_row(r);
        let (lo, hi) = solid.bounds();
        let grow = 3.0 * G;
        let near = Solid {
            foot: Foot::Rect([lo[0] - grow, lo[1] - grow], [hi[0] + grow, hi[1] + grow]),
            y: solid.y,
        };
        let beside = g
            .points(&near)
            .into_iter()
            .any(|k| seen[k] && g.level[k].is_some_and(|l| (l - solid.y[1]).abs() <= 2.0 * riser() + CLOSE));
        assert!(beside, "no reached walk beside the Seat at {:?}", r.part.centre);
    }
    println!(
        "reached {} of {} points; {seats} park Seats each beside a reached walk",
        seen.iter().filter(|&&r| r).count(),
        seen.len()
    );
    assert!(seats > 4);
}

/// The distance across the ground between two rectangles (x, z).
fn apart(a: ([f64; 2], [f64; 2]), b: ([f64; 2], [f64; 2])) -> f64 {
    (0..2)
        .map(|k| (a.0[k] - b.1[k]).max(b.0[k] - a.1[k]).max(0.0))
        .map(|d| d * d)
        .sum::<f64>()
        .sqrt()
}

#[test]
fn the_seating_wall_stands_clear() {
    let t = tower(StudyTower::Gate);
    let boxes = park_boxes(t);
    let wall = SeatingWall::of(&boxes).unwrap();
    let rect = ([wall.lo[0], wall.lo[2]], [wall.hi[0], wall.hi[2]]);
    let foot = |b: &ParkBox| ([b.lo[0], b.lo[2]], [b.hi[0], b.hi[2]]);
    let len = wall.hi[wall.run] - wall.lo[wall.run];
    assert!((len - WALL_LEN).abs() < CLOSE && len <= WALL_MOST);
    // Its top is the benches' seat top.
    let bench = boxes
        .iter()
        .find(|b| b.site() == site::BENCHES && b.mat == Mat::Oak && b.lo[1] < wall.hi[1])
        .unwrap();
    assert!(
        boxes
            .iter()
            .filter(|b| b.site() == site::BENCHES && b.mat == Mat::Oak)
            .any(|b| (b.top() - wall.hi[1]).abs() < CLOSE)
    );
    assert!(bench.top() >= wall.hi[1] - CLOSE);
    // On its lawn, off every path slab and the deck: the walk keeps its full width.
    assert!(foot(&wall.bed).0[0] <= rect.0[0] + CLOSE && foot(&wall.bed).1[0] >= rect.1[0] - CLOSE);
    for b in boxes.iter().filter(|b| WALK_SITES.contains(&b.site())) {
        let (lo, hi) = foot(b);
        let overlap = (0..2).all(|k| rect.0[k] < hi[k] - CLOSE && lo[k] < rect.1[k] - CLOSE);
        assert!(!overlap, "the wall stands on the walk {:?}", b.tag);
    }
    // At least 6 from the core, the guards and every stone terrace, and from the legs and every other piece of the
    // tower that stands over the ledge.
    let mut nearest = f64::INFINITY;
    for b in boxes
        .iter()
        .filter(|b| [site::CORE, site::GUARDS, site::BODIES].contains(&b.site()))
    {
        nearest = nearest.min(apart(rect, foot(b)));
    }
    for p in &t.prims {
        if let Prim::Prism { pb, y0, y1, tag, .. } = p
            && tag.builder != Builder::Park
            && *y1 > PY + CLOSE
            && *y0 < wall.hi[1]
        {
            let s = Solid {
                foot: Foot::Poly(pb.clone()),
                y: [*y0, *y1],
            };
            // No point of the wall grown by the clearance lies in the piece.
            let mut x = rect.0[0] - CLEAR;
            while x <= rect.1[0] + CLEAR {
                let mut z = rect.0[1] - CLEAR;
                while z <= rect.1[1] + CLEAR {
                    assert!(!s.covers(x, z), "the wall is within {CLEAR} of {:?}", tag);
                    z += G;
                }
                x += G;
            }
        }
    }
    assert!(
        nearest >= CLEAR,
        "the wall is {nearest} from a wall, the core or a guard"
    );
    // Clear of every plant and of every other park piece that isn't ground.
    for (_, blobs) in t.blobs.iter() {
        for b in blobs.iter().filter(|b| b.tag.builder == Builder::Park) {
            let [x, _, z, sx, _, sz] = b.piece;
            let d = apart(rect, ([x - sx, z - sz], [x + sx, z + sz]));
            assert!(d > 0.0, "the wall stands in the plant {:?}", b.tag);
        }
    }
    let ground = [site::BEDS, site::POOL_BED];
    for b in boxes.iter().filter(|b| !ground.contains(&b.site())) {
        assert!(
            apart(rect, foot(b)) > 0.0 || b.top() <= wall.lo[1] + CLOSE,
            "the wall stands in {:?}",
            b.tag
        );
    }
    println!(
        "seating wall (study frame x, y, z): {:?} to {:?}; nearest wall, core or guard {nearest:.2}",
        wall.lo, wall.hi
    );
}

#[test]
fn the_stone_facing_stands_in_front_of_the_lawns_and_enters_nothing() {
    let w = gate();
    let boxes = park_boxes(tower(StudyTower::Gate));
    let rock = lower_finish(Mat::Rock, StudyTower::Gate.tower_key());
    let facings: Vec<&GameRow> = w
        .fit
        .rows
        .values()
        .flatten()
        .filter(|r| r.part.tag.builder == Builder::Park && r.part.tag.site == site::BEDS && r.part.finish == rock)
        .collect();
    assert!(!facings.is_empty());
    let solid = [
        site::PAVING,
        site::STAIRS,
        site::STONES,
        site::DECK,
        site::BODIES,
        site::LANDING,
        site::PLINTH,
    ];
    // What a facing never stands over, at any height: a stair and a stepping stone.
    let never = [site::STAIRS, site::STONES];
    for r in &facings {
        let bed = boxes.iter().find(|b| b.tag == r.part.tag).unwrap();
        let s = of_row(r);
        let (lo, hi) = s.bounds();
        assert!((s.y[1] - bed.top()).abs() < STEPPED, "a facing ends at its lawn's top");
        // In front of one of the lawn's sides, a facing thick (less a step back).
        let thin = (hi[0] - lo[0]).min(hi[1] - lo[1]);
        assert!((FACING_T - STEPPED..=FACING_T + CLOSE).contains(&thin), "{thin}");
        let outside = lo[0] >= bed.hi[0] - CLOSE
            || hi[0] <= bed.lo[0] + CLOSE
            || lo[1] >= bed.hi[2] - CLOSE
            || hi[1] <= bed.lo[2] + CLOSE;
        assert!(outside, "a facing stands in its lawn");
        for b in boxes.iter().filter(|b| solid.contains(&b.site())) {
            let deep = (hi[0].min(b.hi[0]) - lo[0].max(b.lo[0]))
                .min(hi[1].min(b.hi[2]) - lo[1].max(b.lo[2]))
                .min(s.y[1].min(b.top()) - s.y[0].max(b.lo[1]));
            assert!(deep <= STEPPED, "a facing enters {:?} by {deep}", b.tag);
        }
        for b in boxes.iter().filter(|b| never.contains(&b.site())) {
            let over = (hi[0].min(b.hi[0]) - lo[0].max(b.lo[0])).min(hi[1].min(b.hi[2]) - lo[1].max(b.lo[2]));
            assert!(over <= STEPPED, "a facing stands over {:?}", b.tag);
        }
        // Nor in a kerb: the package's kerbs stop short of it.
        for kerb in w
            .fit
            .rows
            .values()
            .flatten()
            .filter(|k| k.flags.collide && !k.flags.seat && k.part.tag.site == site::BEDS && k.part.finish != rock)
        {
            let ks = of_row(kerb);
            let (klo, khi) = ks.bounds();
            let deep = (hi[0].min(khi[0]) - lo[0].max(klo[0]))
                .min(hi[1].min(khi[1]) - lo[1].max(klo[1]))
                .min(s.y[1].min(ks.y[1]) - s.y[0].max(ks.y[0]));
            assert!(deep <= STEPPED, "a facing enters a kerb by {deep}");
        }
    }
    let g1 = item(w, "G1")[0].parts;
    println!(
        "stone facing: {} facings {FACING_T} thick, {} course joints at {COURSE_H} a course",
        facings.len(),
        g1 - facings.len()
    );
}

/// The terraces' Seats sit on the study's stools and benches, which stand as drawn: each Seat's centre is within its
/// host's box across the ground and its top is the host's, so its reach is the study furniture's.
#[test]
fn the_terraces_seats_sit_on_their_drawn_stools_and_benches() {
    let w = gate();
    let boxes = seoul_facades::lower::boxes::study_boxes(tower(StudyTower::Gate));
    let mut seats = 0;
    for r in w
        .fit
        .rows
        .values()
        .flatten()
        .filter(|r| r.flags.seat && r.part.tag.builder == Builder::Gate)
    {
        seats += 1;
        let host = boxes.iter().find(|b| b.tag == r.part.tag).unwrap();
        let col = |k: usize| Vec3::new(host.m[4 * k], host.m[4 * k + 1], host.m[4 * k + 2]);
        // Plan (x, y, z) is study (x, -z, y).
        let c = Vec3::new(r.part.centre.x, r.part.centre.z, -r.part.centre.y);
        let d = c - Vec3::new(host.m[12], host.m[13], host.m[14]);
        for k in [0, 2] {
            let axis = col(k);
            let along = d.dot(axis) / axis.length();
            assert!(
                along.abs() <= axis.length() / 2.0 + CLOSE,
                "a Seat off its host by {along}"
            );
        }
        let top = host.m[13] + col(1).length() / 2.0;
        assert!(
            (c.y + r.part.size.z / 2.0 - top).abs() < layer_step_most(),
            "a Seat's top is its host's, less its layer's step"
        );
    }
    println!("terrace Seats on their drawn stools and benches: {seats}");
    assert_eq!(seats, TERRACES * item(w, "terrace")[0].seats);
}

/// A Seat's front: the middle of its edge on the side its sitter faces (its row's `v`), in plan.
fn seat_front(r: &PartRow) -> Vec3 {
    let [yaw, pitch, roll] = r.angles;
    let v = GeomFrame::from_row(r.centre, RowAngles { yaw, pitch, roll }).axes()[1];
    r.centre + v * (r.size.y / 2.0)
}

/// How near a Seat's front a point reached at `width` must come: within half the width and a grid step on each axis,
/// the Sky Garden's rule for a bench (`skygarden_plan.py`'s `check_walk`).
fn seat_near(width: f64) -> f64 {
    width / 2.0 + GRID
}

/// Whether any `seen` point of `g` lies within `near` of `p` on each axis.
fn reached_near(g: &CheckGrid, seen: &[bool], p: Vec2, near: f64) -> bool {
    (0..g.ny).any(|j| {
        (0..g.nx).any(|i| {
            let q = g.point(i, j);
            seen[g.idx(i, j)] && (q.x - p.x).abs() <= near && (q.y - p.y).abs() <= near
        })
    })
}

/// The park's flood at the aisle width (README section 4, `Plan.CLEAR_AISLE`) on the ledge's grid (`site_grid`, what
/// the Seats sit on left out), the crate's walk check's rule (`checks::walks::flood`): a walk point is clear where no
/// blocked or unwalked point is nearer than half the width plus a step (`checks::grid::distance2`); from the lobby's
/// hall, then on from the plinth (the stepping stones' chain, as [`reached`]).
fn reached_at(w: &World, s: &Site, width: f64) -> (CheckGrid, Vec<bool>) {
    let g = &s.grid;
    let cg = CheckGrid {
        x0: g.x0,
        y0: g.z0,
        nx: g.nx,
        ny: g.nz,
    };
    let blocked: Vec<bool> = (0..g.level.len()).map(|k| !g.walk[k] || g.blocked[k]).collect();
    let d2 = distance2(&cg, &blocked);
    let need = width / 2.0;
    let ok = |k: usize| !blocked[k] && d2[k].sqrt() * GRID >= need + GRID - REACH_SLACK;
    let stop = w.park.as_ref().unwrap().stop.as_ref().unwrap();
    let start = [stop.teleport.x, -stop.teleport.y];
    let mut seen = vec![false; g.level.len()];
    let mut queue: VecDeque<usize> = VecDeque::new();
    let seed = |pick: &dyn Fn(usize) -> bool, seen: &mut Vec<bool>, queue: &mut VecDeque<usize>| {
        for (k, done) in seen.iter_mut().enumerate() {
            if !*done && ok(k) && pick(k) {
                *done = true;
                queue.push_back(k);
            }
        }
    };
    let near_start = |k: usize| {
        let [x, z] = g.at(k % g.nx, k / g.nx);
        (x - start[0]).hypot(z - start[1]) <= need + START_REACH
    };
    seed(&near_start, &mut seen, &mut queue);
    let plinth = of_box(s.boxes.iter().find(|b| b.site() == site::PLINTH).unwrap());
    for round in 0..2 {
        while let Some(k) = queue.pop_front() {
            for n in g.neighbours(k).flatten() {
                let step = (g.level[n].unwrap_or(f64::INFINITY) - g.level[k].unwrap_or(0.0)).abs();
                if !seen[n] && ok(n) && step <= riser() + CLOSE {
                    seen[n] = true;
                    queue.push_back(n);
                }
            }
        }
        if round == 0 {
            let on_plinth = |k: usize| {
                let [x, z] = g.at(k % g.nx, k / g.nx);
                plinth.covers(x, z)
            };
            seed(&on_plinth, &mut seen, &mut queue);
        }
    }
    (cg, seen)
}

/// Every Seat of the park reached at the aisle width: the point reached comes within half the width and a step of the
/// Seat's front ([`seat_near`]), with what the Seats sit on left out of what blocks.
#[test]
fn every_park_seat_is_reached_at_the_aisle_width() {
    let w = gate();
    let width = support::clear_aisle();
    let seats: Vec<&GameRow> = w
        .made
        .rows
        .values()
        .flatten()
        .chain(w.fit.rows.values().flatten())
        .filter(|r| r.flags.seat && r.part.tag.builder == Builder::Park)
        .collect();
    let solids: Vec<Solid> = seats.iter().map(|r| of_row(r)).collect();
    let s = site_grid(w, &solids);
    let (g, seen) = reached_at(w, &s, width);
    let missed: Vec<Vec3> = seats
        .iter()
        .map(|r| seat_front(&r.part))
        .filter(|f| !reached_near(&g, &seen, Vec2::new(f.x, -f.y), seat_near(width)))
        .collect();
    println!(
        "park Seats reached at {width}: {} of {}",
        seats.len() - missed.len(),
        seats.len()
    );
    assert!(missed.is_empty(), "park Seats not reached at {width}: {missed:?}");
}

/// A row's plan footprint: its corners' convex hull, counter-clockwise.
fn footprint(r: &PartRow) -> Vec<Vec2> {
    let [yaw, pitch, roll] = r.angles;
    let axes = GeomFrame::from_row(r.centre, RowAngles { yaw, pitch, roll }).axes();
    let size = [r.size.x, r.size.y, r.size.z];
    let mut pts: Vec<Vec2> = (0..8)
        .map(|i: usize| {
            let p = (0..3).fold(r.centre, |p, k| {
                let side = if i >> k & 1 == 1 { 0.5 } else { -0.5 };
                p + axes[k] * (side * size[k])
            });
            Vec2::new(p.x, p.y)
        })
        .collect();
    pts.sort_by(|a, b| a.x.total_cmp(&b.x).then(a.y.total_cmp(&b.y)));
    pts.dedup_by(|a, b| (a.x - b.x).abs() < CLOSE && (a.y - b.y).abs() < CLOSE);
    let cross = |o: Vec2, a: Vec2, b: Vec2| (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);
    let mut hull: Vec<Vec2> = Vec::new();
    for pass in [false, true] {
        let start = hull.len();
        let order: Vec<Vec2> = if pass {
            pts.iter().rev().copied().collect()
        } else {
            pts.clone()
        };
        for p in order {
            while hull.len() >= start + 2 && cross(hull[hull.len() - 2], hull[hull.len() - 1], p) <= 0.0 {
                hull.pop();
            }
            hull.push(p);
        }
        hull.pop();
    }
    hull
}

/// A row's heights in plan.
fn heights(r: &PartRow) -> [f64; 2] {
    let [yaw, pitch, roll] = r.angles;
    let axes = GeomFrame::from_row(r.centre, RowAngles { yaw, pitch, roll }).axes();
    let reach = axes[0].z.abs() * r.size.x / 2.0 + axes[1].z.abs() * r.size.y / 2.0 + axes[2].z.abs() * r.size.z / 2.0;
    [r.centre.z - reach, r.centre.z + reach]
}

/// Every terrace's Seats reached at the aisle width by the crate's walk check (`checks::walks::flood`) over the
/// terrace's deck, from the deck's middle: each terrace is its deck, a walk at the aisle width; what stands on it from
/// below a riser up to over a riser blocks, but what a Seat sits on; each Seat's front is reached as a park Seat's.
#[test]
fn every_terrace_seat_is_reached_at_the_aisle_width() {
    let w = gate();
    let width = support::clear_aisle();
    let rows: Vec<&GameRow> = w
        .made
        .rows
        .values()
        .flatten()
        .chain(w.fit.rows.values().flatten())
        .collect();
    let seats: Vec<&GameRow> = rows
        .iter()
        .copied()
        .filter(|r| r.flags.seat && r.part.tag.builder == Builder::Gate)
        .collect();
    let seat_solids: Vec<Solid> = seats.iter().map(|r| of_row(r)).collect();
    // The decks as the lowering made them (the detail's joints carry a deck's piece too).
    let decks: Vec<&GameRow> = w
        .made
        .rows
        .values()
        .flatten()
        .filter(|r| r.part.tag.builder == Builder::Gate && r.part.tag.site == gate_site::DECK)
        .collect();
    // A Seat is on the highest deck under it.
    let deck_of = |p: Vec3| {
        decks
            .iter()
            .enumerate()
            .filter(|(_, d)| inside(&footprint(&d.part), Vec2::new(p.x, p.y)) && heights(&d.part)[1] < p.z)
            .max_by(|a, b| heights(&a.1.part)[1].total_cmp(&heights(&b.1.part)[1]))
            .map(|(i, _)| i)
    };
    let mut reached = 0;
    let mut missed = Vec::new();
    for (n, deck) in decks.iter().enumerate() {
        let outline = footprint(&deck.part);
        let top = heights(&deck.part)[1];
        let mine: Vec<&GameRow> = seats
            .iter()
            .copied()
            .filter(|r| deck_of(r.part.centre) == Some(n))
            .collect();
        let span = |pts: &[Vec2]| {
            pts.iter().fold(
                [f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY],
                |[x0, x1, y0, y1], p| [x0.min(p.x), x1.max(p.x), y0.min(p.y), y1.max(p.y)],
            )
        };
        let on = span(&outline);
        let obstacles: Vec<Vec<Vec2>> = rows
            .iter()
            .filter(|r| r.flags.collide && !r.flags.seat)
            .filter(|r| {
                let [lo, hi] = heights(&r.part);
                lo < top + riser() && hi > top + riser()
            })
            .filter(|r| !seat_solids.iter().any(|seat| holds(&of_row(r), seat)))
            .map(|r| footprint(&r.part))
            .filter(|f| {
                let s = span(f);
                s[0] < on[1] && s[1] > on[0] && s[2] < on[3] && s[3] > on[2]
            })
            .collect();
        let centre = outline
            .iter()
            .fold(Vec2::new(0.0, 0.0), |a, p| Vec2::new(a.x + p.x, a.y + p.y));
        let area = Area {
            walks: vec![Walk {
                name: String::from("deck"),
                outline: outline.clone(),
                level: Level::Flat(top),
                width,
            }],
            surfaces: Vec::new(),
            obstacles,
            start: Vec2::new(centre.x / outline.len() as f64, centre.y / outline.len() as f64),
            targets: Vec::new(),
        };
        let (wg, seen) = flood(&area, riser()).unwrap();
        for r in &mine {
            let f = seat_front(&r.part);
            if reached_near(&wg.grid, &seen, Vec2::new(f.x, f.y), seat_near(width)) {
                reached += 1;
            } else {
                missed.push((n, r.part.centre, r.part.size, f));
            }
        }
    }
    println!(
        "terrace Seats reached at {width}: {reached} on {} terraces",
        decks.len()
    );
    assert!(
        missed.is_empty(),
        "terrace Seats not reached at {width} (deck, centre, size, front): {missed:#?}"
    );
    assert_eq!(reached, seats.len());
}

/// At each corner of a raised lawn where its stone facing ends, the facing closes the corner: the square the two
/// sides' facings meet in is a facing's, a ground piece's as high as the lawn, or a stair's (which a facing never
/// stands over: a flight's block or the park's treads on it), so no lawn shows at the corner.
#[test]
fn the_stone_facing_closes_each_lawns_corners() {
    let w = gate();
    let boxes = park_boxes(tower(StudyTower::Gate));
    let rock = lower_finish(Mat::Rock, StudyTower::Gate.tower_key());
    let facings: Vec<(PieceTag, Solid)> = w
        .fit
        .rows
        .values()
        .flatten()
        .filter(|r| r.part.tag.builder == Builder::Park && r.part.tag.site == site::BEDS && r.part.finish == rock)
        .map(|r| (r.part.tag, of_row(r)))
        .collect();
    let stairs: Vec<Solid> = w
        .made
        .rows
        .values()
        .flatten()
        .filter(|r| r.part.tag.builder == Builder::Park && r.part.tag.site == site::STAIRS)
        .map(of_row)
        .chain(boxes.iter().filter(|b| b.site() == site::STAIRS).map(of_box))
        .collect();
    let mut corners = 0;
    for bed in boxes.iter().filter(|b| b.site() == site::BEDS) {
        let mine: Vec<&Solid> = facings.iter().filter(|(t, _)| *t == bed.tag).map(|(_, s)| s).collect();
        for (cx, sx) in [(bed.lo[0], -1.0), (bed.hi[0], 1.0)] {
            for (cz, sz) in [(bed.lo[2], -1.0), (bed.hi[2], 1.0)] {
                // A facing of this lawn ends at the corner: it reaches the corner's square on one of its two sides.
                let (px, pz) = (cx + sx * FACING_T / 2.0, cz + sz * FACING_T / 2.0);
                let ends = mine
                    .iter()
                    .any(|f| f.covers(px, cz - sz * CLOSE) || f.covers(cx - sx * CLOSE, pz));
                if !ends {
                    continue;
                }
                corners += 1;
                let faced = facings.iter().any(|(_, f)| f.covers(px, pz));
                let stood = boxes.iter().any(|b| {
                    b.tag != bed.tag
                        && GROUND_SITES.contains(&b.site())
                        && of_box(b).covers(px, pz)
                        && b.top() >= bed.top() - STEPPED
                });
                let stair = stairs.iter().any(|s| s.covers(px, pz));
                assert!(
                    faced || stood || stair,
                    "lawn {:?}'s corner at ({cx}, {cz}) is open",
                    bed.tag
                );
            }
        }
    }
    println!("stone facing: {corners} faced corners, each closed");
    assert!(corners > 0);
}

#[test]
fn the_sky_cars_gate_takes_out_the_one_guard_post_in_it() {
    let gap = park_gate(Switch::On).unwrap().unwrap();
    let gated = world_gated(StudyTower::Gate, false, Some(gap));
    let rows = |w: &World| -> Vec<GameRow> { w.fit.rows.values().flatten().cloned().collect() };
    let (all, kept) = (rows(gate()), rows(&gated));
    let gone: Vec<&GameRow> = all.iter().filter(|r| !kept.contains(r)).collect();
    assert_eq!(kept.len() + 1, all.len(), "one detail row fewer with the gate");
    assert_eq!(gone.len(), 1, "the one row gone");
    // Unturned, plan (x, y) is study (x, -z): the post stood on the gated guard's line, between the gate's posts.
    let c = gone[0].part.centre;
    assert!(
        gap.on_line(-c.y) && gap.meets(c.x, c.x),
        "the post gone stood in the gate: {c:?}"
    );
    let in_gate = kept
        .iter()
        .filter(|r| r.part.finish == gone[0].part.finish && r.part.size == gone[0].part.size)
        .any(|r| gap.on_line(-r.part.centre.y) && gap.meets(r.part.centre.x, r.part.centre.x));
    assert!(!in_gate, "no guard post stands in the gate");
}
