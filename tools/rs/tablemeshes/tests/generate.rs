//! `tablemeshes gen` on a fixture manifest: the module it writes loads in `luau` beside the real `FoodMeshRules` it
//! requires, its `complete(item)` hands the item out only when every mesh and wanted map has an id, and the rules read
//! the generated table (its selectors, stages, parts and placements).
//!
//! - `complete_follows_the_ids`: catches a `complete` that hands out an item with no ids, with a mesh or a map id
//!   missing, or not once everything is set (the fixture's glass wants a colour and a roughness map on its body, a
//!   mesh for each of its two liquids and a colour map on each rider).
//! - `the_rules_read_the_generated_table`: catches a table `FoodMeshRules` cannot use: a selector that no longer
//!   picks the item, a rotation that is not nine numbers, a liquid whose FullH is not its box, a stage's own liquid
//!   or rider lost, a vessel flag or a look missing.
//! - `a_finish_loads_and_is_complete_with_its_ids`: catches a `Finishes` table that does not load beside the rules, a
//!   `finishComplete` that hands a finish out with a mesh or a wanted map id missing, or loses its meshes' order or units.
//! - `a_rerun_changes_nothing`: catches output that differs between runs, or a rerun that rewrites the file.
//! - `two_items_with_one_id_are_refused`: catches a silent last-wins between two export folders.
//!
//! Run: cargo test -p tablemeshes --test generate
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

const BIN: &str = env!("CARGO_BIN_EXE_tablemeshes");
const MANIFEST: &str = include_str!("fixtures/glass_manifest.json");
const FINISH: &str = include_str!("fixtures/chopsticks_manifest.json");
const DRIVER: &str = include_str!("fixtures/complete.luau");
/// The module's file name, as in the repo.
const MODULE: &str = "FoodMeshes.luau";
/// The food modules FoodMeshRules requires (it, FoodActRules, Hand and Stew), copied beside the generated module.
const FOOD_DIR: &str = "studio/services/ReplicatedStorage/DalbitFood";
const RULES_MODULES: [&str; 4] = ["FoodMeshRules", "FoodActRules", "Hand", "Stew"];

fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("tablemeshes-generate")
        .join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(dir.join("out/glass")).unwrap();
    fs::write(dir.join("out/glass/manifest.json"), MANIFEST).unwrap();
    fs::create_dir_all(dir.join("out/chopsticks")).unwrap();
    fs::write(dir.join("out/chopsticks/manifest.json"), FINISH).unwrap();
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).ancestors().nth(3).unwrap();
    for name in RULES_MODULES {
        let file = format!("{name}.luau");
        fs::copy(repo.join(FOOD_DIR).join(&file), dir.join(&file)).unwrap();
    }
    dir
}

fn generate(dir: &Path, ids: &str) -> Output {
    fs::write(dir.join("ids.json"), ids).unwrap();
    Command::new(BIN)
        .args(["gen", "--out"])
        .arg(dir.join("out"))
        .arg("--ids")
        .arg(dir.join("ids.json"))
        .arg("--module")
        .arg(dir.join(MODULE))
        .arg("--repo")
        .arg(dir)
        .output()
        .unwrap()
}

/// What the driver prints after loading the generated module.
fn load(dir: &Path) -> String {
    fs::write(dir.join("complete.luau"), DRIVER).unwrap();
    let output = Command::new("luau")
        .arg("complete.luau")
        .current_dir(dir)
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "luau: {}{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8_lossy(&output.stdout).into_owned()
}

#[test]
fn complete_follows_the_ids() {
    let dir = test_dir("ids");
    let none = generate(&dir, "{}");
    assert!(none.status.success(), "{}", String::from_utf8_lossy(&none.stderr));
    let text = load(&dir);
    assert!(text.contains("glass false"), "{text}");
    assert!(text.contains("missing false"), "{text}");
    assert!(text.contains("frozen true"), "{text}");
    // the body's mesh and one of its two maps, and not the liquids' meshes
    generate(&dir, r#"{"GlassBody": 11, "GlassColor": 12}"#);
    assert!(load(&dir).contains("glass false"));
    // everything but the second liquid's mesh
    let mut ids = r#"{"GlassBody": 11, "GlassColor": 12, "SwatchRoughness005": 14, "GlassDrink": 13, "GlassFoam": 15,
        "GlassFoamLow": 16"#
        .to_owned();
    generate(&dir, &format!("{ids}}}"));
    assert!(load(&dir).contains("glass false"));
    ids.push_str(r#", "GlassDrinkLow": 17"#);
    generate(&dir, &format!("{ids}}}"));
    let text = load(&dir);
    assert!(text.contains("glass true"), "{text}");
    assert!(text.contains("missing false"), "{text}");
}

#[test]
fn the_rules_read_the_generated_table() {
    let dir = test_dir("rules");
    let output = generate(&dir, "{}");
    assert!(output.status.success(), "{}", String::from_utf8_lossy(&output.stderr));
    let text = load(&dir);
    // the selectors pick the glass with a FoodItem Soju and with none, and nothing for another
    assert!(text.contains("itemFor glass glass nil"), "{text}");
    // the stage by Fill: none is full, a sip boundary, empty
    assert!(text.contains("stageFor fill2 fill2 fill1 fill0"), "{text}");
    assert!(text.contains("order fill2,fill1,fill0"), "{text}");
    // each filled stage's own liquid and rider: its own box (FullH) and place, the colour from `look`
    assert!(
        text.contains("liquid fill2 GlassDrink Liquid fullH 0.0998 y 0.0829 rgb 220"),
        "{text}"
    );
    assert!(
        text.contains("liquid fill1 GlassDrinkLow Liquid fullH 0.0612 y 0.0567 rgb 220"),
        "{text}"
    );
    assert!(text.contains("rider fill2 GlassFoam y 0.1429"), "{text}");
    assert!(text.contains("rider fill1 GlassFoamLow y 0.0973"), "{text}");
    // every placement once with its stages: the body shows in all three and is the vessel
    assert!(
        text.contains(
            "parts GlassBody=fill2 fill1 fill0(vessel),GlassDrink=fill2,GlassFoam=fill2,GlassDrinkLow=fill1,GlassFoamLow=fill1"
        ),
        "{text}"
    );
    // a rotation is nine numbers by row: the Liquid's times the import turn
    assert!(text.contains("rot 9 0,-1,0,-1,0,0,0,0,-1"), "{text}");
}

#[test]
fn a_finish_loads_and_is_complete_with_its_ids() {
    let dir = test_dir("finish");
    generate(&dir, "{}");
    let text = load(&dir);
    assert!(text.contains("finish false 0 nil"), "{text}");
    assert!(text.contains("finishes frozen true"), "{text}");
    generate(
        &dir,
        r#"{"XChopsticks": 1, "XChopsticksColor": 2, "XChopsticksBands": 3}"#,
    );
    assert!(load(&dir).contains("finish false"));
    generate(
        &dir,
        r#"{"XChopsticks": 1, "XChopsticksColor": 2, "XChopsticksBands": 3, "XBandsColor": 4}"#,
    );
    let text = load(&dir);
    // part, studs, axis, then the meshes in order with the second's centre as its position
    assert!(
        text.contains("finish true Chopsticks 0.95 X XChopsticks,XChopsticksBands -0.3"),
        "{text}"
    );
}

#[test]
fn a_rerun_changes_nothing() {
    let dir = test_dir("rerun");
    generate(&dir, "{}");
    let first = fs::read_to_string(dir.join(MODULE)).unwrap();
    let again = generate(&dir, "{}");
    assert!(String::from_utf8_lossy(&again.stdout).contains("unchanged"));
    assert_eq!(fs::read_to_string(dir.join(MODULE)).unwrap(), first);
}

#[test]
fn two_items_with_one_id_are_refused() {
    let dir = test_dir("twice");
    fs::create_dir_all(dir.join("out/again")).unwrap();
    fs::write(dir.join("out/again/manifest.json"), MANIFEST).unwrap();
    let output = generate(&dir, "{}");
    assert_eq!(output.status.code(), Some(125));
    assert!(String::from_utf8_lossy(&output.stderr).contains("item glass is in"));
}
