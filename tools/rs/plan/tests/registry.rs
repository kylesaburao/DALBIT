//! The clearance registries against the frozen Python's (render_plan.py's `OBST`, `SECTORS`, and the grouping
//! `npc_approaches.py` reads from each `target` call's caller), as the fixtures hold them:
//! - `fixtures/registry.txt`: one line per footprint, `obst` or `sector`, tab-separated, numbers as Python's `repr`;
//! - `fixtures/target_keys.txt`: per target, its caller function and the grouping key `seat_groups` computes.
//!
//! Both come from the frozen Python run once by a scratch script (never in the repo, the Python never edited): it
//! loads `plans/npc_approaches.py` and calls `load_plan("plans/render_plan.py")`, which runs `build()` with `target`
//! wrapped to keep the caller's function name and locals; for each target it writes the function name and the key
//! `seat_groups` computes (`("table", level, name, round(cx, 2), round(cy, 2), seats // 2)` for a `table` call, else
//! the `GROUP_LOCALS` tuple, `("#", level, name, i)` when a named local is absent, or `("other",)`), and for `OBST`
//! and `SECTORS` one line per row with every number as its `repr`. The Rust never reads the Python.
//! Run: `cargo test -p plan --test registry` from `tools/rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use plan::build::floors;
use plan::num::Num;
use plan::py;
use plan::pyfmt::repr;
use plan::registry::{Local, Registry, TargetReg};

/// npc_approaches.py:40 `GROUP_LOCALS`: the caller locals that identify one seat group, by target name (copied; the
/// stage that ports npc_approaches.py carries its own).
const GROUP_LOCALS: &[(&str, &[&str])] = &[
    ("standing table", &["sx", "sy"]),
    ("lounge group", &["ty"]),
    ("cabana", &["cy"]),
    ("garden lounge (south)", &[]),
    ("garden lounge (north)", &[]),
    ("club high-top stool", &["x", "y"]),
    ("club standing top", &["x", "y"]),
    ("club banquette", &["x0", "y0"]),
    ("club lounge sofa group", &["g"]),
    ("VIP rail stools", &["t"]),
    ("club VIP booth", &["x0"]),
    ("service bar", &[]),
    ("speakeasy bar", &[]),
    ("speakeasy cluster seat", &["k"]),
    ("speakeasy banquette", &["x0", "y0"]),
    ("speakeasy booth", &["x0"]),
    ("floor-seating cushion", &[]),
    ("communal counter (south side)", &[]),
    ("communal counter (north side)", &[]),
    ("glass bar (inside, at the stools)", &[]),
    ("bar lounge seat", &["tx", "ty"]),
    ("nook reading chairs", &[]),
    ("nook bench", &[]),
    ("waiting lounge", &[]),
    ("lawn game table", &["gx", "gy"]),
    ("dining booth", &["cx", "cy"]),
    ("window ledge", &["box"]),
    ("floor cushions", &["box"]),
    ("lobby bench", &["r"]),
];
/// npc_approaches.py:76 `GROUP_ALIAS`.
const GROUP_ALIAS: &[(&str, &str)] = &[
    ("communal counter (south side)", "communal counter"),
    ("communal counter (north side)", "communal counter"),
    ("glass bar (inside, at the stools)", "glass bar stools"),
];

/// Python's `repr` of a string.
fn str_repr(s: &str) -> String {
    let quote = if s.contains('\'') && !s.contains('"') {
        '"'
    } else {
        '\''
    };
    let body: String = s
        .chars()
        .flat_map(|c| match c {
            '\\' => vec!['\\', '\\'],
            c if c == quote => vec!['\\', c],
            c => vec![c],
        })
        .collect();
    format!("{quote}{body}{quote}")
}

/// The key `npc_approaches.seat_groups` computes for target `i`, as Python's `repr` of the key tuple.
fn key(i: usize, t: &TargetReg) -> String {
    let level = str_repr(t.level.as_str());
    let name = str_repr(&t.name);
    if t.group.func == "table" {
        let n = |k: &str| match t.group.local(k) {
            Some(Local::Num(n)) => *n,
            other => panic!("table's {k} is {other:?}"),
        };
        let per = n("seats").floordiv(2);
        return format!(
            "('table', {level}, {name}, {}, {}, {})",
            repr(py::round_to(n("cx"), 2)),
            repr(py::round_to(n("cy"), 2)),
            repr(per)
        );
    }
    let Some((_, names)) = GROUP_LOCALS.iter().find(|(n, _)| *n == t.name) else {
        return "('other',)".to_owned();
    };
    let locals: Option<Vec<String>> = names.iter().map(|n| t.group.local(n).map(Local::repr)).collect();
    match locals {
        None => format!("('#', {level}, {name}, {i})"),
        Some(locals) => {
            let shown = GROUP_ALIAS
                .iter()
                .find(|(n, _)| *n == t.name)
                .map_or(t.name.as_str(), |(_, a)| a);
            let mut parts = vec![level, str_repr(shown)];
            parts.extend(locals.iter().map(|l| str_repr(l)));
            format!("({})", parts.join(", "))
        }
    }
}

fn fixture(name: &str) -> String {
    std::fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/fixtures").join(name)).unwrap()
}

fn nums(items: &[Num]) -> Vec<String> {
    items.iter().map(|n| repr(*n)).collect()
}

/// The registry's footprints as the fixture writes them.
fn registry_lines(reg: &Registry) -> Vec<String> {
    let mut out = Vec::new();
    for o in &reg.obst {
        out.push(format!(
            "obst\t{}\t{}\t{}\t{}",
            o.level.as_str(),
            o.name,
            o.kind.as_str(),
            nums(&o.rect).join("\t")
        ));
    }
    for s in &reg.sectors {
        out.push(format!(
            "sector\t{}\t{}\t{}\t{}",
            s.level.as_str(),
            s.name,
            s.kind.as_str(),
            nums(&s.sector).join("\t")
        ));
    }
    out
}

/// Asserts two line lists are equal, naming the first difference.
fn same(what: &str, ours: &[String], theirs: &[&str]) {
    for (i, (a, b)) in ours.iter().zip(theirs).enumerate() {
        assert_eq!(a, b, "{what}: line {i} differs");
    }
    assert_eq!(ours.len(), theirs.len(), "{what}: line counts differ");
}

#[test]
fn the_footprints_match_the_python() {
    let text = fixture("registry.txt");
    let theirs: Vec<&str> = text.lines().collect();
    same("registry", &registry_lines(&floors().registry), &theirs);
}

#[test]
fn the_grouping_keys_match_the_python() {
    let text = fixture("target_keys.txt");
    let theirs: Vec<&str> = text.lines().collect();
    let reg = floors().registry;
    let ours: Vec<String> = reg
        .targets
        .iter()
        .enumerate()
        .map(|(i, t)| format!("{i}\t{}\t{}", t.group.func, key(i, t)))
        .collect();
    same("target keys", &ours, &theirs);
}
