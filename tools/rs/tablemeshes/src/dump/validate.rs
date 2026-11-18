//! The dump's checks (run on every dump, pure on the parsed JSON): the shape the Blender side and the runtime rely on.
//!
//! Per item: at least one stage; stage names are lowercase alphanumerics and unique; a counted stage list (a prefix and
//! the count left) runs strictly down by one to 0 and carries its count (or, for fill and shots, a fraction falling
//! from 1 to 0) as `value`; a held item's last stage (no bites left) has no pieces and every other stage has some; an
//! item whose `levelShown` is false (the stew pot) shows the same parts at every stage; every piece has its fields.
//! Every item has at least one selector (`{recipe, attrs, absent}`: attribute values are text, numbers or booleans,
//! absent names text) and no two items carry the same one, since an entry that two items match alike gets neither
//! (the runtime's `FoodMeshRules.itemFor`).

use std::collections::BTreeMap;

use serde_json::Value;

use super::canon;

/// The stage prefixes whose `value` is a fill fraction (the count left is its numeral).
pub const FRACTION_PREFIXES: [&str; 2] = ["fill", "shots"];
/// The stage name of a held item with no bites left.
pub const GONE_PREFIX: &str = "b";
/// The keys every piece carries.
pub const PIECE_KEYS: [&str; 9] = [
    "name", "path", "class", "shape", "size", "cf", "finish", "resolved", "attrs",
];
/// Between the parts of a selector's identity (never in a recipe, an attribute name or a value).
const SELECTOR_SEP: char = '\u{1}';

/// A stage name split into its letters and the count after them: `p6` is (`p`, 6); `raw` has none.
#[must_use]
pub fn split_name(name: &str) -> (&str, Option<u32>) {
    let digits_at = name.find(|c: char| c.is_ascii_digit()).unwrap_or(name.len());
    let (prefix, digits) = name.split_at(digits_at);
    (prefix, digits.parse().ok())
}

fn is_stage_name(name: &str) -> bool {
    !name.is_empty()
        && name.starts_with(|c: char| c.is_ascii_lowercase())
        && name.chars().all(|c| c.is_ascii_lowercase() || c.is_ascii_digit())
}

fn check_counted(id: &str, stages: &[Value], held: bool, problems: &mut Vec<String>) {
    let names: Vec<&str> = stages.iter().map(|s| s["name"].as_str().unwrap_or("")).collect();
    let split: Vec<(&str, Option<u32>)> = names.iter().map(|n| split_name(n)).collect();
    if split.iter().all(|(_, n)| n.is_none()) {
        if stages.len() != 1 {
            problems.push(format!("{id}: {} uncounted stages, expected one", stages.len()));
        }
        return;
    }
    let prefix = split[0].0;
    if split.iter().any(|(p, n)| *p != prefix || n.is_none()) {
        problems.push(format!("{id}: stage names {names:?} are not one prefix and a count"));
        return;
    }
    let counts: Vec<u32> = split.iter().filter_map(|(_, n)| *n).collect();
    let last = counts.len() - 1;
    let falls = counts.windows(2).all(|w| w[0] == w[1] + 1);
    if !falls || counts[last] != 0 {
        problems.push(format!("{id}: stage counts {counts:?} do not fall by one to 0"));
    }
    let values: Vec<f64> = stages.iter().filter_map(|s| s["value"].as_f64()).collect();
    if values.len() != stages.len() {
        problems.push(format!("{id}: a stage has no numeric value"));
    } else if FRACTION_PREFIXES.contains(&prefix) {
        let down = values.windows(2).all(|w| w[0] > w[1]);
        if !down || (values[0] - 1.0).abs() > 1e-9 || values[last].abs() > 1e-9 {
            problems.push(format!("{id}: fill values {values:?} do not fall from 1 to 0"));
        }
    } else if values
        .iter()
        .zip(&counts)
        .any(|(v, c)| (v - f64::from(*c)).abs() > 1e-9)
    {
        problems.push(format!(
            "{id}: stage values {values:?} differ from the counts in their names"
        ));
    }
    if held {
        if prefix != GONE_PREFIX {
            problems.push(format!("{id}: a held item's stages are b<bites left>, not {prefix}"));
        }
        for (i, stage) in stages.iter().enumerate() {
            let empty = stage["pieces"].as_array().is_some_and(Vec::is_empty);
            if (i == last) != empty {
                problems.push(format!(
                    "{id}: stage {} must be {} of pieces",
                    names[i],
                    if i == last { "empty" } else { "made" }
                ));
            }
        }
    }
}

fn check_pieces(id: &str, stage: &Value, problems: &mut Vec<String>) {
    let name = stage["name"].as_str().unwrap_or("?");
    let Some(pieces) = stage["pieces"].as_array() else {
        problems.push(format!("{id}/{name}: pieces is not a list"));
        return;
    };
    for piece in pieces {
        for key in PIECE_KEYS {
            if piece.get(key).is_none() {
                problems.push(format!("{id}/{name}: a piece has no {key}"));
            }
        }
        if piece["size"].as_array().is_none_or(|a| a.len() != 3) {
            problems.push(format!("{id}/{name}: a piece's size is not three numbers"));
        }
    }
}

/// A selector's identity: its recipe, its attributes and its sorted absent names, or why it is not one.
fn selector_key(selector: &Value) -> Result<String, String> {
    let recipe = selector["recipe"]
        .as_str()
        .filter(|r| !r.is_empty())
        .ok_or("a selector has no recipe")?;
    let attrs = selector["attrs"]
        .as_object()
        .ok_or("a selector's attrs is not an object")?;
    if let Some((name, _)) = attrs
        .iter()
        .find(|(_, v)| !(v.is_string() || v.is_number() || v.is_boolean()))
    {
        return Err(format!(
            "a selector's attribute {name} is not text, a number or a boolean"
        ));
    }
    let mut absent: Vec<&str> = Vec::new();
    for name in selector["absent"]
        .as_array()
        .ok_or("a selector's absent is not a list")?
    {
        absent.push(name.as_str().ok_or("a selector's absent holds a non-name")?);
    }
    absent.sort_unstable();
    let attrs_text = canon::write(&selector["attrs"])?;
    Ok(format!(
        "{recipe}{SELECTOR_SEP}{attrs_text}{SELECTOR_SEP}{}",
        absent.join(&SELECTOR_SEP.to_string())
    ))
}

/// The item's selectors checked, each recorded under its identity in `seen` (the item that holds it first).
fn check_select<'a>(id: &'a str, item: &Value, seen: &mut BTreeMap<String, &'a str>, problems: &mut Vec<String>) {
    let Some(list) = item["select"].as_array().filter(|l| !l.is_empty()) else {
        problems.push(format!("{id}: no selector"));
        return;
    };
    for selector in list {
        match selector_key(selector) {
            Err(why) => problems.push(format!("{id}: {why}")),
            Ok(key) => {
                if let Some(first) = seen.insert(key, id).filter(|first| *first != id) {
                    problems.push(format!("{id}: a selector {first} has too"));
                }
            }
        }
    }
}

/// Every problem with the dump, empty when it is sound.
#[must_use]
pub fn check(dump: &Value) -> Vec<String> {
    let mut problems = Vec::new();
    let Some(items) = dump["items"].as_object().filter(|m| !m.is_empty()) else {
        return vec!["no items".to_owned()];
    };
    let mut selectors: BTreeMap<String, &str> = BTreeMap::new();
    for (id, item) in items {
        check_select(id, item, &mut selectors, &mut problems);
        let Some(stages) = item["stages"].as_array().filter(|s| !s.is_empty()) else {
            problems.push(format!("{id}: no stages"));
            continue;
        };
        let names: Vec<&str> = stages.iter().map(|s| s["name"].as_str().unwrap_or("")).collect();
        if let Some(bad) = names.iter().find(|n| !is_stage_name(n)) {
            problems.push(format!("{id}: stage name {bad:?} is not lowercase letters and digits"));
        }
        let mut sorted = names.clone();
        sorted.sort_unstable();
        sorted.dedup();
        if sorted.len() != names.len() {
            problems.push(format!("{id}: stage names {names:?} repeat"));
        }
        let held = item["held"].as_bool() == Some(true);
        check_counted(id, stages, held, &mut problems);
        for stage in stages {
            check_pieces(id, stage, &mut problems);
        }
        if item["levelShown"].as_bool() == Some(false) && stages.iter().any(|s| s["pieces"] != stages[0]["pieces"]) {
            problems.push(format!(
                "{id}: it shows no level, so every stage should be the same parts"
            ));
        }
    }
    problems
}

/// (items, stages, pieces) in the dump.
#[must_use]
pub fn counts(dump: &Value) -> (usize, usize, usize) {
    let mut totals = (0, 0, 0);
    for item in dump["items"].as_object().into_iter().flat_map(|m| m.values()) {
        totals.0 += 1;
        for stage in item["stages"].as_array().into_iter().flatten() {
            totals.1 += 1;
            totals.2 += stage["pieces"].as_array().map_or(0, Vec::len);
        }
    }
    totals
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn piece() -> Value {
        json!({ "name": "A", "path": [], "class": "Part", "shape": "Block", "size": [1, 1, 1], "cf": {},
                "finish": null, "resolved": {}, "attrs": {} })
    }

    fn stage(name: &str, value: f64, pieces: &[Value]) -> Value {
        json!({ "name": name, "value": value, "driver": {}, "pieces": pieces })
    }

    fn item(stages: Vec<Value>, held: bool, level_shown: bool) -> Value {
        json!({ "items": { "x": { "select": [selector("R", json!({}), &[])], "stages": stages, "held": held,
                                  "levelShown": level_shown } } })
    }

    fn selector(recipe: &str, attrs: Value, absent: &[&str]) -> Value {
        json!({ "recipe": recipe, "attrs": attrs, "absent": absent })
    }

    fn with_selectors(first: Vec<Value>, second: Vec<Value>) -> Value {
        let stages = vec![stage("full", 1.0, &[piece()])];
        json!({ "items": {
            "a": { "select": first, "stages": stages, "held": false, "levelShown": true },
            "b": { "select": second, "stages": stages, "held": false, "levelShown": true } } })
    }

    #[test]
    fn names_split_into_letters_and_a_count() {
        assert_eq!(split_name("p6"), ("p", Some(6)));
        assert_eq!(split_name("shots10"), ("shots", Some(10)));
        assert_eq!(split_name("raw"), ("raw", None));
    }

    #[test]
    fn a_counted_dish_falls_to_zero() {
        let p = piece();
        let ok = item(
            vec![
                stage("p2", 2.0, std::slice::from_ref(&p)),
                stage("p1", 1.0, std::slice::from_ref(&p)),
                stage("p0", 0.0, std::slice::from_ref(&p)),
            ],
            false,
            true,
        );
        assert!(check(&ok).is_empty());
        let skips = item(
            vec![
                stage("p3", 3.0, std::slice::from_ref(&p)),
                stage("p1", 1.0, std::slice::from_ref(&p)),
                stage("p0", 0.0, std::slice::from_ref(&p)),
            ],
            false,
            true,
        );
        assert!(check(&skips).iter().any(|m| m.contains("fall by one")));
        let no_zero = item(
            vec![stage("p2", 2.0, std::slice::from_ref(&p)), stage("p1", 1.0, &[p])],
            false,
            true,
        );
        assert!(!check(&no_zero).is_empty());
    }

    #[test]
    fn fills_fall_from_one_to_zero() {
        let p = piece();
        let ok = item(
            vec![
                stage("fill2", 1.0, std::slice::from_ref(&p)),
                stage("fill1", 0.5, std::slice::from_ref(&p)),
                stage("fill0", 0.0, std::slice::from_ref(&p)),
            ],
            false,
            true,
        );
        assert!(check(&ok).is_empty());
        let wrong = item(
            vec![stage("fill1", 1.0, std::slice::from_ref(&p)), stage("fill0", 0.5, &[p])],
            false,
            true,
        );
        assert!(!check(&wrong).is_empty());
    }

    #[test]
    fn a_held_items_gone_stage_alone_is_empty() {
        let p = piece();
        let ok = item(
            vec![
                stage("b2", 2.0, std::slice::from_ref(&p)),
                stage("b1", 1.0, std::slice::from_ref(&p)),
                stage("b0", 0.0, &[]),
            ],
            true,
            true,
        );
        assert!(check(&ok).is_empty());
        let kept = item(
            vec![
                stage("b1", 1.0, std::slice::from_ref(&p)),
                stage("b0", 0.0, std::slice::from_ref(&p)),
            ],
            true,
            true,
        );
        assert!(check(&kept).iter().any(|m| m.contains("b0")));
        let early = item(vec![stage("b1", 1.0, &[]), stage("b0", 0.0, &[])], true, true);
        assert!(check(&early).iter().any(|m| m.contains("b1")));
    }

    #[test]
    fn an_item_with_no_level_repeats_its_parts() {
        let p = piece();
        let q = json!({ "name": "B", "path": [], "class": "Part", "shape": "Block", "size": [1, 1, 1], "cf": {},
                        "finish": null, "resolved": {}, "attrs": {} });
        let same = item(
            vec![
                stage("s1", 1.0, std::slice::from_ref(&p)),
                stage("s0", 0.0, std::slice::from_ref(&p)),
            ],
            false,
            false,
        );
        assert!(check(&same).is_empty());
        let differs = item(vec![stage("s1", 1.0, &[p]), stage("s0", 0.0, &[q])], false, false);
        assert!(check(&differs).iter().any(|m| m.contains("same parts")));
    }

    #[test]
    fn names_are_lowercase_alphanumerics_and_unique() {
        let p = piece();
        let bad = item(vec![stage("Raw", 1.0, std::slice::from_ref(&p))], false, true);
        assert!(check(&bad).iter().any(|m| m.contains("lowercase")));
        let twice = item(
            vec![stage("full", 1.0, std::slice::from_ref(&p)), stage("full", 1.0, &[p])],
            false,
            true,
        );
        assert!(check(&twice).iter().any(|m| m.contains("repeat")));
    }

    #[test]
    fn an_item_has_selectors_of_text_number_or_boolean_attributes() {
        let ok = with_selectors(
            vec![selector(
                "Banchan",
                json!({ "Food": 1, "Held": false, "Class": "Thin" }),
                &["Seed"],
            )],
            vec![selector("Banchan", json!({ "Food": 2 }), &[])],
        );
        assert!(check(&ok).is_empty());
        let none = with_selectors(vec![], vec![selector("R", json!({}), &[])]);
        assert!(check(&none).iter().any(|m| m.starts_with("a: no selector")));
        let nested = with_selectors(
            vec![selector("R", json!({ "Pivot": [1, 2] }), &[])],
            vec![selector("S", json!({}), &[])],
        );
        assert!(check(&nested).iter().any(|m| m.contains("Pivot")));
        let nameless = with_selectors(vec![selector("", json!({}), &[])], vec![selector("S", json!({}), &[])]);
        assert!(check(&nameless).iter().any(|m| m.contains("no recipe")));
    }

    #[test]
    fn two_items_with_one_selector_are_refused_whatever_the_order_of_absent_names() {
        let same = with_selectors(
            vec![selector("R", json!({ "A": 1 }), &["X", "Y"])],
            vec![selector("R", json!({ "A": 1 }), &["Y", "X"])],
        );
        assert!(check(&same).iter().any(|m| m.starts_with("b: a selector a has too")));
        let differs = with_selectors(
            vec![selector("R", json!({ "A": 1 }), &[])],
            vec![selector("R", json!({ "A": 1 }), &["Y"])],
        );
        assert!(check(&differs).is_empty());
        let repeated = with_selectors(
            vec![selector("R", json!({}), &[]), selector("R", json!({}), &[])],
            vec![selector("S", json!({}), &[])],
        );
        assert!(
            check(&repeated).is_empty(),
            "an item repeating its own selector is no tie"
        );
    }

    #[test]
    fn counts_total_the_dump() {
        let p = piece();
        let dump = item(vec![stage("full", 1.0, &[p.clone(), p])], false, true);
        assert_eq!(counts(&dump), (1, 1, 2));
    }
}
