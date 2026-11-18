//! A Kit sibling module's changed lines map to the Kit sections it writes, in both forms a sibling takes: the Palette
//! layout (a module of its own whose `Kit.<Section>` heads sit at column 0) and a function Kit calls
//! (`return function(Kit, Plan) ... end`, its heads one indent in). Each form's edit of a value lists that section and
//! key and no others, and never falls back to every suite that takes Kit. Each test is named for the failure it catches.
//! Run: tools/rs/check.sh (cargo test -p whichsuites --test kit_sibling_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use whichsuites::kitmap::{self, KitChange};
use whichsuites::patterns::Patterns;

/// A Palette-layout sibling: its own table of Kit sections, heads at column 0.
const MODULE_FORM: &str = "--!strict
-- Kit.HallGear and Kit.Store's values
local Kit = {}
Kit.HallGear = {
\tWidth = 2,
\tDepth = 3,
}
Kit.Store = {
\tShelves = 4,
}
Kit.Store.Span = Kit.HallGear.Width * 2
return Kit
";

/// A sibling Kit calls with itself and Plan: the same sections, heads one indent in.
const FUNCTION_FORM: &str = "--!strict
-- Kit.Food and Kit.Npc's values
return function(Kit, Plan)
\tKit.Food = {
\t\tPrice = 3,
\t\tPlates = 2,
\t}
\tKit.Npc = {
\t\tSpeed = 5,
\t}
\tKit.Npc.Reach = Kit.Food.Price * 2
end
";

/// The 1-based line holding `needle`.
fn line_of(text: &str, needle: &str) -> usize {
    text.split('\n').position(|l| l.contains(needle)).unwrap() + 1
}

/// The value on the line holding `needle` edited in place.
fn edit(text: &str, needle: &str) -> KitChange {
    let p = Patterns::new().unwrap();
    let at = line_of(text, needle);
    kitmap::file_change(&p, text, text, &[(at, 1)], &[(at, 1)])
}

/// The set's items, in order.
fn listed(set: &std::collections::BTreeSet<String>) -> Vec<&str> {
    set.iter().map(String::as_str).collect()
}

#[test]
fn a_module_form_sibling_maps_to_its_sections() {
    let change = edit(MODULE_FORM, "Depth = 3");
    assert!(!change.every, "fell back to every suite: {change:?}");
    assert_eq!(listed(&change.blocks), ["HallGear"], "{change:?}");
    assert_eq!(listed(&change.sections), ["HallGear.Depth"], "{change:?}");
    let read = edit(MODULE_FORM, "Width = 2");
    assert!(
        read.derived_sections.contains("Store.Span"),
        "a value computed from it: {read:?}"
    );
}

#[test]
fn a_function_form_sibling_maps_to_its_sections() {
    let change = edit(FUNCTION_FORM, "Plates = 2");
    assert!(!change.every, "fell back to every suite: {change:?}");
    assert_eq!(listed(&change.blocks), ["Food"], "{change:?}");
    assert_eq!(listed(&change.sections), ["Food.Plates"], "{change:?}");
    let read = edit(FUNCTION_FORM, "Price = 3");
    assert!(
        read.derived_sections.contains("Npc.Reach"),
        "a value computed from it: {read:?}"
    );
}

#[test]
fn a_function_form_sibling_lists_its_blocks() {
    let p = Patterns::new().unwrap();
    let names: Vec<String> = kitmap::block_names(&p, FUNCTION_FORM).into_iter().collect();
    assert_eq!(names, ["Food", "Npc"]);
}
