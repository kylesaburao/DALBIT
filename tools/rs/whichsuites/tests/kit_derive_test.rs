//! kitmap's derivation inside Kit for docs/BUILDER.md "Heavy runs" item 3a: a value Kit computes from Kit.Display
//! depends on the keys it indexes, through an alias (one bound beside other values on its line included) or a loop
//! over a Kit list of strings, so a new key nothing indexes reaches none of them; a block a statement iterates stays
//! whole. Each test is named for the failure it catches.
//! Run: tools/rs/check.sh (cargo test -p whichsuites --test kit_derive_test)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use whichsuites::kitmap::{self, KitChange};
use whichsuites::patterns::Patterns;

const KIT: &str = "local Kit = {}
Kit.Display = {
\tA = 1,
\tB = 2,
}
Kit.Spacing = {
\t\"A\", -- a listed key
}
function Kit.spacing(t)
\tfor _, name in Kit.Spacing do
\t\tt[name] = Kit.Display[name]
\tend
\treturn t
end
Kit.Note = {
\tLine = 1,
}
do
\tlocal scale, Dp = 2, Kit.Display
\tKit.Note.Px = Dp.B * scale
end
return Kit
";
/// A statement that iterates Kit.Display, for the fixture's Kit.
const ITERATES: &str = "Kit.Copy = {}
do
\tlocal D = Kit.Display
\tfor k, v in pairs(D) do
\t\tKit.Copy[k] = v
\tend
end
return Kit
";

/// The fixture Kit's 1-based line holding `needle`.
fn line_of(text: &str, needle: &str) -> usize {
    text.split('\n').position(|l| l.contains(needle)).unwrap() + 1
}

/// `key = 3` added to Kit.Display in `kit`.
fn add_key(kit: &str, key: &str) -> KitChange {
    let p = Patterns::new().unwrap();
    let at = line_of(kit, "\tB = 2,");
    let new_text = kit.replacen("\tB = 2,\n", &format!("\tB = 2,\n\t{key} = 3,\n"), 1);
    kitmap::file_change(&p, kit, &new_text, &[(at, 0)], &[(at + 1, 1)])
}

/// The value on the line holding `needle` edited in place.
fn edit(kit: &str, needle: &str) -> KitChange {
    let p = Patterns::new().unwrap();
    let at = line_of(kit, needle);
    kitmap::file_change(&p, kit, kit, &[(at, 1)], &[(at, 1)])
}

#[test]
fn a_new_display_key_reaches_no_value_that_indexes_other_keys() {
    let change = add_key(KIT, "C");
    assert_eq!(change.sections.iter().collect::<Vec<_>>(), ["Display.C"]);
    assert!(
        change.derived_sections.is_empty(),
        "the list loop or the alias beside another value read Display whole: {change:?}"
    );
}

#[test]
fn an_indexed_key_reaches_what_indexes_it() {
    let listed = edit(KIT, "A = 1");
    assert!(
        listed.derived_sections.contains("spacing"),
        "the list loop's key: {listed:?}"
    );
    assert!(!listed.derived_sections.contains("Note.Px"), "{listed:?}");
    let aliased = edit(KIT, "B = 2");
    assert!(
        aliased.derived_sections.contains("Note.Px"),
        "the alias's key: {aliased:?}"
    );
    assert!(!aliased.derived_sections.contains("spacing"), "{aliased:?}");
    let list = edit(KIT, "\"A\", --");
    assert!(list.derived_sections.contains("spacing"), "the list itself: {list:?}");
}

#[test]
fn a_display_a_statement_iterates_stays_whole() {
    let kit = KIT.replacen("return Kit\n", ITERATES, 1);
    let change = add_key(&kit, "C");
    assert!(change.derived_sections.contains("Copy"), "{change:?}");
    let two_lists = KIT.replacen("return Kit\n", "Kit.Spacing[2] = \"B\"\nreturn Kit\n", 1);
    let change = add_key(&two_lists, "C");
    assert!(
        change.derived_sections.contains("spacing"),
        "a list written twice was taken as its first statement's strings: {change:?}"
    );
}
