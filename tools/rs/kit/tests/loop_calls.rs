//! A Luau function a loop calls marks only what its body does through the arguments it can follow; an argument it
//! can't follow (a string the loop builds) escapes alone. And `Kit::keys` lists a table's keys, Kit's own on the empty
//! path.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use kit::{Key, KitError};
use support::{load, module};

/// Kit's prompts as `Kit.Celeb.Prompts` holds them, with a table beside them that no loop writes.
const PROMPTS: &str = "Kit.P = { order = { \"a\", \"b\" }, a = { key = \"F\" }, b = { key = \"G\" }, Deep = { x = 1 } }
Kit.Other = { y = 2 }";

fn not_static<T: std::fmt::Debug>(r: Result<T, KitError>) -> bool {
    matches!(r, Err(KitError::NotStatic { .. }))
}

#[test]
fn a_call_writing_only_a_local_table_marks_no_kit_value() {
    let body = format!(
        "{PROMPTS}
do
\tlocal taken = {{}}
\tlocal function claim(key, who)
\t\tassert(taken[key] == nil, who .. \": key \" .. key .. \" is also \" .. tostring(taken[key]))
\t\ttaken[key] = who
\tend
\tfor _, action in Kit.P.order do
\t\tclaim(Kit.P[action].key, \"Kit.P.\" .. action)
\tend
end"
    );
    let kit = load("call-local", &module(&body)).unwrap();
    assert_eq!(kit.number(&["P", "Deep", "x"]).unwrap(), 1.0);
    assert_eq!(kit.str(&["P", "a", "key"]).unwrap(), "F");
    assert!(kit.table(&["P"]).is_ok(), "the loop only reads Kit.P");
}

#[test]
fn a_call_writing_through_a_followed_argument_marks_it() {
    let body = format!(
        "{PROMPTS}
local function set(t, who)
\tt.x = who
end
for _, n in {{ \"a\" }} do
\tset(Kit.P.Deep, \"w\" .. n)
end"
    );
    let kit = load("call-writes-arg", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["P", "Deep", "x"])));
    assert_eq!(kit.number(&["Other", "y"]).unwrap(), 2.0);
}

#[test]
fn an_argument_it_cant_follow_escapes_with_the_kit_tables_it_holds() {
    let body = format!(
        "{PROMPTS}
local function set(list, who)
\tlist[1].x = who
end
for _, n in {{ \"a\" }} do
\tset({{ Kit.P.Deep }}, \"w\" .. n)
end"
    );
    let kit = load("call-unfollowed-arg", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["P", "Deep", "x"])));
    assert_eq!(kit.number(&["Other", "y"]).unwrap(), 2.0);
}

#[test]
fn a_call_storing_a_followed_argument_marks_it() {
    let body = format!(
        "{PROMPTS}
local function keep(t, who)
\tKit.Kept = t
end
for _, n in {{ \"a\" }} do
\tkeep(Kit.P.Deep, \"w\" .. n)
end
Kit.Kept.x = 3"
    );
    let kit = load("call-stores-arg", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["P", "Deep", "x"])));
}

#[test]
fn a_second_call_in_one_reading_lets_its_arguments_escape() {
    let body = format!(
        "{PROMPTS}
local function set(t, who)
\tt.x = who
end
for _, n in {{ \"a\" }} do
\tset(Kit.P.Deep, \"w\" .. n)
\tset(Kit.Other, \"v\" .. n)
end"
    );
    let kit = load("call-twice", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["P", "Deep", "x"])));
    assert!(
        not_static(kit.value(&["Other", "y"])),
        "the second call's table escapes"
    );
}

#[test]
fn arguments_past_the_parameters_or_after_a_spread_escape() {
    let extra = format!(
        "{PROMPTS}
local function one(who) end
for _, n in {{ \"a\" }} do
\tone(\"w\" .. n, Kit.P.Deep)
end"
    );
    let kit = load("call-extra", &module(&extra)).unwrap();
    assert!(not_static(kit.value(&["P", "Deep", "x"])));
    let spread = format!(
        "{PROMPTS}
local function two(t, who) end
for _, n in {{ \"a\" }} do
\ttwo(Kit.P.Deep, mystery())
end"
    );
    let kit = load("call-spread", &module(&spread)).unwrap();
    assert!(not_static(kit.value(&["P", "Deep", "x"])));
}

#[test]
fn a_call_reaching_a_function_that_writes_kit_marks_it() {
    let body = format!(
        "{PROMPTS}
local D = Kit.Other
local function inner(k, v)
\tKit.P.Deep.x = v
\tD[k] = v
end
local function outer(key, who)
\tinner(key, who)
end
for _, action in Kit.P.order do
\touter(Kit.P[action].key, \"Kit.P.\" .. action)
end"
    );
    let kit = load("call-inner", &module(&body)).unwrap();
    assert!(not_static(kit.value(&["P", "Deep", "x"])), "written through Kit");
    assert!(
        not_static(kit.keys(&["Other"])),
        "written through a local naming a Kit table"
    );
    assert_eq!(kit.str(&["P", "a", "key"]).unwrap(), "F");
}

#[test]
fn keys_lists_a_tables_keys_and_kits_own() {
    let body = format!(
        "{PROMPTS}
for _, n in {{ \"a\" }} do
\tKit.P.Deep.x = n
end"
    );
    let kit = load("keys", &module(&body)).unwrap();
    let top: Vec<Key> = ["Other", "P", "Palette"].map(|n| Key::Name(n.into())).into();
    assert_eq!(kit.keys(&[]).unwrap(), top);
    assert!(not_static(kit.value(&["P", "Deep", "x"])));
    assert_eq!(
        kit.keys(&["P", "Deep"]).unwrap(),
        vec![Key::Name("x".into())],
        "a key whose value is known only when Kit runs is listed"
    );
    assert_eq!(kit.keys(&["P", "order"]).unwrap(), vec![Key::Index(1), Key::Index(2)]);
    assert!(matches!(
        kit.keys(&["Other", "y"]),
        Err(KitError::WrongType { expected: "table", .. })
    ));
    let dynamic = format!(
        "{PROMPTS}
for _, n in mystery() do
\tKit.Other[n] = 1
end"
    );
    let kit = load("keys-dynamic", &module(&dynamic)).unwrap();
    assert!(not_static(kit.keys(&["Other"])), "a key kit can't name");
}
