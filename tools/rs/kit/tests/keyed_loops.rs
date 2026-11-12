//! Writes keyed by a loop's key variable mark only the walked table's keys, and `Kit::load_module` reads another
//! module (a context module's finish table) the same way, its paths named from the module's name.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;

use kit::{Kit, KitError};
use support::{folder, load, module};

/// A finish table whose loop adds entries by the keys of a static table, the values read from that table's entries.
const KEYED: &str = "local F = { Glass = { 1 }, Slab = { 2 } }
Kit.F = F
local SIG = { Silver = { { 3 }, F.Glass }, Red = { { 4 }, F.Slab } }
for name, v in SIG do
\tF[name] = Plan.H > 5 and v[1] or v[2]
end";

fn not_static(r: Result<f64, KitError>) -> bool {
    matches!(r, Err(KitError::NotStatic { .. }))
}

#[test]
fn a_write_keyed_by_a_loop_key_marks_only_those_keys() {
    let kit = load("keyed", &module(KEYED)).unwrap();
    assert_eq!(
        kit.number(&["F", "Glass", "1"]).unwrap(),
        1.0,
        "an entry the loop doesn't key"
    );
    assert_eq!(kit.number(&["F", "Slab", "1"]).unwrap(), 2.0);
    for key in ["Silver", "Red"] {
        assert!(
            matches!(kit.value(&["F", key]), Err(KitError::NotStatic { .. })),
            "{key}: a key the loop writes"
        );
    }
    assert!(matches!(kit.table(&["F"]), Err(KitError::NotStatic { .. })));
}

#[test]
fn an_untouched_entry_keeps_its_fingerprint() {
    let path = ["F", "Glass"];
    let with_loop = load("keyed-fp", &module(KEYED)).unwrap();
    let edited = KEYED.replace("v[1] or v[2]", "v[2] or v[1]");
    let other = load("keyed-fp2", &module(&edited)).unwrap();
    assert_eq!(
        with_loop.fingerprint(&path).unwrap(),
        other.fingerprint(&path).unwrap(),
        "the loop's text isn't among the entry's sources"
    );
}

#[test]
fn a_stored_value_is_marked_when_written_through() {
    let body = format!("{KEYED}\nF.Silver[1][1] = 9\nF.Red[2][1] = 8");
    let kit = load("keyed-through", &module(&body)).unwrap();
    assert!(
        not_static(kit.number(&["F", "Slab", "1"])),
        "F.Red may be F.Slab, so the write through it may change F.Slab"
    );
}

#[test]
fn keys_the_trace_may_change_mark_the_whole_target() {
    let hidden = "local F = { Glass = { 1 } }
Kit.F = F
local SIG = mystery()
for name, v in SIG do
\tF[name] = v
end";
    let kit = load("keyed-unknown", &module(hidden)).unwrap();
    assert!(
        not_static(kit.number(&["F", "Glass", "1"])),
        "the walked table's keys are unknown"
    );
    let grown = "local F = { Glass = { 1 } }
Kit.F = F
local SIG = { Red = 1 }
while Plan.H > 5 do
\tfor name in SIG do
\t\tF[name] = 2
\tend
\tSIG.Blue = 3
end";
    let kit = load("keyed-grown", &module(grown)).unwrap();
    assert!(
        not_static(kit.number(&["F", "Glass", "1"])),
        "a later write in the same trace gives the walked table another key"
    );
    let made = "local F = { Glass = { 1 } }
Kit.F = F
local SIG = { Red = 1 }
for name in SIG do
\tF[name] = { 2 }
end";
    let kit = load("keyed-made", &module(made)).unwrap();
    assert_eq!(
        kit.number(&["F", "Glass", "1"]).unwrap(),
        1.0,
        "a value the loop makes doesn't reach F.Glass"
    );
    assert!(not_static(kit.number(&["F", "Red", "1"])));
}

#[test]
fn another_module_reads_under_its_own_name() {
    let root = folder("module");
    let path = "studio/context/Ctx.luau";
    let file = root.join(path);
    fs::create_dir_all(file.parent().unwrap()).unwrap();
    let text = "local Other = require(script.Parent.Other)
local Ctx = {}
Ctx.Finish = { Glass = { Enum.Material.Glass, Color3.fromRGB(1, 2, 3), Transparency = 0.4 } }
Ctx.Other = Other.thing
return Ctx
";
    fs::write(&file, text).unwrap();
    let kit = Kit::load_module(&root, path, "Ctx").unwrap();
    assert_eq!(kit.number(&["Finish", "Glass", "Transparency"]).unwrap(), 0.4);
    assert_eq!(kit.files(), vec![path]);
    let err = kit.value(&["Other"]).unwrap_err();
    assert!(err.to_string().contains("Ctx.Other"), "{err}");
    assert!(
        matches!(err, KitError::NotStatic { .. }),
        "a module outside Kit is known only when it runs"
    );
    let missing = kit.value(&["Finish", "Nope"]).unwrap_err();
    assert_eq!(missing.to_string(), "kit: Ctx.Finish.Nope is nil");
}

#[test]
fn a_loop_key_that_may_hold_another_key_marks_the_whole_target() {
    let reassigned = "local F = { Glass = { 1 } }
Kit.F = F
local SIG = { Red = 1 }
for name in SIG do
\tname = \"Glass\"
\tF[name] = { 2 }
end";
    let kit = load("keyed-reassigned", &module(reassigned)).unwrap();
    assert!(
        not_static(kit.number(&["F", "Glass", "1"])),
        "the body assigns the key variable"
    );
    let aliased = "local F = { Glass = { 1 } }
Kit.F = F
local SIG = { Red = 1 }
for name in SIG do
\tlocal k = name
\tk = \"Glass\"
\tF[k] = { 2 }
end";
    let kit = load("keyed-aliased", &module(aliased)).unwrap();
    assert!(
        not_static(kit.number(&["F", "Glass", "1"])),
        "a local given the key may be assigned"
    );
    let called = "local F = { Glass = { 1 } }
Kit.F = F
local A = { Red = 1 }
local B = { Glass = 1 }
local function set(k)
\tF[k] = { 2 }
end
if Plan.H > 5 then
\tfor a in A do
\t\tset(a)
\tend
\tfor b in B do
\t\tset(b)
\tend
end";
    let kit = load("keyed-called", &module(called)).unwrap();
    assert!(
        not_static(kit.number(&["F", "Glass", "1"])),
        "a function given the key may be called again with another"
    );
}
