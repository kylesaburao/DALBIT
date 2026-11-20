//! `tablemeshes dump` on the repo's real sources: the offline build of every table model runs in `luau`, and the JSON
//! it writes is sound (the validator passed on it) with the stage counts Kit's values imply.
//!
//! - `the_dump_holds_every_table_model_with_its_stages`: catches a constructor that no longer builds offline, an item
//!   that fell out of the list, or stage lists that stopped following Kit's portions, sips and bites.
//! - `every_item_names_the_entries_it_is`: catches an item with no selector, a morsel item per pile kind again instead
//!   of per source food, an Edit-time prop that looks as a live item still an item of its own, and a default (an entry
//!   with no Food, no MeatClass or no FoodItem) that no selector covers.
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

fn dump_of_repo(name: &str) -> Value {
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).ancestors().nth(3).unwrap();
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join(name);
    let status = Command::new(BIN)
        .args(["dump", "--out"])
        .arg(&out)
        .arg("--repo")
        .arg(repo)
        .status()
        .unwrap();
    assert!(status.success());
    serde_json::from_str(&fs::read_to_string(&out).unwrap()).unwrap()
}

#[test]
fn the_dump_holds_every_table_model_with_its_stages() {
    let dump = dump_of_repo("tablemeshes-dump-test.json");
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

/// The item's selectors as (recipe, attrs, absent), in the dump's order.
fn selectors(dump: &Value, id: &str) -> Vec<(String, Value, Vec<String>)> {
    dump["items"][id]["select"]
        .as_array()
        .unwrap_or_else(|| panic!("no selectors on {id}"))
        .iter()
        .map(|s| {
            (
                s["recipe"].as_str().unwrap().to_owned(),
                s["attrs"].clone(),
                s["absent"]
                    .as_array()
                    .unwrap()
                    .iter()
                    .map(|n| n.as_str().unwrap().to_owned())
                    .collect(),
            )
        })
        .collect()
}

#[test]
fn every_item_names_the_entries_it_is() {
    let dump = dump_of_repo("tablemeshes-dump-select-test.json");
    let items = dump["items"].as_object().unwrap();
    for (id, item) in items {
        assert!(!item["select"].as_array().unwrap().is_empty(), "{id} has no selector");
        assert_eq!(
            item["recipe"], item["select"][0]["recipe"],
            "{id}: recipe is its first selector's"
        );
    }
    // a morsel item per source food, each with its three bite stages; the old pile-kind items are gone
    let banchan_foods = items.keys().filter(|id| id.starts_with("banchan_")).count();
    let plated = dump["values"]["Models"]["Plated"].as_object().unwrap().len();
    let morsels: Vec<&String> = items.keys().filter(|id| id.starts_with("morsel_")).collect();
    assert_eq!(
        morsels.len(),
        banchan_foods + plated + 1,
        "banchan foods, plated dishes and the garlic dish: {morsels:?}"
    );
    assert!(!items.contains_key("morsel_round") && !items.contains_key("morsel_noodle"));
    assert_eq!(stage_names(&dump, "morsel_japchae"), ["b2", "b1", "b0"]);
    let japchae = selectors(&dump, "morsel_japchae");
    assert_eq!(
        japchae,
        [(
            "Morsel".to_owned(),
            serde_json::json!({ "FoodItem": "Japchae" }),
            vec!["Food".to_owned()]
        )]
    );
    // a banchan food's morsel is named by its Food; the first is also the kimchi side's and the default
    let leaf = selectors(&dump, "morsel_leaf");
    assert_eq!(leaf[0].1, serde_json::json!({ "Food": 1 }));
    assert_eq!(leaf[1].0, "Side");
    // the Edit-time props that look as live items are selectors of them; the others are items
    assert!(!items.contains_key("prop_plate") && !items.contains_key("prop_banchan_leaf"));
    assert!(selectors(&dump, "plate").iter().any(|s| s.0 == "prop_plate"));
    let banchan = selectors(&dump, "banchan_leaf");
    assert!(banchan.iter().any(|s| s.0 == "prop_banchan_leaf"));
    assert!(
        banchan
            .iter()
            .any(|s| s.0 == "Banchan" && s.1 == serde_json::json!({}) && s.2 == ["Food"])
    );
    assert!(items.contains_key("prop_chopsticks") && items.contains_key("prop_bottle_soju"));
    // the seated tools' held models are selected by their mesh recipe alone (Kit.Food.SeatTools.Mesh), one stage each
    for (id, recipe) in [("held_chopsticks", "HeldChopsticks"), ("held_scissors", "HeldScissors")] {
        assert_eq!(
            selectors(&dump, id),
            [(recipe.to_owned(), serde_json::json!({}), vec![])]
        );
        assert_eq!(stage_names(&dump, id), ["full"]);
    }
    // the cut's own class is an entry with no MeatClass; the other class selects by its MeatClass
    let thin = selectors(&dump, "meat_thin_beef");
    assert_eq!(thin[0].1, serde_json::json!({ "Class": "Thin", "MeatClass": "Beef" }));
    assert_eq!(thin[1].2, ["MeatClass"]);
    assert_eq!(selectors(&dump, "meat_thick_beef").len(), 1);
    // a grill side (a slab or a piece of its class) is the item of that side laid off its dish
    for (id, class) in [
        ("mushroom_slice", "Mushroom"),
        ("morsel_garlic", "Garlic"),
        ("morsel_leaf", "Kimchi"),
    ] {
        for recipe in ["Slab", "Piece"] {
            let side = selectors(&dump, id);
            assert!(
                side.iter()
                    .any(|s| s.0 == recipe && s.1 == serde_json::json!({ "Class": class }) && s.2.is_empty()),
                "{id} has no {recipe} of Class {class}"
            );
        }
    }
    // a beer with no FoodItem is the beer glass, and so is a glass of any FoodItem that is not Somaek; a plate of a
    // FoodItem that is no Plated key is the Default's; each fallback is the recipe's selector with no attributes
    let beer = selectors(&dump, "beer_glass");
    assert!(beer.iter().any(|s| s.2 == ["FoodItem"]));
    let bare = |list: &[(String, Value, Vec<String>)], recipe: &str| {
        list.iter()
            .filter(|s| s.0 == recipe && s.1 == serde_json::json!({}) && s.2.is_empty())
            .count()
    };
    assert_eq!(bare(&beer, "BeerGlass"), 1);
    assert_eq!(bare(&selectors(&dump, "plated_default"), "Plate"), 1);
    assert_eq!(bare(&selectors(&dump, "plated_hotteok"), "Plate"), 0);
}
