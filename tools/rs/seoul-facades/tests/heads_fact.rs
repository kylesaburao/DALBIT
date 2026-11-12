//! The heads' source (brief 64 item 34.5, `game::ground::places::below_heads`): Below's heads fact joined with the
//! Towers section's own fields gives GUST's and SKY GATE's `BelowHeads` rows as today's committed Towers page holds
//! them but for the service door (Below's lift door, its width about its middle), and NEEDLE's with its moved shaft;
//! another schema is refused.
//!
//! `cargo test -p seoul-facades --test heads_fact`
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use luaupage::{Value, read_tree};
use seoul_facades::game::ground::places::{self, BELOW_SCHEMA, below_fact, heads_table, parse_fact};

/// The repo's root, from this crate.
fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// A list's items.
fn list(v: &Value) -> &[Value] {
    match v {
        Value::List(items) => items,
        _ => panic!("not a list"),
    }
}

/// A number's value.
fn num(v: &Value) -> f64 {
    match v {
        Value::Number(n) => n.value(),
        _ => panic!("not a number"),
    }
}

/// A table's entry `k`.
fn get<'a>(v: &'a Value, k: &str) -> &'a Value {
    v.as_map().unwrap().get(k).unwrap_or_else(|| panic!("no {k}"))
}

#[test]
fn the_heads_are_belows_fact_with_the_towers_own_fields() {
    let built = heads_table(&below_fact(&repo()).unwrap()).unwrap();
    let page = read_tree(&repo().join("studio/context/SeoulPlanTowers.luau")).unwrap();
    let kept = get(&page, places::key::BELOW_HEADS);
    for tower in ["Gust", "SkyGate"] {
        let (b, k) = (get(&built, tower), get(kept, tower));
        for part in ["z", "stair", "landing"] {
            assert_eq!(get(b, part), get(k, part), "{tower}.{part}");
        }
        for field in ["poly", "doorX", "face", "wallT"] {
            assert_eq!(
                get(get(b, "shaft"), field),
                get(get(k, "shaft"), field),
                "{tower}.shaft.{field}"
            );
        }
    }
    let needle = get(get(&built, "Needle"), "shaft");
    let first = &list(get(needle, "poly"))[0];
    assert_eq!(num(get(first, "x")), 2007.567, "NEEDLE's shaft behind its north door");
}

#[test]
fn the_service_door_is_belows_lift_door() {
    let fact = below_fact(&repo()).unwrap();
    let built = heads_table(&fact).unwrap();
    for (tower, below) in &fact.towers {
        let door = list(get(get(get(&built, tower), "shaft"), "door"));
        let xy = |p: &Value| [num(get(p, "x")), num(get(p, "y"))];
        let (a, b) = (xy(&door[0]), xy(&door[1]));
        let width = (b[0] - a[0]).hypot(b[1] - a[1]);
        assert!((width - below.shaft.door_w).abs() < 1e-3, "{tower}: door {width}");
        assert!(
            ((a[1] + b[1]) / 2.0 - below.shaft.door_mid).abs() < 1e-3,
            "{tower}: door middle"
        );
    }
}

#[test]
fn another_schema_is_refused() {
    let text = std::fs::read_to_string(repo().join(places::BELOW_FACT)).unwrap();
    let other = text.replacen(&format!("\"schema\": {BELOW_SCHEMA}"), "\"schema\": 2", 1);
    assert!(parse_fact(&other, "fixture").is_err());
}
