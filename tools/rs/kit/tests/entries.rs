//! What traced code marks through a table's entries and its fields: an entry read by a key known only when Kit runs
//! reaches what the table holds, not the table's own keys; a write by such a key marks the table's keys, not the
//! tables it holds; a value stored in a field is marked only by a later call or write through that field. And what
//! still marks: a function literal's read (it may run after later entries are stored), an entry that is its own
//! table, an earlier unknown-key write's values, a write by an unknown key, an escaping table, a known key's write.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use kit::KitError;
use support::{load, module};

/// A table with an entry table, a plain entry, and a table beside it no loop writes.
const TABLES: &str = "Kit.C = { a = { x = 1 }, b = 2 }
Kit.Other = { y = 2 }";

fn not_static<T: std::fmt::Debug>(r: Result<T, KitError>) -> bool {
    matches!(r, Err(KitError::NotStatic { .. }))
}

#[test]
fn an_entry_passed_on_marks_what_the_table_holds_not_its_keys() {
    let body = format!(
        "{TABLES}
for _, k in {{ \"a\" }} do
\tkeep(Kit.C[k])
end
Kit.C.Late = {{ y = 1 }}"
    );
    let kit = load("entry-escapes", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["C", "a", "x"])), "the entry may be changed");
    assert_eq!(kit.number(&["C", "b"]).unwrap(), 2.0, "the table's own keys stay");
    assert_eq!(kit.number(&["C", "Late", "y"]).unwrap(), 1.0);
    assert_eq!(kit.number(&["Other", "y"]).unwrap(), 2.0);
}

#[test]
fn a_loop_storing_entries_by_unknown_keys_leaves_the_stored_tables() {
    let body = "Kit.R = { Cones = { s = 360 }, n = 1 }
Kit.Pub = {}
for name, value in Kit.R do
\tif type(value) ~= \"table\" then
\t\tKit.Pub[\"R_\" .. name] = value
\tend
end";
    let kit = load("store-unknown-key", &module(body)).unwrap();
    assert_eq!(kit.number(&["R", "Cones", "s"]).unwrap(), 360.0);
    assert_eq!(kit.number(&["R", "n"]).unwrap(), 1.0);
    assert!(not_static(kit.keys(&["Pub"])), "the target's keys are unknown");
}

#[test]
fn a_write_through_a_stored_value_marks_what_was_stored() {
    let body = "Kit.R = { Cones = { s = 360 }, n = 1 }
Kit.Pub = {}
for name, value in Kit.R do
\tKit.Pub[\"R_\" .. name] = value
end
Kit.Pub.R_Cones.s = 0";
    let kit = load("store-then-write", &module(body)).unwrap();
    assert!(not_static(kit.value(&["R", "Cones", "s"])));
    let walked = "Kit.R = { Cones = { s = 360 }, n = 1 }
Kit.Pub = {}
for name, value in Kit.R do
\tKit.Pub[\"R_\" .. name] = value
end
for _, v in Kit.Pub do
\tv.s = 0
end";
    let kit = load("store-then-walk", &module(walked)).unwrap();
    assert!(
        not_static(kit.value(&["R", "Cones", "s"])),
        "a later loop writes through the stored entries"
    );
}

#[test]
fn a_function_literal_reads_entries_stored_after_it() {
    let body = "Kit.T = { a = { x = 1 } }
Kit.Fns = {}
for _, k in { \"a\", \"late\" } do
\tKit.Fns[k] = function()
\t\tKit.Kept = Kit.T[k]
\tend
end
Kit.T.late = { x = 1 }
Kit.Fns.late()
Kit.Kept.x = 5";
    let kit = load("deferred-entry", &module(body)).unwrap();
    assert!(
        not_static(kit.value(&["T", "late", "x"])),
        "the function runs after `late` is stored"
    );
}

#[test]
fn an_entry_that_is_its_own_table_marks_it() {
    let body = "Kit.P = { v = 1 }
Kit.P.self = Kit.P
for _, k in { \"self\" } do
\tkeep(Kit.P[k])
end";
    let kit = load("entry-cycle", &module(body)).unwrap();
    assert!(not_static(kit.value(&["P", "v"])));
}

#[test]
fn an_earlier_unknown_key_write_is_reached_through_the_entries() {
    let body = "Kit.Inner = { x = 1 }
Kit.U = {}
Kit.U[mystery()] = Kit.Inner
for _, k in { \"z\" } do
\tkeep(Kit.U[k])
end";
    let kit = load("entry-unknown-key", &module(body)).unwrap();
    assert!(not_static(kit.value(&["Inner", "x"])));
}

#[test]
fn a_write_by_an_unknown_key_marks_the_tables_keys() {
    let body = "Kit.List = { \"a\", \"b\" }
Kit.D = { ax = 1, Held = { q = 1 } }
for _, k in Kit.List do
\tKit.D[k .. \"x\"] = 0
end";
    let kit = load("unknown-key-write", &module(body)).unwrap();
    assert!(not_static(kit.value(&["D", "ax"])));
    assert!(not_static(kit.value(&["D", "Held"])), "the key may be Held");
    assert_eq!(kit.str(&["List", "1"]).unwrap(), "a");
}

#[test]
fn an_escaping_table_is_marked_throughout() {
    let body = format!(
        "{TABLES}
for _, n in {{ \"a\" }} do
\tkeep(Kit.C)
end"
    );
    let kit = load("table-escapes", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["C", "b"])));
    assert!(not_static(kit.value(&["C", "a", "x"])));
    assert_eq!(kit.number(&["Other", "y"]).unwrap(), 2.0);
}

#[test]
fn a_known_keys_write_marks_that_key_alone() {
    let body = format!(
        "{TABLES}
for _, n in {{ \"a\" }} do
\tKit.C.b = n .. \"!\"
end"
    );
    let kit = load("known-key-write", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["C", "b"])));
    assert_eq!(kit.number(&["C", "a", "x"]).unwrap(), 1.0, "a sibling key stays static");
}
