//! Traced code that may run more than once reads what its later statements stored, and a write or call through a
//! value known only when Kit runs reaches everything that value may be: what a table's entries and its own taint may
//! hold, and what a field or local held before a trace overwrote it. A table read but never written through stays
//! static. Run: `cargo test -p kit --test rewalk` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use kit::{Kit, KitError};
use support::{load, module};

/// A walked table with known keys, a table `U` that a keyed loop stores, and a target `F` whose fields it replaces.
const SHAPE: &str = "Kit.SIG = { a = 1, b = 2 }
Kit.U = { x = 1 }
Kit.F = { a = { x = 0 }, b = { x = 0 } }
";

/// A keyed loop storing `U` into each of `F`'s fields.
const STORE: &str = "for name, v in Kit.SIG do
\tKit.F[name] = Kit.U
end
";

fn kit(name: &str, body: &str) -> Kit {
    load(name, &module(&format!("{SHAPE}{body}"))).unwrap()
}

fn not_static(r: Result<f64, KitError>) -> bool {
    matches!(r, Err(KitError::NotStatic { .. }))
}

#[test]
fn a_loop_writes_through_what_its_earlier_iteration_stored() {
    let body = "for name, v in Kit.SIG do
\tKit.F.a.x = 9
\tKit.F.b.x = 9
\tKit.F[name] = Kit.U
end";
    let kit = kit("rewalk-wrap", body);
    assert!(
        not_static(kit.number(&["U", "x"])),
        "the second iteration writes through the U the first stored"
    );
}

#[test]
fn a_write_through_a_loop_variable_reaches_unknown_entries() {
    let body = format!("{STORE}for _, f in Kit.F do\n\tf.x = 9\nend");
    let kit = kit("rewalk-entries", &body);
    assert!(not_static(kit.number(&["U", "x"])), "F's entries may be U");
}

#[test]
fn a_write_through_a_loop_variable_reaches_what_the_table_s_taint_may_hold() {
    let body = "Kit.G = {}
Kit.G[mystery()] = Kit.U
for _, g in Kit.G do
\tg.x = 9
end";
    let kit_keyed = kit("rewalk-taint", body);
    assert!(
        not_static(kit_keyed.number(&["U", "x"])),
        "G holds U under a key known only when Kit runs"
    );
    let looped = "Kit.T = {}
for _, k in Kit.SIG do
\tKit.T[k] = Kit.U
end
Kit.U.x = 1
for _, f in Kit.T do
\tf.x = 9
end";
    let kit_looped = kit("rewalk-taint-loop", looped);
    assert!(
        not_static(kit_looped.number(&["U", "x"])),
        "a loop stored U in T, and U.x assigned again after it is still written through T"
    );
}

#[test]
fn a_replay_reaches_what_an_overwritten_field_or_local_held() {
    let field = format!("{STORE}if mystery() then\n\tKit.F.a = 5\nend\nKit.F.a.x = 9");
    let kit_field = kit("rewalk-field", &field);
    assert!(
        not_static(kit_field.number(&["U", "x"])),
        "F.a may still be the U the loop stored"
    );
    let local = format!("{STORE}local fa = Kit.F.a\nif mystery() then\n\tfa = 5\nend\nfa.x = 9");
    let kit_local = kit("rewalk-local", &local);
    assert!(
        not_static(kit_local.number(&["U", "x"])),
        "fa may still be the U the loop stored"
    );
    let func = "local function f()
\tKit.U.x = 9
end
Kit.H = { f = f }
if mystery() then
\tKit.H.f = 5
end
Kit.H.f()";
    let kit_func = kit("rewalk-func", func);
    assert!(
        not_static(kit_func.number(&["U", "x"])),
        "H.f may still be f, which writes U"
    );
}

#[test]
fn what_traced_code_only_reads_or_stores_stays_static() {
    let read = "for name, v in Kit.SIG do
\tlocal y = Kit.F.a.x + Kit.U.x + v
end";
    let kit_read = kit("rewalk-read", read);
    assert_eq!(
        kit_read.number(&["F", "a", "x"]).unwrap(),
        0.0,
        "a loop that only reads F"
    );
    assert_eq!(kit_read.number(&["U", "x"]).unwrap(), 1.0);
    let stored = kit("rewalk-stored", STORE);
    assert_eq!(
        stored.number(&["U", "x"]).unwrap(),
        1.0,
        "a keyed store with no write through it"
    );
}

#[test]
fn a_frozen_table_written_through_on_a_later_iteration_stays_static() {
    let body = "Kit.V = table.freeze({ x = 1 })
for name, v in Kit.SIG do
\tKit.F.a.x = 9
\tKit.F[name] = Kit.V
end";
    let kit = kit("rewalk-frozen", body);
    assert_eq!(kit.number(&["V", "x"]).unwrap(), 1.0, "Luau refuses the write");
    assert!(not_static(kit.number(&["F", "a", "x"])));
}
