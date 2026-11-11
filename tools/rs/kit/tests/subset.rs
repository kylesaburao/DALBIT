//! The static subset on small modules: what is computed exactly, what a loop, branch or untraced call makes unknown
//! (with the line that decides it), and the errors for text outside Luau or a module that doesn't return.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use kit::{Color3, EnumItem, Key, KitError, Value, Vector3};
use support::{load, module};

fn line_of(err: KitError) -> usize {
    match err {
        KitError::NotStatic { place, .. }
        | KitError::Parse { place, .. }
        | KitError::Lex { place, .. }
        | KitError::Eval { place, .. } => place.line,
        other => panic!("no place in {other}"),
    }
}

#[test]
fn values_compute_exactly() {
    let kit = load(
        "values",
        &module(
            "local grid = 4
local rgb = Color3.fromRGB
Kit.A = {
\tn = -1.5e-1 + 2 * 3,
\tfloor = 7 // 2,
\tmod = -7 % 3,
\tpow = 2 ^ 10,
\ts = \"a\" .. 'b',
\tlist = { 1, 2, grid },
\tdoor = Plan.DOOR[2] - Plan.H,
\tceil = math.ceil(Plan.H / grid) * grid,
\tmax = math.max(1, 3, 2),
\tc = rgb(1, 2, 3),
\tv = Vector3.new(1, 2),
\te = Enum.Material.Slate,
\tpick = nil or 4,
\tlen = #{ 1, 2, 3 },
}
Kit.F = table.freeze({ swatch = Kit.Palette.Brass, x = 1 })",
        ),
    )
    .unwrap();
    let n = |k: &str| kit.number(&["A", k]).unwrap();
    assert_eq!(n("n"), -1.5e-1 + 2.0 * 3.0);
    assert_eq!((n("floor"), n("mod"), n("pow")), (3.0, 2.0, 1024.0));
    assert_eq!(kit.str(&["A", "s"]).unwrap(), "ab");
    assert_eq!(
        kit.list(&["A", "list"]).unwrap(),
        vec![Value::Number(1.0), Value::Number(2.0), Value::Number(4.0)]
    );
    assert_eq!(
        (n("door"), n("ceil"), n("max"), n("pick"), n("len")),
        (14.5, 8.0, 3.0, 4.0, 3.0)
    );
    assert_eq!(
        kit.value(&["A", "c"]).unwrap(),
        Value::Color3(Color3::from_rgb(1.0, 2.0, 3.0))
    );
    assert_eq!(
        kit.value(&["A", "v"]).unwrap(),
        Value::Vector3(Vector3 { x: 1.0, y: 2.0, z: 0.0 })
    );
    let slate = EnumItem {
        enum_type: "Material".to_owned(),
        name: "Slate".to_owned(),
    };
    assert_eq!(kit.value(&["A", "e"]).unwrap(), Value::Enum(slate));
    assert_eq!(
        kit.value(&["F", "swatch"]).unwrap(),
        kit.value(&["Palette", "Brass"]).unwrap()
    );
    assert_eq!(kit.number(&["Palette", "Glass", "Transparency"]).unwrap(), 0.75);
}

#[test]
fn statements_run_in_order() {
    let kit = load(
        "statements",
        &module(
            "Kit.Detail = { A = 1, B = 2 }
Kit.Detail.C = Kit.Detail.A + 10
do
\tlocal d = Kit.Detail
\td.D = d.C * 2
\td.B /= 4
end
Kit.Built = (function()
\tlocal V = {}
\tV.x = Kit.Detail.D
\treturn V
end)()
function Kit.twice(x)
\treturn 2 * x
end
Kit.T = { a = 1 }
function Kit.T:get()
\treturn self.a
end
Kit.Detail.E = Kit.twice(21)
Kit.Detail.G = Kit.T:get()
Kit.Copy = table.clone(Kit.Detail)
Kit.Copy.A = 99
Kit.Lists = { [\"181\"] = 3, [2] = 5 }",
        ),
    )
    .unwrap();
    let d = |k: &str| kit.number(&["Detail", k]).unwrap();
    assert_eq!(
        (d("A"), d("B"), d("C"), d("D"), d("E"), d("G")),
        (1.0, 0.5, 11.0, 22.0, 42.0, 1.0)
    );
    assert_eq!(kit.number(&["Built", "x"]).unwrap(), 22.0);
    assert_eq!((kit.number(&["Copy", "A"]).unwrap(), d("A")), (99.0, 1.0));
    assert_eq!(kit.number(&["Lists", "181"]).unwrap(), 3.0);
    assert_eq!(kit.number(&["Lists", "2"]).unwrap(), 5.0);
    assert!(matches!(kit.value(&["twice"]).unwrap(), Value::Function(p) if p.line == 16));
}

#[test]
fn loops_and_branches_make_what_they_may_change_unknown() {
    let kit = load(
        "traced",
        &module(
            "Kit.A = { b = { x = 1 }, c = { x = 2 } }
Kit.B = { y = 1, z = 2 }
Kit.Read = { r = { 1 } }
for _, v in Kit.A do
\tv.x = v.x + 1
end
for _, v in Kit.Read do
\tassert(#v == 1)
end
if Plan.H > 5 then
\tKit.B.y = 3
end
Kit.A.c = { x = 7 }",
        ),
    )
    .unwrap();
    let err = kit.number(&["A", "b", "x"]).unwrap_err();
    assert!(
        matches!(&err, KitError::NotStatic { reason, .. } if reason.contains("loop")),
        "{err}"
    );
    assert_eq!(line_of(err), 7);
    assert_eq!(
        kit.number(&["A", "c", "x"]).unwrap(),
        7.0,
        "a static assignment after the loop is known"
    );
    assert_eq!(line_of(kit.number(&["B", "y"]).unwrap_err()), 13);
    assert_eq!(kit.number(&["B", "z"]).unwrap(), 2.0);
    assert_eq!(
        kit.list(&["Read", "r"]).unwrap(),
        vec![Value::Number(1.0)],
        "a loop that only reads changes nothing"
    );
    assert!(matches!(kit.table(&["A"]), Err(KitError::NotStatic { .. })));
    assert!(kit.untraceable().is_empty());
}

#[test]
fn a_write_through_an_unknown_value_repeats_its_trace() {
    let kit = load(
        "replay",
        &module(
            "Kit.A = { x = 1 }
local alias = mystery(Kit.A)
Kit.A.x = 5
Kit.Before = Kit.A.x
alias.x = 7
Kit.B = { y = 1 }",
        ),
    )
    .unwrap();
    assert_eq!(kit.number(&["Before"]).unwrap(), 5.0);
    assert_eq!(line_of(kit.number(&["A", "x"]).unwrap_err()), 8);
    assert_eq!(kit.number(&["B", "y"]).unwrap(), 1.0);
}

#[test]
fn values_outside_the_subset_are_not_static() {
    let kit = load(
        "outside",
        &module(
            "Kit.A = {
\tcmp = 1 < 2,
\tjoin = \"a\" .. 1,
\tfmt = string.format(\"%d\", 1),
\tcall = game:GetService(\"Lighting\"),
\tvec = Vector3.new(1, 2, 3) * 2,
\tok = 1,
}",
        ),
    )
    .unwrap();
    for (key, line) in [("cmp", 5), ("join", 6), ("fmt", 7), ("call", 8), ("vec", 9)] {
        assert_eq!(line_of(kit.value(&["A", key]).unwrap_err()), line, "{key}");
    }
    assert_eq!(kit.number(&["A", "ok"]).unwrap(), 1.0);
}

#[test]
fn a_call_the_trace_cant_follow_makes_everything_unknown() {
    let kit = load(
        "untraceable",
        &module("Kit.A = { x = 1 }\nlocal callable = {}\ncallable(Kit)\nKit.B = 2"),
    )
    .unwrap();
    assert_eq!(kit.untraceable().len(), 1);
    assert!(matches!(kit.number(&["A", "x"]), Err(KitError::NotStatic { .. })));
    assert!(
        matches!(kit.number(&["B"]), Err(KitError::NotStatic { .. })),
        "it may have replaced the local Kit too"
    );
}

#[test]
fn recursion_past_the_call_depth_is_traced() {
    let kit = load(
        "recursion",
        &module("local function f(n)\n\treturn f(n + 1)\nend\nKit.A = f(1)\nKit.B = 1"),
    )
    .unwrap();
    assert!(matches!(kit.number(&["A"]), Err(KitError::NotStatic { .. })));
    assert_eq!(kit.number(&["B"]).unwrap(), 1.0);
}

#[test]
fn lookups_name_what_is_wrong() {
    let kit = load("lookups", &module("Kit.A = { x = 1, s = \"t\", t = { 1, k = 2 } }")).unwrap();
    assert!(matches!(kit.number(&["A", "y"]), Err(KitError::NotFound { path }) if path == "Kit.A.y"));
    assert!(matches!(kit.number(&["A", "x", "z"]), Err(KitError::NotATable { .. })));
    assert!(matches!(
        kit.number(&["A", "s"]),
        Err(KitError::WrongType { expected: "number", .. })
    ));
    assert!(matches!(
        kit.list(&["A", "t"]),
        Err(KitError::WrongType { expected: "list", .. })
    ));
    assert!(matches!(kit.value(&[]), Err(KitError::EmptyPath)));
    let t = kit.table(&["A", "t"]).unwrap();
    assert_eq!(t.get(&Key::Index(1)), Some(&Value::Number(1.0)));
    assert_eq!(t.field("k"), Some(&Value::Number(2.0)));
}

#[test]
fn text_outside_luau_names_its_line() {
    assert_eq!(
        line_of(load("parse", &module("Kit.A = {\n\tx = = 1,\n}")).unwrap_err()),
        5
    );
    assert_eq!(
        line_of(load("lex", &module("Kit.A = 1\nKit.B = \"open")).unwrap_err()),
        5
    );
    assert!(matches!(load("global", &module("X = 1")), Err(KitError::Eval { .. })));
    assert!(matches!(
        load("noreturn", "local Kit = {}\n"),
        Err(KitError::Eval { .. })
    ));
}

#[test]
fn every_value_a_function_returns_is_kept() {
    let kit = load(
        "returns",
        &module(
            "local function pair()
\treturn 1, 2
end
local a, b = pair()
Kit.P = { first = a, second = b or 9, list = { pair() }, max = math.max(pair()), more = { 0, pair() } }",
        ),
    )
    .unwrap();
    assert_eq!(kit.number(&["P", "first"]).unwrap(), 1.0);
    assert_eq!(kit.number(&["P", "second"]).unwrap(), 2.0);
    assert_eq!(
        kit.list(&["P", "list"]).unwrap(),
        vec![Value::Number(1.0), Value::Number(2.0)]
    );
    assert_eq!(kit.number(&["P", "max"]).unwrap(), 2.0);
    let more = kit.list(&["P", "more"]).unwrap();
    assert_eq!(more, vec![Value::Number(0.0), Value::Number(1.0), Value::Number(2.0)]);
}

#[test]
fn varargs_reach_the_function_body() {
    let kit = load(
        "varargs",
        &module(
            "Kit.A = { x = 1 }
Kit.B = { x = 1 }
Kit.C = { y = 1 }
local function poke(...)
\tlocal t = ...
\tt.x = 2
end
local function each(...)
\tfor _, t in { ... } do
\t\tt.y = 3
\tend
end
poke(Kit.A)
if Plan.H > 5 then
\tpoke(Kit.B)
end
each(Kit.C)",
        ),
    )
    .unwrap();
    assert_eq!(kit.number(&["A", "x"]).unwrap(), 2.0, "run: the vararg is the argument");
    assert_eq!(
        line_of(kit.number(&["B", "x"]).unwrap_err()),
        17,
        "traced: the argument past the parameters escapes"
    );
    assert_eq!(
        line_of(kit.number(&["C", "y"]).unwrap_err()),
        12,
        "a loop over the varargs in a run function"
    );
}

#[test]
fn an_interpolated_string_is_traced() {
    let kit = load("interp", &module("Kit.D = { x = 1 }\nKit.S = `{tostring(1)}`")).unwrap();
    assert!(kit.untraceable().iter().all(|p| p.line == 5) && !kit.untraceable().is_empty());
    assert!(matches!(kit.number(&["D", "x"]), Err(KitError::NotStatic { .. })));
}

#[test]
fn powers_follow_luau() {
    let kit = load(
        "pow",
        &module("Kit.Pw = { cube = 1.1 ^ 3, root = 2 ^ 0.5, square = 1.1 ^ 2, other = 2 ^ 10 }"),
    )
    .unwrap();
    let n = |k: &str| kit.number(&["Pw", k]).unwrap().to_bits();
    // Luau computes `^ 2`, `^ 0.5` and `^ 3` without pow: x * x, sqrt(x), x * x * x.
    let x = 1.1_f64;
    assert_eq!(n("cube"), (x * x * x).to_bits());
    assert_eq!(n("root"), 2.0_f64.sqrt().to_bits());
    assert_eq!(n("square"), (x * x).to_bits());
    assert_eq!(n("other"), 1024.0_f64.to_bits());
}
