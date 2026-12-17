//! R1, the run and the pages: stage 1's seed chain (the lit-room textures, then SKY GATE, GUST and NEEDLE, each from
//! the seed the one before leaves, equal to its fixture's `seedStart`); a cold run on an empty cache and a warm run
//! after it write the same page and facts bytes, every tower built cold and none warm; SKY GATE's garden, SkyFloor
//! lobby (with its LiftLobby Model) and ceiling blocks, and each tower's interface band, among the elements; the
//! facts' shape; the pages read back as the Towers section with its Show, every tower's Lobby and SkyFloor in Lifts
//! (SKY GATE's SkyFloor row alone carrying a role, the Sky Garden's, which Kit's TowerFloors names),
//! LobbyOpenings (the entrance read back from it), no Terraces, the written BelowHeads (read back), and Facade; an
//! unused page (a name one past the section's committed pages) is the Python's form and an earlier page the run
//! doesn't write becomes one; the hooks write a ceiling panel's tags and Model attributes (its colours as Color3), a
//! lift stop's LiftLobby rows and LiftHall Interiors row and the street lobby's Heads rows, and every element's Model
//! its ElementId; a fit-out element's sign as a Signs row on its plate; the expected diff's route and lists from two
//! Elements tables.
//!
//! The run is the binary's, with the park's switch (`page::park_plan::PARK_RUNTIME`) expected ON: the park's plan from
//! skygate-sky's filler (`park_plan_at`), so SKY GATE's tea kiosk element is among the elements.
//!
//! Run: `cargo test -p seoul-facades --test run_pages` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::OnceLock;

use cache::Cache;
use geom::{Vec2, Vec3};
use kit::Kit;
use luaupage::Value;
use seoul_core::assemble::headers::{MODULE_EXT, section_module};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::names::SIGN_PLATE;
use seoul_core::rows::{AttrValue, Cell, Ref, RowKey, Shape};
use seoul_facades::facts::{TowersFacts, facts, from_json, to_json};
use seoul_facades::game::ceiling::SEAM_LAYER;
use seoul_facades::game::ceiling::rects::BLOCKS;
use seoul_facades::game::elements::models::{HEADS, LIFT_LOBBY};
use seoul_facades::game::elements::{Floor, ceiling_panel};
use seoul_facades::game::fitout::Stop;
use seoul_facades::game::fitout::skygate_sky::layout::{KIOSK_ELEMENT, zone};
use seoul_facades::game::fitout::skygate_sky::park_plan_at;
use seoul_facades::game::ground::{SKY_GARDEN, places};
use seoul_facades::game::{GameRow, GameSign, RowFlags};
use seoul_facades::ground::interface::Class;
use seoul_facades::lower::PartRow;
use seoul_facades::lower::finish::finish;
use seoul_facades::names::{ATTR_ELEMENT_ID, Builder, ElementId, ElementKind, Helper, StudyTower};
use seoul_facades::page::diff::{modules_of, read_modules};
use seoul_facades::page::element::{flags_text, rows_id, write_element};
use seoul_facades::page::expected::{ROUTE_GRAFT, ROUTE_SWAP, expected, to_json as expected_json};
use seoul_facades::page::extras::{
    KEY_BELOW_HEADS, KEY_FACADE, KEY_FACADE_COUNT, KEY_LIFTS, KEY_LOBBY_OPENINGS, KEY_SHOW, KEY_TERRACES, LIFT_ROLE,
};
use seoul_facades::page::files::{Compare, FileText, check, is_section_file, section_files, unused_text, write};
use seoul_facades::page::hooks::{Hook, HookValues, LIFT_HALL};
use seoul_facades::page::pages;
use seoul_facades::page::park_plan::{PARK_RUNTIME, ParkPlan, plan};
use seoul_facades::run::entries::TOOL;
use seoul_facades::run::stage1;
use seoul_facades::run::tower::ElementGame;
use seoul_facades::run::{RunInputs, RunOut, run};
use seoul_facades::study::PieceTag;
use seoul_facades::study::site::SiteData;
use support::{meta, parity, read_json, tower_fixture};

/// The repo's root: three folders above the crate.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// The test's own cache and folders, under the target's temp dir.
const TMP: &str = env!("CARGO_TARGET_TMPDIR");
/// One finish for the test's own rows (the finish map is L2's).
const ANY_FINISH: &str = "P:Hood";
/// The name of the run's finish map, the crate's own (`lower::finish::finish`), which keys the test cache's elements.
const CRATE_FINISH: &str = "lower::finish";
/// The Python's unused-module form: the section, the module name and the text of `SeoulPlanRoof9.luau` as the frozen
/// Python wrote it before towerfix2 made that page real (`tests/fixtures/python_unused_page.txt`).
const PYTHON_UNUSED: (&str, &str, &str) = (
    "Roof",
    "SeoulPlanRoof9",
    include_str!("fixtures/python_unused_page.txt"),
);
/// The committed pages' folder.
const PAGES: &str = "studio/context";
/// Kit.SkyArt's Color3 entries (brief 64 R1: the colours its ceiling hook writes).
const SKY_ART_COLOURS: usize = 12;
/// The facts' keys of a tower.
const TOWER_KEYS: [&str; 16] = [
    "key",
    "nameEn",
    "nameKo",
    "centre",
    "yawDeg",
    "footprint",
    "gradeParts",
    "doors",
    "hall",
    "core",
    "columns",
    "jambs",
    "terraces",
    "liftStops",
    "showRuns",
    "archDomains",
];

fn repo() -> PathBuf {
    PathBuf::from(REPO)
}

/// A fresh folder under the test's temp dir.
fn fresh(name: &str) -> PathBuf {
    let dir = Path::new(TMP).join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// A run on `cache` with the crate's own finish map, as the `towers` binary runs. Not one finish for every material:
/// the junction's layers step a face only against a different finish, and one finish would part the study's mullion
/// from the TowerSteel bead set against it, which the crate's map never does, stepping the bead below the part limit.
fn run_on(cache: &Cache) -> RunOut {
    // The switch state this test expects (ON): flipping it fails this build until the test is updated with it.
    const { assert!(PARK_RUNTIME, "this test expects the park page's switch ON") };
    static PARK: OnceLock<Option<ParkPlan>> = OnceLock::new();
    let park = PARK.get_or_init(|| plan(PARK_RUNTIME, || park_plan_at(&repo())).unwrap());
    run(
        &RunInputs {
            repo: &repo(),
            finish: &finish,
            finish_name: CRATE_FINISH,
            checks: false,
            park: park.as_ref(),
            rebuild: None,
        },
        cache,
    )
    .unwrap()
}

/// The run's page module texts and facts text.
fn texts(out: &RunOut) -> (Vec<(String, String)>, String) {
    let modules = pages(out).unwrap().modules;
    (
        modules.into_iter().map(|m| (m.name, m.text)).collect(),
        to_json(&facts(out).unwrap()).unwrap(),
    )
}

#[test]
fn stage_one_chains_the_seed_through_the_towers() {
    let built = stage1::build(&SiteData::load().unwrap()).unwrap();
    let order: Vec<StudyTower> = built.towers.iter().map(|b| b.tower).collect();
    assert_eq!(order, StudyTower::BUILD_ORDER);
    for b in &built.towers {
        let fx = read_json(&tower_fixture(b.tower.as_str()));
        assert_eq!(
            b.seed,
            parity::seed(&fx, meta::SEED_START),
            "{}",
            b.tower.display_name()
        );
    }
}

#[test]
fn cold_and_warm_runs_write_the_same_bytes() {
    let root = fresh("run_pages_cache");
    let cache = Cache::open(&root, TOOL).unwrap();
    let cold = run_on(&cache);
    assert!(cold.towers.iter().all(|t| t.built), "a cold run builds every tower");
    let warm = run_on(&cache);
    assert!(
        warm.towers.iter().all(|t| !t.built),
        "a warm run reads every tower from the cache"
    );
    let (cold_pages, cold_facts) = texts(&cold);
    let (warm_pages, warm_facts) = texts(&warm);
    assert_eq!(cold_pages.len(), warm_pages.len());
    for (a, b) in cold_pages.iter().zip(&warm_pages) {
        assert!(a == b, "{} differs between a cold and a warm run", a.0);
    }
    assert_eq!(cold_facts, warm_facts);
    for t in &warm.towers {
        println!(
            "{}: {} parts in {} elements",
            t.tower.key(),
            t.parts,
            t.index.elements.len()
        );
        assert!(t.parts > 0);
    }

    // SKY GATE's park and painting: the garden, the SkyFloor stop's lobby with its LiftLobby Model, and every block
    // of the ceiling painting and its seams.
    let by_id: BTreeMap<String, &seoul_core::ElementRows> =
        warm.elements.iter().map(|e| (e.id.to_string(), e)).collect();
    let written = |e: ElementId| by_id.get(&rows_id(&e).unwrap().to_string()).copied();
    let gate = TowerKey::SkyGate;
    assert!(
        written(ElementId::new(gate, ElementKind::Garden, 0, 0, 0)).is_some(),
        "the garden"
    );
    let lobby = written(Floor::SkyFloor.slot(gate).id().unwrap()).expect("the SkyFloor lobby");
    assert!(
        lobby.models.iter().any(|m| m.name == LIFT_LOBBY),
        "the lobby's LiftLobby Model"
    );
    for col in 0..BLOCKS as u32 {
        for row in 0..BLOCKS as u32 {
            assert!(
                written(ElementId::new(gate, ElementKind::Ceiling, col, row, 0)).is_some(),
                "ceiling block"
            );
        }
    }
    assert!(
        written(ElementId::new(gate, ElementKind::Ceiling, 0, 0, SEAM_LAYER)).is_some(),
        "the seams"
    );
    assert!(
        written(Stop::SkyFloor.element(gate, zone::FORECOURT_B_SOUTH, KIOSK_ELEMENT)).is_some(),
        "the tea kiosk, with the park's plan"
    );
    // Each tower's interface band (G2) among its elements.
    for tower in TowerKey::ALL {
        let band = Class::ALL
            .iter()
            .filter(|c| written(c.element(tower)).is_some())
            .count();
        assert!(band > 0, "{}'s interface band", tower.key());
    }

    // The facts' shape.
    let json: serde_json::Value = serde_json::from_str(&warm_facts).unwrap();
    let top: Vec<&str> = json.as_object().unwrap().keys().map(String::as_str).collect();
    assert_eq!(top, ["schema", "towers"]);
    let towers = json["towers"].as_array().unwrap();
    let keys: Vec<&str> = towers.iter().map(|t| t["key"].as_str().unwrap()).collect();
    assert_eq!(keys, ["Needle", "Gust", "SkyGate"]);
    for t in towers {
        let got: BTreeSet<&str> = t.as_object().unwrap().keys().map(String::as_str).collect();
        assert_eq!(got, TOWER_KEYS.into_iter().collect());
        let pts: Vec<[f64; 2]> = serde_json::from_value(t["footprint"].clone()).unwrap();
        assert!(pts.len() >= 3);
        let twice: f64 = (0..pts.len())
            .map(|i| {
                let (p, q) = (pts[i], pts[(i + 1) % pts.len()]);
                p[0] * q[1] - q[0] * p[1]
            })
            .sum();
        assert!(twice > 0.0, "a footprint runs counter-clockwise");
        let parts: Vec<Vec<[f64; 2]>> = serde_json::from_value(t["gradeParts"].clone()).unwrap();
        assert!(!parts.is_empty(), "a tower stands at grade");
        for part in &parts {
            let twice: f64 = (0..part.len())
                .map(|i| {
                    let (p, q) = (part[i], part[(i + 1) % part.len()]);
                    p[0] * q[1] - q[0] * p[1]
                })
                .sum();
            assert!(part.len() >= 3 && twice > 0.0, "a grade part runs counter-clockwise");
        }
        // The doorways (schema 3): the junction seat's three tower doors and the street entrance, each with its
        // middle, clear width, frame, head and the glass line's inner face across it, as wide as the door.
        let doors = t["doors"].as_array().unwrap();
        let kinds: Vec<&str> = doors.iter().map(|d| d["kind"].as_str().unwrap()).collect();
        assert_eq!(kinds.iter().filter(|k| **k == "stadium").count(), 3, "{kinds:?}");
        assert_eq!(kinds.iter().filter(|k| **k == "street").count(), 1, "{kinds:?}");
        for d in doors {
            let fields: BTreeSet<&str> = d.as_object().unwrap().keys().map(String::as_str).collect();
            assert_eq!(
                fields,
                ["centre", "clear", "frame", "glass", "head", "kind"]
                    .into_iter()
                    .collect()
            );
            let (a, b) = (&d["glass"]["a"], &d["glass"]["b"]);
            let span = (b["x"].as_f64().unwrap() - a["x"].as_f64().unwrap())
                .hypot(b["y"].as_f64().unwrap() - a["y"].as_f64().unwrap());
            assert!(
                (span - d["clear"].as_f64().unwrap()).abs() < 1e-2,
                "a door's glass spans its clear width"
            );
            assert!(d["head"].as_f64().unwrap() > 0.0);
        }
        // The hall (schema 3): its floor's outline with floor and ceiling, the lift core, the casings and the jambs.
        let hall = &t["hall"];
        assert!(hall["outline"].as_array().unwrap().len() >= 3);
        assert!(hall["ceilingZ"].as_f64().unwrap() > hall["floorZ"].as_f64().unwrap());
        assert!(t["core"].as_array().unwrap().len() >= 3, "the lift core's outline");
        assert_eq!(t["jambs"].as_array().unwrap().len(), 2, "the passage's two jambs");
        for solid in t["columns"]
            .as_array()
            .unwrap()
            .iter()
            .chain(t["jambs"].as_array().unwrap())
        {
            let z = solid["z"].as_array().unwrap();
            assert!(z[1].as_f64().unwrap() > z[0].as_f64().unwrap());
            assert!(solid["outline"].as_array().unwrap().len() >= 3);
        }
        let ids: Vec<&serde_json::Value> = t["archDomains"].as_array().unwrap().iter().map(|d| &d["id"]).collect();
        let runs: Vec<&serde_json::Value> = t["showRuns"].as_array().unwrap().iter().collect();
        assert_eq!(ids, runs);
    }
    let back: TowersFacts = from_json(&warm_facts).unwrap();
    assert_eq!(back, facts(&warm).unwrap());

    // The pages read back as the section.
    let modules = pages(&warm).unwrap().modules;
    let section = read_modules(&modules_of(&modules)).unwrap();
    let parts: usize = warm.towers.iter().map(|t| t.parts).sum();
    assert_eq!(section.rows.parts.len(), parts);
    let after: Vec<&str> = section.after.iter().map(|(k, _)| k.as_str()).collect();
    assert_eq!(
        after,
        [
            KEY_SHOW,
            KEY_LIFTS,
            KEY_LOBBY_OPENINGS,
            KEY_TERRACES,
            KEY_BELOW_HEADS,
            KEY_FACADE,
            KEY_FACADE_COUNT
        ]
    );
    let runs: usize = warm.towers.iter().map(|t| t.index.runs.len()).sum();
    let Value::Map(show) = &section.after[0].1 else {
        panic!("Show is not a table");
    };
    let Some(Value::List(rows)) = show.get("Runs") else {
        panic!("Show.Runs is not a list");
    };
    assert_eq!(rows.len(), runs);
    // Every tower with a bank has its stops in Lifts, each row's path a LiftLobby the pages build; GUST has no bank (its
    // way up is the house's lifts, brief 66 step 4), so no entry.
    let Value::Map(lifts) = &section.after[1].1 else {
        panic!("Lifts is not a table");
    };
    assert!(lifts.get(TowerKey::Gust.key()).is_none(), "GUST has Lifts rows");
    for tower in [TowerKey::Needle, TowerKey::SkyGate] {
        let Some(Value::Map(stops)) = lifts.get(tower.key()) else {
            panic!("{} has no Lifts rows", tower.key());
        };
        assert!(
            stops.get(Floor::Lobby.as_str()).is_some(),
            "{}'s Lobby stop",
            tower.key()
        );
        let Some(Value::Map(sky)) = stops.get(Floor::SkyFloor.as_str()) else {
            panic!("{} has no SkyFloor stop", tower.key());
        };
        // Catches SKY GATE's park stop (its core bank's SkyFloor row) left on SkyFloor's names (전망대 SKY DECK) rather
        // than the Sky Garden's role (brief 67 answer 2), and another tower's sky deck given that role: only SKY GATE's
        // row carries a role, NEEDLE's keeps its floor key's (GUST has no rows, asserted above).
        let role = sky.get(LIFT_ROLE).map(|v| match v {
            Value::Str(s) => s.as_str(),
            other => panic!("{}'s SkyFloor role is not a string: {other:?}", tower.key()),
        });
        let want = (tower == TowerKey::SkyGate).then_some(SKY_GARDEN);
        assert_eq!(role, want, "{}'s SkyFloor row's role", tower.key());
    }
    // The written BelowHeads read back as the heads the ground level was built from (Below's fact with the Towers
    // section's own fields), and the street entrance as the middle of the entrance's cut the run wrote in LobbyOpenings.
    let dir = fresh("run_pages_kept");
    write(&section_files(&dir, "Towers", &modules).unwrap()).unwrap();
    let (back, built) = (
        places::read(&dir).unwrap(),
        places::read_run(&repo(), &repo().join("studio/context")).unwrap(),
    );
    let root_only = fresh("run_pages_openings");
    let root_name = "SeoulPlanTowers.luau";
    fs::copy(repo().join("studio/context").join(root_name), root_only.join(root_name)).unwrap();
    let narrow = places::read_run(&repo(), &root_only).unwrap();
    for t in &warm.towers {
        assert_eq!(narrow[&t.tower].entrance, built[&t.tower].entrance);
        let (b, p) = (&back[&t.tower], &built[&t.tower]);
        assert_eq!(
            (&b.stair, b.arrival, &b.shaft, b.door, b.wall_t),
            (&p.stair, p.arrival, &p.shaft, p.door, p.wall_t),
            "{:?}'s BelowHeads written",
            t.tower
        );
        let entrance = t
            .index
            .openings
            .iter()
            .find(|o| o.kind == places::key::ENTRANCE)
            .unwrap();
        let n = entrance.poly.len() as f64;
        let middle = entrance.poly.iter().fold(Vec2::ZERO, |a, p| a + Vec2::new(p[0], p[1])) * (1.0 / n);
        assert!((b.entrance - middle).length() < 1e-3, "{:?}'s entrance", t.tower);
    }
    assert!(
        section.after[3].1.is_empty_table(),
        "no tower has a terrace in G3b's hall"
    );
    // Each run's Model is a Models row named by its run id.
    for row in rows {
        let Value::Map(row) = row else { panic!() };
        let (Some(Value::Number(model)), Some(Value::Str(run))) = (row.get("Model"), row.get("Run")) else {
            panic!("a run row's fields");
        };
        let model = &section.rows.models[model.value() as usize - 1];
        assert_eq!(&model.name, run);
    }
}

/// A page name of section `key` that no committed page has: one past its highest committed page number.
fn unused_name(key: &str) -> String {
    let stem = section_module(key);
    let last = fs::read_dir(repo().join(PAGES))
        .unwrap()
        .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
        .filter(|f| is_section_file(key, f))
        .filter_map(|f| f[stem.len()..f.len() - MODULE_EXT.len()].parse::<u32>().ok())
        .max()
        .unwrap_or(0);
    format!("{stem}{}", last + 1)
}

#[test]
fn an_unused_page_is_the_pythons_form() {
    let (key, oracle_name, oracle) = PYTHON_UNUSED;
    let name = unused_name(key);
    assert!(
        !repo().join(PAGES).join(format!("{name}{MODULE_EXT}")).exists(),
        "{name} is committed"
    );
    assert_eq!(unused_text(key, &name).unwrap(), oracle.replace(oracle_name, &name));
}

#[test]
fn an_earlier_page_the_run_doesnt_write_becomes_empty() {
    let dir = fresh("run_pages_files");
    fs::write(dir.join("SeoulPlanTowers7.luau"), "return { old = 1 }\n").unwrap();
    fs::write(dir.join("SeoulPlanRoof1.luau"), "return {}\n").unwrap();
    fs::write(dir.join("SeoulPlanTowersX.luau"), "return {}\n").unwrap();
    let modules = vec![luaupage::ModuleText {
        name: "SeoulPlanTowers".to_owned(),
        text: "return {}\n".to_owned(),
    }];
    let files = section_files(&dir, "Towers", &modules).unwrap();
    let names: Vec<String> = files
        .iter()
        .map(|f| f.path.file_name().unwrap().to_string_lossy().into_owned())
        .collect();
    assert_eq!(names, ["SeoulPlanTowers.luau", "SeoulPlanTowers7.luau"]);
    assert_eq!(files[1].text, unused_text("Towers", "SeoulPlanTowers7").unwrap());
    assert_eq!(check(&files).unwrap(), [Compare::Missing, Compare::Differs]);
    assert_eq!(write(&files).unwrap().len(), 2);
    assert_eq!(check(&files).unwrap(), [Compare::Same, Compare::Same]);
    assert!(write(&files).unwrap().is_empty(), "a second write writes nothing");
    let extra = FileText {
        path: dir.join("facts").join("towers.json"),
        text: "{}\n".to_owned(),
    };
    assert_eq!(write(&[extra]).unwrap().len(), 1, "a missing folder is made");
}

/// A box row of finish [`ANY_FINISH`] at `x`.
fn row(x: f64) -> GameRow {
    GameRow {
        part: PartRow {
            shape: Shape::Box,
            centre: Vec3::new(x, 0.0, 1.0),
            size: Vec3::new(1.0, 1.0, 1.0),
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
            seat: false,
            shadow: true,
        },
        name: None,
    }
}

/// Catches the crate's park role (`SKY_GARDEN`, the role SKY GATE's SkyFloor row carries) naming no
/// `Kit.Lifts.TowerFloors` entry, which would refuse SKY GATE's core bank at server start, or an entry whose names aren't
/// the Sky Garden's (`Kit.SkyGarden.Name`).
#[test]
fn the_park_role_is_kits_sky_garden() {
    let kit = Kit::load(&repo()).unwrap();
    for lang in ["ko", "en"] {
        assert_eq!(
            kit.str(&["Lifts", "TowerFloors", SKY_GARDEN, lang]).unwrap(),
            kit.str(&["SkyGarden", "Name", lang]).unwrap(),
            "TowerFloors.{SKY_GARDEN}.{lang}"
        );
    }
}

#[test]
fn the_hooks_write_what_rows_cant_carry() {
    let kit = Kit::load(&repo()).unwrap();
    let values = HookValues::read(&kit).unwrap();
    let tower = TowerKey::SkyGate;

    // A ceiling panel: its tiles tagged, its Model given Kit.SkyArt's values.
    let panel = ceiling_panel(tower, 2, 3).id().unwrap();
    let game = ElementGame {
        rows: vec![row(0.0), row(2.0), row(4.0)],
        hooks: vec![Hook::SkyArtTiles(vec![0, 2])],
        ..ElementGame::default()
    };
    let rows = write_element(&panel, &game, &values).unwrap().rows;
    let tags = rows.rows(RowKey::PartTags);
    assert_eq!(tags.len(), 2);
    let attrs: BTreeSet<&str> = rows.models[0].attrs.iter().map(|(k, _)| k.as_str()).collect();
    for key in ["Tag", "Seam", "NightScale", "DayMaterial", "NightNeon", "GardenLights"] {
        assert!(attrs.contains(key), "Kit.SkyArt.{key} on the panel's Model");
    }
    let element_id = rows.models[0].attrs.iter().find(|(k, _)| k == ATTR_ELEMENT_ID).unwrap();
    assert_eq!(element_id.1, AttrValue::Str(rows_id(&panel).unwrap().to_string()));
    assert_eq!(element_id.1, AttrValue::Str(rows.id.to_string()));
    let joined = rows.models[0].attrs.iter().find(|(k, _)| k == "NightNeon").unwrap();
    assert!(matches!(&joined.1, AttrValue::Str(s) if s.contains(',')));
    // Every Kit.SkyArt colour is a Color3 attribute of its 0 to 255 components.
    let mut colours = 0;
    for (key, value) in &kit.table(&["SkyArt"]).unwrap().entries {
        let (kit::Key::Name(name), kit::Value::Color3(c)) = (key, value) else {
            continue;
        };
        let attr = rows.models[0].attrs.iter().find(|(k, _)| k == name);
        assert_eq!(
            attr.map(|(_, v)| v),
            Some(&AttrValue::Color3(c.to_rgb8().unwrap())),
            "Kit.SkyArt.{name} on the panel's Model"
        );
        colours += 1;
    }
    assert_eq!(colours, SKY_ART_COLOURS, "Kit.SkyArt's colours");

    // A lift stop: its rows in the LiftLobby Model, its zone the LiftHall interior.
    let lobby = Floor::SkyFloor.slot(tower).id().unwrap();
    let game = ElementGame {
        rows: vec![row(0.0), row(2.0)],
        hooks: vec![Hook::LiftLobby { rows: vec![1], zone: 1 }],
        ..ElementGame::default()
    };
    let rows = write_element(&lobby, &game, &values).unwrap().rows;
    let lift = rows.models.iter().position(|m| m.name == LIFT_LOBBY).unwrap();
    let lift_ref = Ref::Local(u32::try_from(lift + 1).unwrap());
    assert_eq!(rows.parts[1].model, lift_ref);
    assert_ne!(rows.parts[0].model, lift_ref);
    let interiors = rows.rows(RowKey::Interiors);
    assert_eq!(interiors.len(), 1);
    assert!(format!("{:?}", interiors[0]).contains(LIFT_HALL));

    // The street lobby's heads: their rows in the Heads Model.
    let street = Floor::Lobby.slot(tower).id().unwrap();
    let game = ElementGame {
        rows: vec![row(0.0), row(2.0)],
        hooks: vec![Hook::Heads(vec![0])],
        ..ElementGame::default()
    };
    let rows = write_element(&street, &game, &values).unwrap().rows;
    let heads = rows.models.iter().position(|m| m.name == HEADS).unwrap();
    let heads_ref = Ref::Local(u32::try_from(heads + 1).unwrap());
    assert_eq!(rows.parts[0].model, heads_ref);
    assert_ne!(rows.parts[1].model, heads_ref);

    // A lobby hook on an element with no LiftLobby is an error.
    let slice = ElementId::new(tower, ElementKind::Slice, 0, 1, 0);
    assert!(write_element(&slice, &game, &values).is_err());
}

#[test]
fn a_fitout_element_writes_its_signs_on_their_plates() {
    let kit = Kit::load(&repo()).unwrap();
    let values = HookValues::read(&kit).unwrap();
    let id = Stop::Lobby.element(TowerKey::Gust, 2, 0);
    let text = "달빛 MOONLIGHT";
    let game = ElementGame {
        rows: vec![row(0.0), row(2.0)],
        signs: vec![GameSign {
            part: 1,
            face: "Front".to_owned(),
            text: text.to_owned(),
            font: "LabelFont".to_owned(),
            colour: ANY_FINISH.to_owned(),
            style: SIGN_PLATE.to_owned(),
        }],
        ..ElementGame::default()
    };
    let rows = write_element(&id, &game, &values).unwrap().rows;
    let signs = rows.rows(RowKey::Signs);
    assert_eq!(signs.len(), 1);
    assert_eq!(signs[0].first(), Some(&Cell::Ref(Ref::Local(2))), "on the second row");
    assert!(signs[0].contains(&Cell::Str(text.to_owned())));
    assert_eq!(
        rows.models[0].parent,
        Ref::Foreign(rows_id(&ElementId::container(TowerKey::Gust)).unwrap(), 1)
    );
    // A sign on a row the element doesn't have is an error.
    let past = ElementGame {
        signs: vec![GameSign {
            part: 2,
            ..game.signs[0].clone()
        }],
        ..game
    };
    assert!(write_element(&id, &past, &values).is_err());
}

#[test]
fn flags_lock_every_row() {
    let decor = RowFlags {
        collide: false,
        seat: false,
        shadow: false,
    };
    assert_eq!(flags_text(decor), "dsn");
    let seat = RowFlags {
        collide: true,
        seat: true,
        shadow: true,
    };
    assert_eq!(flags_text(seat), "sS");
}

#[test]
fn the_expected_diff_comes_from_the_elements() {
    let id = |e: ElementId| rows_id(&e).unwrap().to_string();
    let container = id(ElementId::container(TowerKey::Gust));
    let a = id(ElementId::new(TowerKey::Gust, ElementKind::Slice, 0, 1, 0));
    let b = id(ElementId::new(TowerKey::Gust, ElementKind::Band, 0, 1, 0));
    let c = id(ElementId::new(TowerKey::Gust, ElementKind::Crown, 0, 0, 0));
    let hashes = |pairs: &[(&String, &str)]| -> BTreeMap<String, String> {
        pairs.iter().map(|(k, v)| ((*k).clone(), (*v).to_owned())).collect()
    };
    let ours = hashes(&[(&container, "0"), (&a, "1"), (&b, "2")]);

    // Pages with no Elements table (the Python's): a swap, every element added.
    let first = expected(None, &ours, Some("turn 1"));
    assert_eq!(first.route, ROUTE_SWAP);
    assert_eq!(first.added.len(), 3);
    let json: serde_json::Value = serde_json::from_str(&expected_json(&first).unwrap()).unwrap();
    assert_eq!(json["label"], "turn 1");
    assert!(json.get("patch").is_none(), "no patch outside the patch route");

    // A changed, an added and a removed element under the same container: a graft, ids sorted.
    let theirs = hashes(&[(&container, "0"), (&a, "9"), (&c, "3")]);
    let next = expected(Some(&theirs), &ours, None);
    assert_eq!(next.route, ROUTE_GRAFT);
    assert_eq!(
        (next.changed, next.added, next.removed),
        (vec![a.clone()], vec![b], vec![c])
    );

    // A tower's container added: a swap.
    let without = hashes(&[(&a, "1")]);
    assert_eq!(expected(Some(&without), &ours, None).route, ROUTE_SWAP);
}
