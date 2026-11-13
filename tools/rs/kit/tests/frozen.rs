//! A table `table.freeze` froze stays static through a later loop that stores, escapes or writes through it (Luau
//! refuses every write to it), while the tables it holds, a clone of it and a table a loop changed before it was frozen
//! are still marked. Run: `cargo test -p kit --test frozen` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use kit::{Kit, KitError};
use support::{load, module};

/// Frames reached through a frozen map by a loop's run-time key, and directly, stored into a kept list in loops (the
/// shape of Kit.Npc.Manners.Crowd over Kit.Frames), and one unfrozen table beside them.
const STORED: &str = "Kit.B = table.freeze({ x = 1 })
Kit.S = table.freeze({ x = 2 })
Kit.U = { x = 3 }
Kit.Frames = table.freeze({ B = Kit.B, S = Kit.S })
Kit.Floors = { One = { frame = \"B\" }, Two = { frame = \"S\" } }
Kit.Crowd = { { frame = Kit.B } }
for _, f in Kit.Floors do
\ttable.insert(Kit.Crowd, { frame = Kit.Frames[f.frame] })
end
for _, n in { 1, 2 } do
\ttable.insert(Kit.Crowd, { frame = Kit.B, other = Kit.U, n = n })
end";

fn number(kit: &Kit, path: &[&str]) -> Result<f64, KitError> {
    kit.number(path)
}

fn not_static(r: Result<f64, KitError>) -> bool {
    matches!(r, Err(KitError::NotStatic { .. }))
}

#[test]
fn a_frozen_table_a_loop_stores_stays_static() {
    let kit = load("frozen-stored", &module(STORED)).unwrap();
    assert_eq!(number(&kit, &["B", "x"]).unwrap(), 1.0);
    assert_eq!(number(&kit, &["S", "x"]).unwrap(), 2.0);
    assert_eq!(number(&kit, &["Frames", "B", "x"]).unwrap(), 1.0);
    assert!(
        not_static(number(&kit, &["U", "x"])),
        "an unfrozen table stored the same way"
    );
    assert!(matches!(kit.value(&["Crowd", "2"]), Err(KitError::NotStatic { .. })));
}

#[test]
fn a_write_through_a_stored_value_still_marks_what_may_change() {
    let body = format!("{STORED}\nfor _, c in Kit.Crowd do\n\tc.other.x = 9\nend");
    let kit = load("frozen-through", &module(&body)).unwrap();
    assert_eq!(number(&kit, &["B", "x"]).unwrap(), 1.0, "Luau refuses the write");
    assert!(not_static(number(&kit, &["U", "x"])));
}

#[test]
fn a_write_through_a_loop_variable_marks_only_the_unfrozen_entries() {
    let body = "Kit.B = table.freeze({ x = 1 })
Kit.U = { x = 2 }
Kit.Map = { B = Kit.B, U = Kit.U }
for _, fr in Kit.Map do
\tfr.x = 9
end";
    let kit = load("frozen-alias", &module(body)).unwrap();
    assert_eq!(number(&kit, &["B", "x"]).unwrap(), 1.0);
    assert!(
        not_static(number(&kit, &["U", "x"])),
        "a write through a value that may be it"
    );
}

#[test]
fn freezing_is_shallow() {
    let body = "Kit.Inner = { y = 1 }
Kit.F = table.freeze({ inner = Kit.Inner, x = 1 })
Kit.Kept = {}
for _, n in { 1, 2 } do
\ttable.insert(Kit.Kept, { f = Kit.F, n = n })
end";
    let kit = load("frozen-shallow", &module(body)).unwrap();
    assert_eq!(number(&kit, &["F", "x"]).unwrap(), 1.0);
    assert!(not_static(number(&kit, &["Inner", "y"])));
    assert!(not_static(number(&kit, &["F", "inner", "y"])));
}

#[test]
fn a_clone_of_a_frozen_table_is_not_frozen() {
    let body = "Kit.B = table.freeze({ x = 1 })
Kit.C = table.clone(Kit.B)
for _, n in { 1, 2 } do
\tKit.C.x = n
end";
    let kit = load("frozen-clone", &module(body)).unwrap();
    assert_eq!(number(&kit, &["B", "x"]).unwrap(), 1.0);
    assert!(not_static(number(&kit, &["C", "x"])));
}

#[test]
fn a_table_a_loop_changed_before_its_freeze_stays_unknown() {
    let body = "local t = { x = 1 }
for _, n in { 1, 2 } do
\tt.x = n
end
Kit.T = table.freeze(t)";
    let kit = load("frozen-after", &module(body)).unwrap();
    assert!(not_static(number(&kit, &["T", "x"])));
}

#[test]
fn a_freeze_inside_a_loop_freezes_nothing() {
    let body = "Kit.T = { x = 1 }
for _, n in { 1, 2 } do
\ttable.freeze(Kit.T)
end
for _, n in { 1, 2 } do
\tKit.T.x = n
end";
    let kit = load("frozen-traced", &module(body)).unwrap();
    assert!(not_static(number(&kit, &["T", "x"])));
}
