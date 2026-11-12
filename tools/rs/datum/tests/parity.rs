//! Parity with `studio/context/context_plan.py`, kept live: the Python reference (`support/reference.rs`, run with
//! `python3 -I` from a temp folder, loading context_plan.py by path with runpy and importing no other context module)
//! dumps every ported value, `P` and the helpers' results on fixed inputs, and each must match this crate's: floats
//! bit for bit, an `f64` field matching a Python int by value, strings exactly, lists by length and maps by their
//! keys. Every top-level name context_plan.py defines must be ported or listed in [`SKIPPED`], so a new Python name
//! fails too. A missing python3 fails the test with a message; it never passes silently.
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "support/reference.rs"]
mod reference;

use std::collections::{BTreeMap, BTreeSet};
use std::io::{ErrorKind, Write};
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};

use datum::{
    DESIGNS_SEGMENT, Datum, DesignName, Item, Leaf, Line, PlanRect, TAXI_ROUTES, TAXI_SAMPLES, TOWERS, catmull,
    extents, flatten, rect, rect_dist, turned_reach,
};

/// `P`'s root name.
const PLAN_ROOT: &str = "P";
/// The interpreter, run isolated (`-I`).
const PYTHON: &str = "python3";
/// context_plan.py, relative to the repo root.
const CONTEXT_PLAN: &str = "studio/context/context_plan.py";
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

/// Runs the reference on `requests` and returns its lines.
fn run_reference(repo: &Path, requests: &str) -> Vec<String> {
    let cwd = Path::new(env!("CARGO_TARGET_TMPDIR")).join("datum-parity");
    std::fs::create_dir_all(&cwd).unwrap();
    let spawned = Command::new(PYTHON)
        .args(["-I", "-c", reference::REFERENCE])
        .arg(repo.join(CONTEXT_PLAN))
        .current_dir(&cwd)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn();
    let mut child = match spawned {
        Ok(child) => child,
        Err(e) if e.kind() == ErrorKind::NotFound => {
            panic!("{PYTHON} is not on PATH: the parity test needs it to read context_plan.py")
        }
        Err(e) => panic!("{PYTHON} didn't start: {e}"),
    };
    child.stdin.take().unwrap().write_all(requests.as_bytes()).unwrap();
    let out = child.wait_with_output().unwrap();
    assert!(
        out.status.success(),
        "the reference failed: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    String::from_utf8(out.stdout)
        .unwrap()
        .lines()
        .map(str::to_owned)
        .collect()
}

/// A line's kind and value as the reference prints them.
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

/// Whether ours (kind, value) matches the reference's: equal, or our float equal to its int.
fn same(ours: &(String, String), theirs: &(String, String)) -> bool {
    if ours == theirs {
        return true;
    }
    if ours.0 == "float" && theirs.0 == "int" {
        let ours = f64::from_bits(ours.1.parse().unwrap());
        let theirs: i64 = theirs.1.parse().unwrap();
        let as_float = theirs as f64;
        return as_float as i64 == theirs && ours == as_float;
    }
    false
}

/// The requests and this crate's expected lines for them.
fn expected(datum: &Datum) -> (String, Vec<Line>) {
    let mut requests = String::new();
    let mut lines = Vec::new();
    for item in Item::all() {
        requests += &format!("value\t{}\n", item.name());
        lines.extend(datum.lines(item).unwrap());
    }
    requests += &format!("value\t{PLAN_ROOT}\n");
    requests += &format!("keys\t{DESIGNS_SEGMENT}\n");
    let mut keys: Vec<String> = DesignName::ALL.iter().map(|d| d.key().to_owned()).collect();
    keys.sort();
    lines.push(Line {
        path: DESIGNS_SEGMENT.to_owned(),
        leaf: Leaf::Map(keys),
    });
    helpers(&mut requests, &mut lines);
    (requests, lines)
}

/// The helpers' requests and results on the fixed inputs.
fn helpers(requests: &mut String, lines: &mut Vec<Line>) {
    let rects = |rs: &[PlanRect]| rs.iter().map(PlanRect::as_array).collect::<Vec<_>>();
    for t in TOWERS.iter() {
        *requests += &format!("rect\t{}\nextents\t{}\n", t.name, t.name);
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
                *requests += &format!("rect_dist\t{id}\t{x:?}\t{y:?}\t{}\n", t.name);
                lines.extend(flatten(&format!("rect_dist.{id}"), &rect_dist(x, y, &rect(t))).unwrap());
                id += 1;
            }
        }
    }
    for &h in REACH_H {
        for &yaw in REACH_YAW {
            for &corner in REACH_CORNER {
                *requests += &format!("turned_reach\t{id}\t{h:?}\t{yaw:?}\t{corner:?}\n");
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
                *requests += &format!("catmull\t{r}\t{i}\t{s}\n");
                let t = f64::from(s) / f64::from(TAXI_SAMPLES);
                let p = catmull(pts[(i + n - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n], t);
                lines.extend(flatten(&format!("catmull.{r}.{i}.{s}"), &p).unwrap());
            }
        }
    }
}

/// `P` as datum reads it, for every name the reference's `P` holds (kit can't list Plan's keys; see `datum::PlanScalars`).
fn plan_lines(datum: &Datum, theirs: &BTreeMap<String, (String, String)>) -> BTreeMap<String, (String, String)> {
    let (kind, keys) = theirs.get(PLAN_ROOT).expect("the reference dumps P");
    assert_eq!(kind, "map", "P is a dict");
    let read: Vec<(&str, Result<f64, String>)> = keys
        .split(',')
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

#[test]
fn every_ported_value_and_helper_matches_context_plan() {
    let repo = repo();
    let datum = Datum::load(&repo).unwrap();
    let (requests, ours) = expected(&datum);
    let theirs: BTreeMap<String, (String, String)> = run_reference(&repo, &requests)
        .iter()
        .map(|l| {
            let f: Vec<&str> = l.splitn(3, '\t').collect();
            assert_eq!(f.len(), 3, "reference line {l:?}");
            (f[0].to_owned(), (f[1].to_owned(), f[2].to_owned()))
        })
        .collect();
    let mut ours: BTreeMap<String, (String, String)> = ours.iter().map(|l| (l.path.clone(), text(&l.leaf))).collect();
    ours.extend(plan_lines(&datum, &theirs));
    let mut failures = Vec::new();
    for (path, mine) in &ours {
        match theirs.get(path) {
            None => failures.push(format!("{path}: ported as {mine:?}, context_plan.py has no such value")),
            Some(other) if !same(mine, other) => failures.push(format!("{path}: datum {mine:?}, Python {other:?}")),
            Some(_) => {}
        }
    }
    for (path, other) in &theirs {
        if !ours.contains_key(path) {
            failures.push(format!("{path}: context_plan.py has {other:?}, datum has nothing"));
        }
    }
    assert!(
        failures.is_empty(),
        "{} of {} lines differ:\n{}",
        failures.len(),
        theirs.len(),
        failures.join("\n")
    );
}

#[test]
fn every_context_plan_name_is_ported_or_skipped() {
    let repo = repo();
    let python: BTreeSet<String> = run_reference(&repo, "names\n")
        .iter()
        .map(|l| l.strip_prefix("name\t").unwrap().to_owned())
        .collect();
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
