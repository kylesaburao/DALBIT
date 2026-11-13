//! The park's runtime hooks on the page (brief 67; `page::hooks::Hook::TabletPlace` and `Hook::SkyGlow`,
//! `run::park_hooks`), each test naming the failure it catches:
//!
//! - **The tablet place:** a `TabletPlace` hook writes one TabletPlaces row on the table with its offset cells, place,
//!   key and title, and a TabletSeats row per seat, a seat of another element named by that element; assembled with
//!   that element and the container and read back, each seat is a Seat part. Catches a place off its table, a dropped
//!   offset or a seat that resolves to no Seat.
//! - **The foot:** `foot_offset` puts the foot on the table's top, its half extent toward the side less the inset,
//!   looking across the table, for a turned table.
//! - **The glow Model:** on the real painting with made-up spill points, the first block's element writes the glow
//!   Model first (in the container, with `Kit.SkyArt`'s values and the `SkyGlow` Scripts row), and holds the nine
//!   carriers (tagged, a disabled `kit:SkySpill` light each); every one of the 16 blocks' Models and the seams' sits in
//!   it, no block's Model carries `Kit.SkyArt`'s values, the tiles and seams are tagged and the seams named `Seam`.
//!   Read back from the page, 17 Models have the glow Model as their parent. Catches blocks outside the glow Model, the
//!   attributes left on the blocks, or a carrier missing.
//! - **Names in Kit:** the seams' role is a `Kit.SkyArt.NightNeon` role and the carriers' light a `Kit.Light` kind.
//!
//! No test here reads the switch (`page::park_plan::PARK_RUNTIME`, on): `towers --check` shows the Towers pages the
//! run writes with it.
//!
//! Run: `cargo test -p seoul-facades --test page_park_hooks` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::PathBuf;

use geom::Vec3;
use geom::frame::{Frame, RowAngles};
use kit::Kit;
use luaupage::{Value, parse_page, resolve};
use seoul_core::ElementRows;
use seoul_core::assemble::{Assembly, SectionExtras};
use seoul_core::decode::decode_section;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::names::{FLAG_SEAT, LIGHT_KIT, SCRIPTS_SKY_GLOW, TABLET_PLACE_COLUMNS_OFFSET};
use seoul_core::rows::{Cell, Ref, RowKey, Shape, cframe};
use seoul_facades::game::ceiling::glow::{SPILL_KIND, SPILL_POINTS};
use seoul_facades::game::ceiling::rects::BLOCKS;
use seoul_facades::game::ceiling::{SEAM_LAYER, SEAM_ROLE, ceiling};
use seoul_facades::game::{GameRow, RowFlags};
use seoul_facades::keep::plate::BuildingFrame;
use seoul_facades::lower::{PartRow, Placement};
use seoul_facades::names::{Builder, ElementId, ElementKind, ElementPart, Helper};
use seoul_facades::page::element::{SECTION, rows_id, write_element};
use seoul_facades::page::hooks::{GLOW_MODEL, GLOW_MODEL_ROW, Hook, HookValues, SeatRow, TabletPlaceHook};
use seoul_facades::run::park_hooks::{foot_offset, glow};
use seoul_facades::run::park_runtime::{Spill, SpillValues};
use seoul_facades::run::tower::ElementGame;
use seoul_facades::study::PieceTag;
use seoul_facades::study::ceiling::ceiling_art;

/// The repo's root: three folders above the crate.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// One finish for the test's own rows.
const ANY_FINISH: &str = "P:Hood";
/// Two lengths computed two ways agree this closely.
const CLOSE: f64 = 1e-9;
/// The test tablet place's values.
const PLACE: &str = "Jeongja";
const KEY: &str = "Jeongja_1";
const TITLE: &str = "SKY GARDEN";
/// The test seat names.
const SEATS: [&str; 4] = ["A", "B", "C", "D"];
/// The test offset, on the lattice.
const OFFSET: [f64; 6] = [1.0, -0.5, 0.5, 90.0, 0.0, 0.0];
/// How far under the painting the made-up spill hangs, studs.
const UNDER: f64 = 10.0;

fn kit() -> Kit {
    Kit::load(&PathBuf::from(REPO)).unwrap()
}

fn row(x: f64, seat: bool) -> GameRow {
    GameRow {
        part: PartRow {
            shape: Shape::Box,
            centre: Vec3::new(x, 0.0, 1.0),
            size: Vec3::new(2.0, 2.0, 1.0),
            angles: [0.0; 3],
            finish: FinishKey::parse(ANY_FINISH).unwrap(),
            tag: PieceTag {
                builder: Builder::Gate,
                helper: Helper::Inline,
                site: 1,
                call: 0,
            },
        },
        flags: RowFlags {
            collide: true,
            seat,
            shadow: true,
        },
        name: None,
    }
}

/// `elements` (with the tower's container) assembled into the section's page text and read back as one set.
fn paged(tower: TowerKey, mut elements: Vec<ElementRows>, values: &HookValues) -> ElementRows {
    let container = write_element(&ElementId::container(tower), &ElementGame::default(), values).unwrap();
    elements.push(container.rows);
    elements.sort_by(|a, b| a.id.cmp(&b.id));
    let assembly = Assembly::new(SECTION, elements).unwrap();
    let pages = assembly.write(&SectionExtras::default(), false).unwrap();
    let modules = &pages.pages.modules;
    let mut load = |path: &str| {
        let name = path.trim_start_matches("./");
        parse_page(&modules.iter().find(|m| m.name == name).unwrap().text)
    };
    let page = parse_page(&modules[0].text).unwrap();
    let Value::Map(table) = resolve(page, &modules[0].name, &mut load).unwrap() else {
        panic!("not a map");
    };
    decode_section(SECTION, &table).unwrap().rows
}

#[test]
fn a_tablet_place_hook_writes_its_place_and_its_seats_in_another_element() {
    let values = HookValues::read(&kit()).unwrap();
    let tower = TowerKey::SkyGate;
    let table_id = ElementId::new(tower, ElementKind::Park, 0, 0, 0);
    let seats_id = ElementId::new(tower, ElementKind::GardenFit, 0, 0, 0);
    let hook = TabletPlaceHook {
        table: 1,
        offset: cframe("test", OFFSET).unwrap(),
        place: PLACE.to_owned(),
        key: KEY.to_owned(),
        title: TITLE.to_owned(),
        seats: SEATS
            .iter()
            .enumerate()
            .map(|(i, name)| SeatRow {
                element: seats_id,
                row: i + 1,
                name,
            })
            .collect(),
    };
    let table = ElementGame {
        rows: vec![row(0.0, false), row(2.0, false)],
        hooks: vec![Hook::TabletPlace(Box::new(hook))],
        ..ElementGame::default()
    };
    let seats = ElementGame {
        rows: (0..=SEATS.len()).map(|i| row(i as f64, i > 0)).collect(),
        ..ElementGame::default()
    };
    let written = write_element(&table_id, &table, &values).unwrap().rows;
    let places = written.rows(RowKey::TabletPlaces);
    assert_eq!(places.len(), 1, "one place");
    let fields = RowKey::TabletPlaces.fields().len();
    assert_eq!(
        places[0].len(),
        fields + TABLET_PLACE_COLUMNS_OFFSET.len(),
        "with its offset"
    );
    assert_eq!(places[0][0], Cell::Ref(Ref::Local(2)), "on the table, row 2");
    assert_eq!(places[0][1..4], [PLACE, KEY, TITLE].map(|s| Cell::Str(s.to_owned())));
    let offset: Vec<f64> = places[0][fields..]
        .iter()
        .map(|c| match c {
            Cell::Num(m) => m.to_f64(),
            _ => panic!("an offset cell that isn't a number"),
        })
        .collect();
    assert_eq!(offset, OFFSET);
    let seat_rows = written.rows(RowKey::TabletSeats);
    let foreign = rows_id(&seats_id).unwrap();
    for (i, r) in seat_rows.iter().enumerate() {
        let row = u32::try_from(i + 2).unwrap();
        assert_eq!(
            r[1],
            Cell::Ref(Ref::Foreign(foreign.clone(), row)),
            "seat {i} in the cushions' element"
        );
        assert_eq!(r[2], Cell::Str(SEATS[i].to_owned()));
    }
    let seats_rows = write_element(&seats_id, &seats, &values).unwrap().rows;
    let back = paged(tower, vec![written, seats_rows], &values);
    assert_eq!(back.rows(RowKey::TabletSeats).len(), SEATS.len());
    for r in back.rows(RowKey::TabletSeats) {
        let Cell::Ref(Ref::Local(i)) = r[1] else {
            panic!("a seat that isn't a part");
        };
        assert!(back.parts[i as usize - 1].flags.has(FLAG_SEAT), "each seat is a Seat");
    }
}

#[test]
fn the_foot_stands_on_the_tables_edge_looking_across() {
    let mut table = row(0.0, false);
    table.part.centre = Vec3::new(10.0, 20.0, 5.0);
    table.part.size = Vec3::new(3.0, 3.0, 1.0);
    table.part.angles = [30.0, 0.0, 0.0];
    let (out, inset) = (Vec3::new(1.0, 0.0, 0.0), 0.9);
    let rel = foot_offset(&table, out, inset).unwrap();
    let frame = Frame::from_row(
        table.part.centre,
        RowAngles {
            yaw: 30.0,
            ..RowAngles::default()
        },
    );
    let foot = frame.compose(&Frame::from_row(
        Vec3::new(rel[0], rel[1], rel[2]),
        RowAngles {
            yaw: rel[3],
            pitch: rel[4],
            roll: rel[5],
        },
    ));
    let (c, s) = (30f64.to_radians().cos(), 30f64.to_radians().sin());
    let half = 1.5 * (c + s);
    let want = Vec3::new(10.0 + half - inset, 20.0, 5.5);
    assert!(
        (foot.position - want).length() < CLOSE,
        "{:?} vs {want:?}",
        foot.position
    );
    let [_, look, up] = foot.axes();
    assert!(
        (look - Vec3::new(-1.0, 0.0, 0.0)).length() < CLOSE,
        "looks across the table"
    );
    assert!((up - Vec3::Z).length() < CLOSE, "upright");
}

/// SKY GATE turned and moved, as it stands.
fn place() -> Placement {
    Placement {
        tower: TowerKey::SkyGate,
        centre: [1468.864, -616.338],
        yaw_deg: -209.037,
    }
}

#[test]
fn the_glow_model_holds_the_blocks_the_seams_and_the_carriers() {
    let kit = kit();
    let values = HookValues::read(&kit).unwrap();
    let mut painting = ceiling(&ceiling_art(), &place()).unwrap();
    let under = painting
        .rows
        .values()
        .flatten()
        .map(|r| r.part.centre.z - r.part.size.z / 2.0)
        .fold(f64::INFINITY, f64::min);
    let spill_values = SpillValues {
        range: kit.number(&["Light", "SkySpill", "Range"]).unwrap(),
        reach: kit.number(&["Detail", "SKY_SPILL_REACH"]).unwrap(),
    };
    let spill = Spill {
        frame: BuildingFrame {
            plate: [0.0, 0.0],
            site: [1468.0, -616.0],
            yaw_deg: 30.0,
            y0: datum::GROUND_Z + under - UNDER - spill_values.range * spill_values.reach,
        },
        points: std::array::from_fn(|k| [(k % 3) as f64 * 10.0, (k / 3) as f64 * 10.0]),
    };
    let hooks = glow(&mut painting, (&spill, &spill_values), &|_| 0).unwrap();
    assert_eq!(hooks.len(), BLOCKS * BLOCKS + 1, "every block and the seams");
    let mut written = Vec::new();
    for (id, hook) in hooks {
        let game = ElementGame {
            rows: painting.rows[&id].clone(),
            lights: painting.lights.get(&id).cloned().unwrap_or_default(),
            hooks: vec![hook],
            ..ElementGame::default()
        };
        written.push((id, write_element(&id, &game, &values).unwrap().rows));
    }
    let home_id = written.iter().map(|(id, _)| *id).min().unwrap();
    let home_rows = rows_id(&home_id).unwrap();
    let container = rows_id(&ElementId::container(TowerKey::SkyGate)).unwrap();
    let glow_ref = Ref::Local(GLOW_MODEL_ROW);
    for (id, rows) in &written {
        let is_seams = matches!(id.part, ElementPart::Element { t, .. } if t == SEAM_LAYER);
        let tags = rows.rows(RowKey::PartTags).len();
        if *id == home_id {
            let m = &rows.models[0];
            assert_eq!(
                (m.name.as_str(), &m.parent),
                (GLOW_MODEL, &Ref::Foreign(container.clone(), 1))
            );
            let names: Vec<&str> = m.attrs.iter().map(|(k, _)| k.as_str()).collect();
            for key in ["Tag", "Seam", "NightScale", "DayMaterial", "NightNeon", "GardenLights"] {
                assert!(names.contains(&key), "Kit.SkyArt.{key} on the glow Model");
            }
            assert_eq!(
                rows.models[1].parent, glow_ref,
                "the home block's Model in the glow Model"
            );
            let scripts = rows.rows(RowKey::Scripts);
            assert_eq!(
                scripts,
                [vec![
                    Cell::Ref(glow_ref.clone()),
                    Cell::Str(SCRIPTS_SKY_GLOW.to_owned())
                ]]
            );
            let in_glow = rows.parts.iter().filter(|p| p.model == glow_ref).count();
            assert_eq!(in_glow, SPILL_POINTS, "the carriers in the glow Model");
            let lights = rows.rows(RowKey::Lights);
            assert_eq!(lights.len(), SPILL_POINTS);
            for l in lights {
                assert_eq!(l[1], Cell::Str(format!("{LIGHT_KIT}{SPILL_KIND}")));
                assert_eq!(l[8], Cell::Bool(false), "off as built");
            }
            assert_eq!(tags, rows.parts.len(), "every tile and carrier tagged");
        } else {
            assert_eq!(rows.models[0].parent, Ref::Foreign(home_rows.clone(), GLOW_MODEL_ROW));
            assert!(
                rows.models[0].attrs.iter().all(|(k, _)| k != "NightScale"),
                "no Kit.SkyArt on a block"
            );
            assert_eq!(tags, rows.parts.len(), "every tile or seam tagged");
            let named = rows.rows(RowKey::PartNames);
            if is_seams {
                assert_eq!(named.len(), rows.parts.len());
                assert!(
                    named.iter().all(|r| r[1] == Cell::Str(SEAM_ROLE.to_owned())),
                    "the seams named Seam"
                );
            }
        }
    }
    let back = paged(
        TowerKey::SkyGate,
        written.into_iter().map(|(_, r)| r).collect(),
        &values,
    );
    let glow_at = back.models.iter().position(|m| m.name == GLOW_MODEL).unwrap();
    let glow_global = Ref::Local(u32::try_from(glow_at + 1).unwrap());
    let children = back.models.iter().filter(|m| m.parent == glow_global).count();
    assert_eq!(
        children,
        BLOCKS * BLOCKS + 1,
        "16 blocks and the seams in the glow Model, read back"
    );
}

#[test]
fn the_seams_role_and_the_spill_kind_are_kits() {
    let kit = kit();
    let neon = kit.list(&["SkyArt", "NightNeon"]).unwrap();
    assert!(
        neon.contains(&kit::Value::Str(SEAM_ROLE.to_owned())),
        "Kit.SkyArt.NightNeon holds {SEAM_ROLE}"
    );
    assert!(kit.table(&["Light", SPILL_KIND]).is_ok(), "Kit.Light.{SPILL_KIND}");
}
