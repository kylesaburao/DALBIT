//! Parity for the port of `studio/context/context_plan.py`: every ported value, `P` (each Plan.luau number
//! context_plan.py's `plan_scalars()` takes, read through datum) and the helpers' results on fixed inputs must match the
//! committed snapshot (`support/snapshot.rs` gives its path and line format) line for line, floats bit for bit. The
//! snapshot is datum's own output: a change to a ported value, or to a Plan.luau number it reads, fails here until the
//! snapshot is rewritten with `CARGO_BUILD_JOBS=2 cargo test -p datum --test parity -- --ignored bless_snapshot`.
//! Every top-level name context_plan.py defines (read from its text through `pysource`) must be ported or listed in
//! [`SKIPPED`], so a new Python name fails too. No Python runs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "support/snapshot.rs"]
mod snapshot;

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use datum::{
    DESIGNS_SEGMENT, Datum, DesignName, Item, Leaf, Line, PlanRect, TAXI_ROUTES, TAXI_SAMPLES, TOWERS, catmull,
    extents, flatten, rect, rect_dist, turned_reach,
};
use kit::PLAN_MODULE;
use pysource::PySource;
use snapshot::Lines;

/// `P`'s root name.
const PLAN_ROOT: &str = "P";
/// context_plan.py, relative to the repo root.
const CONTEXT_PLAN: &str = "studio/context/context_plan.py";
/// A column-0 line that defines a function: its first word (Python `def`).
const DEF: &str = "def ";
/// A column-0 line that imports names: its first word, and the word before the names (Python `from ... import`).
const FROM: &str = "from ";
const IMPORT: &str = " import ";
/// Top-level names ported as something other than an [`Item`]: `P` and its reader, `BY` (`datum::tower`), and the
/// helpers.
const PORTED_OTHER: &[&str] = &[
    "P",
    "plan_scalars",
    "BY",
    "rect",
    "box",
    "turned_reach",
    "extents",
    "rect_dist",
    "catmull",
];
/// Top-level names not ported: only context_plan.py's own checks, sketch and ContextPlan.luau writer use them (or
/// they are its imports and module temporaries).
const SKIPPED: &[&str] = &[
    // imports and the regex reader's path (P comes through kit)
    "Path",
    "PLAN_LUAU",
    // module temporaries folded into DESIGNS
    "_dg",
    "_every",
    // the screens, sketch and checks only
    "EYE_Z",
    "PORTAL_X",
    "FADE_READ",
    "FADE_GHOST",
    "OPENINGS",
    "FOV",
    "TAXI_CLEAR",
    "PLATE_R",
    "rect_rect_gap",
    "seg_rect_dist",
    "floor_at",
    "far_screen",
    "lotus_screen",
    "screens",
    "SCREEN_FAR",
    "SCREEN_LOTUS",
    "SCREEN_FACES",
    "checks",
    "checks_5d",
    "S",
    "OX",
    "OY",
    "sx",
    "sy",
    "svg",
    // the part estimate
    "PARTS_PER_TAXI",
    "OWN_TOWER_REPEATS",
    "OWN_TOWER_JUNCTION_H",
    "OWN_TOWER_SHAFT",
    "OWN_TOWER_SEGMENTS",
    "OWN_TOWER_JUNCTION_PARTS",
    "OWN_TOWER_CROWN_PARTS",
    // ContextPlan.luau only (Context.luau reads them at build time)
    "SIGNATURE_FINISHES",
    "JUNCTION_H",
    "JUNCTION_DECK",
    "BRIDGE",
    "TAXI",
    "CLOUDS",
    "PARTICLE_LIFE_CAP",
    "lua",
    "export_luau",
];
/// The rect_dist sample grid: from, step and count per axis (plan studs past every tower slot).
const GRID_FROM: f64 = -1650.25;
const GRID_STEP: f64 = 211.7;
const GRID_COUNT: u32 = 17;
/// turned_reach samples: half sides, yaws (degrees) and corner pushes.
const REACH_H: &[f64] = &[10.5, 77.3, 103.2, 0.0];
const REACH_YAW: &[f64] = &[0.0, 13.7, 22.5, 45.0, 67.5, -30.0];
const REACH_CORNER: &[f64] = &[0.0, 2.5, 4.0];

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

/// A line's kind and value as the snapshot holds them.
fn text(leaf: &Leaf) -> (String, String) {
    let (kind, value) = match leaf {
        Leaf::Bool(b) => ("bool", if *b { "True" } else { "False" }.to_owned()),
        Leaf::Int(i) => ("int", i.to_string()),
        Leaf::Float(f) => ("float", f.to_bits().to_string()),
        Leaf::Str(s) => ("str", s.clone()),
        Leaf::None => ("none", String::new()),
        Leaf::List(n) => ("list", n.to_string()),
        Leaf::Map(keys) => ("map", keys.join(",")),
    };
    (kind.to_owned(), value)
}

/// Every ported value's lines, the design names' map line and the helpers' results on the fixed inputs.
fn expected(datum: &Datum) -> Vec<Line> {
    let mut lines = Vec::new();
    for item in Item::all() {
        lines.extend(datum.lines(item).unwrap());
    }
    let mut keys: Vec<String> = DesignName::ALL.iter().map(|d| d.key().to_owned()).collect();
    keys.sort();
    lines.push(Line {
        path: DESIGNS_SEGMENT.to_owned(),
        leaf: Leaf::Map(keys),
    });
    helpers(&mut lines);
    lines
}

/// The helpers' results on the fixed inputs.
fn helpers(lines: &mut Vec<Line>) {
    let rects = |rs: &[PlanRect]| rs.iter().map(PlanRect::as_array).collect::<Vec<_>>();
    for t in TOWERS.iter() {
        lines.extend(flatten(&format!("rect.{}", t.name), &rect(t).as_array()).unwrap());
        lines.extend(flatten(&format!("extents.{}", t.name), &rects(&extents(t).unwrap())).unwrap());
    }
    let mut id = 0;
    for t in TOWERS.iter() {
        for i in 0..GRID_COUNT {
            for j in 0..GRID_COUNT {
                let (x, y) = (
                    GRID_FROM + GRID_STEP * f64::from(i),
                    GRID_FROM + GRID_STEP * f64::from(j),
                );
                lines.extend(flatten(&format!("rect_dist.{id}"), &rect_dist(x, y, &rect(t))).unwrap());
                id += 1;
            }
        }
    }
    for &h in REACH_H {
        for &yaw in REACH_YAW {
            for &corner in REACH_CORNER {
                lines.extend(flatten(&format!("turned_reach.{id}"), &turned_reach(h, yaw, corner)).unwrap());
                id += 1;
            }
        }
    }
    for (r, route) in TAXI_ROUTES.iter().enumerate() {
        let pts: Vec<[f64; 3]> = route.pts.iter().map(|p| [p.0, p.1, p.2]).collect();
        let n = pts.len();
        for i in 0..n {
            for s in 0..TAXI_SAMPLES {
                let t = f64::from(s) / f64::from(TAXI_SAMPLES);
                let p = catmull(pts[(i + n - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n], t);
                lines.extend(flatten(&format!("catmull.{r}.{i}.{s}"), &p).unwrap());
            }
        }
    }
}

/// The names context_plan.py's `plan_scalars()` takes from Plan.luau's text (context_plan.py:21: the lines
/// `^\t([A-Z_0-9]+) = (-?[0-9.]+),$`).
fn plan_keys(plan: &str) -> BTreeSet<&str> {
    let number = |s: &str| !s.is_empty() && s.bytes().all(|b| b.is_ascii_digit() || b == b'.');
    let name = |s: &str| {
        !s.is_empty()
            && s.bytes()
                .all(|b| b.is_ascii_uppercase() || b.is_ascii_digit() || b == b'_')
    };
    plan.split('\n')
        .filter_map(|l| {
            let (key, value) = l.strip_prefix('\t')?.split_once(" = ")?;
            let value = value.strip_suffix(',')?;
            (name(key) && number(value.strip_prefix('-').unwrap_or(value))).then_some(key)
        })
        .collect()
}

/// `P` as datum reads it, for every name `plan_scalars()` takes (kit can't list Plan's keys; see `datum::PlanScalars`).
fn plan_lines(repo: &Path, datum: &Datum) -> Lines {
    let plan = std::fs::read_to_string(repo.join(PLAN_MODULE)).unwrap();
    let read: Vec<(&str, Result<f64, String>)> = plan_keys(&plan)
        .into_iter()
        .map(|k| (k, datum.plan().value(k).map_err(|e| e.to_string())))
        .collect();
    let unread: Vec<String> = read
        .iter()
        .filter_map(|(k, v)| v.as_ref().err().map(|e| format!("P.{k}: {e}")))
        .collect();
    assert!(unread.is_empty(), "datum can't read:\n{}", unread.join("\n"));
    let plan: BTreeMap<&str, f64> = read.into_iter().filter_map(|(k, v)| v.ok().map(|v| (k, v))).collect();
    flatten(PLAN_ROOT, &plan)
        .unwrap()
        .iter()
        .map(|l| (l.path.clone(), text(&l.leaf)))
        .collect()
}

/// Every line the snapshot holds, as datum gives it now.
fn values(repo: &Path) -> Lines {
    let datum = Datum::load(repo).unwrap();
    let mut lines: Lines = expected(&datum)
        .iter()
        .map(|l| (l.path.clone(), text(&l.leaf)))
        .collect();
    lines.extend(plan_lines(repo, &datum));
    lines
}

/// context_plan.py's top-level names other than its modules: each column-0 assignment target and `def`, confirmed
/// through `pysource` (so text inside a string never counts), and each `from ... import` name.
fn top_level_names(src: &PySource) -> BTreeSet<String> {
    let mut names = BTreeSet::new();
    for line in src.text().lines() {
        if let Some((_, imported)) = line.strip_prefix(FROM).and_then(|rest| rest.split_once(IMPORT)) {
            names.extend(imported.split(',').map(|n| n.trim().to_owned()));
        } else if let Some(rest) = line.strip_prefix(DEF) {
            let name = rest.split('(').next().unwrap_or_default();
            if src.function_line(name).is_some() {
                names.insert(name.to_owned());
            }
        } else if let Some((targets, _)) = line.split_once('=') {
            let assigned = targets.split(',').map(str::trim).filter(|t| src.statement(t).is_ok());
            names.extend(assigned.map(str::to_owned));
        }
    }
    names
}

#[test]
fn every_ported_value_and_helper_matches_the_snapshot() {
    let ours = values(&repo());
    let committed = snapshot::read();
    let theirs = snapshot::parse(&committed);
    let failures = snapshot::differences(&ours, &theirs);
    assert!(
        failures.is_empty(),
        "{} of {} lines differ:\n{}",
        failures.len(),
        theirs.len(),
        failures.join("\n")
    );
    assert!(
        snapshot::render(&ours) == committed,
        "{} isn't in the snapshot's order and format; bless it",
        snapshot::SNAPSHOT
    );
}

/// Writes the snapshot from datum's values (the command is in this file's doc).
#[test]
#[ignore = "writes the snapshot"]
fn bless_snapshot() {
    let path = snapshot::path();
    std::fs::create_dir_all(path.parent().unwrap()).unwrap();
    std::fs::write(path, snapshot::render(&values(&repo()))).unwrap();
}

#[test]
fn every_context_plan_name_is_ported_or_skipped() {
    let python = top_level_names(&PySource::load(&repo(), CONTEXT_PLAN).unwrap());
    let mut ported: BTreeSet<String> = Item::all()
        .iter()
        .map(|item| item.name().split('.').next().unwrap().to_owned())
        .collect();
    ported.extend(PORTED_OTHER.iter().map(|s| (*s).to_owned()));
    let skipped: BTreeSet<String> = SKIPPED.iter().map(|s| (*s).to_owned()).collect();
    assert!(ported.is_disjoint(&skipped), "ported and skipped overlap");
    let known: BTreeSet<String> = ported.union(&skipped).cloned().collect();
    let new: Vec<_> = python.difference(&known).collect();
    let gone: Vec<_> = known.difference(&python).collect();
    assert!(
        new.is_empty() && gone.is_empty(),
        "context_plan.py names to port or skip: {new:?}; listed here but gone from it: {gone:?}"
    );
}
