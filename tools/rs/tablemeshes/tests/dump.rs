//! `tablemeshes dump` on the repo's real sources: the offline build of every table model runs in `luau`, and the JSON
//! it writes is sound (the validator passed on it) with the stage counts Kit's values imply.
//!
//! - `the_dump_holds_every_table_model_with_its_stages`: catches a constructor that no longer builds offline, an item
//!   that fell out of the list, or stage lists that stopped following Kit's portions, sips and bites.
//!
//! Run: cargo test -p tablemeshes --test dump
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::Path;
use std::process::Command;

use serde_json::Value;

const BIN: &str = env!("CARGO_BIN_EXE_tablemeshes");

fn stage_names(dump: &Value, id: &str) -> Vec<String> {
    dump["items"][id]["stages"]
        .as_array()
        .unwrap_or_else(|| panic!("no item {id}"))
        .iter()
        .map(|s| s["name"].as_str().unwrap().to_owned())
        .collect()
}

#[test]
fn the_dump_holds_every_table_model_with_its_stages() {
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).ancestors().nth(3).unwrap();
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join("tablemeshes-dump-test.json");
    let status = Command::new(BIN)
        .args(["dump", "--out"])
        .arg(&out)
        .arg("--repo")
        .arg(repo)
        .status()
        .unwrap();
    assert!(status.success());
    let dump: Value = serde_json::from_str(&fs::read_to_string(&out).unwrap()).unwrap();
    // a shared dish: one stage per portion left, down to 0 (Kit.Food.Eat.Portions.Dish.Banchan)
    let portions = dump["values"]["Eat"]["Portions"]["Dish"]["Banchan"].as_u64().unwrap();
    let expected: Vec<String> = (0..=portions).rev().map(|n| format!("p{n}")).collect();
    assert_eq!(stage_names(&dump, "banchan_leaf"), expected);
    // a held food: one stage per bite left (Kit.Food.Eat.Bites.Wrap), the last gone
    let bites = dump["values"]["Eat"]["Bites"]["Wrap"].as_u64().unwrap();
    let expected: Vec<String> = (0..=bites).rev().map(|n| format!("b{n}")).collect();
    assert_eq!(stage_names(&dump, "lettuce_wrap"), expected);
    // a glass: one stage per sip left (Kit.Food.Eat.Sips.BeerGlass)
    let sips = dump["values"]["Eat"]["Sips"]["BeerGlass"].as_u64().unwrap();
    let expected: Vec<String> = (0..=sips).rev().map(|n| format!("fill{n}")).collect();
    assert_eq!(stage_names(&dump, "beer_glass"), expected);
    for id in [
        "meat_thin_beef",
        "meat_thick_pork",
        "tablet",
        "setting_utensils",
        "stew_doenjang_jjigae",
    ] {
        assert!(dump["items"].get(id).is_some(), "{id} is missing");
    }
    assert!(dump["tones"]["classes"]["Beef"]["raw"]["rgb"].is_array());
}
