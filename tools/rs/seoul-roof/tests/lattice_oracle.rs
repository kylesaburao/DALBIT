//! The lattice's lines against the Python's (package P12): builds the Shell from the seats the dump holds
//! (`oracle/dump_lattice.py`; its header says how to run it), then compares per lobe the bounds, foci, both rib
//! families, their crossings and the course pencils within the design's parity tolerance and every discrete value (kinds,
//! keys, indices, counts) exactly; the kept crossings given the Python's rib runs, their NODE numbers and the skipped
//! count exactly; and `raised` over the dump's cells. Then the lines' invariants and the node's build on the same Shell.
//! It reads the committed fixture ([`FIXTURE`]) or a dump `SEOUL_ORACLE_LATTICE` names:
//! SEOUL_ORACLE_LATTICE=<dump.json> cargo test -p seoul-roof --test lattice_oracle -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::Path;
use std::sync::Arc;

use geom::Vec2;
use geom::pymath::dist;
use graph::BuildInputs;
use poly::locate::point_in_polygon;
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::{Seat, ShellData, ShellParams};
use seoul_core::oracle::{self, OracleInput};
use seoul_roof::ElementOut;
use seoul_roof::lattice::crossings::{RibSpan, kept_crossings, segments_cross};
use seoul_roof::lattice::lines::{BoundKind, BoundRef, Line, LobeLines, lobe_lines, pencil, raised};
use seoul_roof::lattice::{build_lines, lines_id};
use seoul_roof::names::ids;
use seoul_roof::names::kinds::Layer;
use seoul_roof::primaries::shell_id;
use seoul_roofshell::build_shell;
use serde_json::Value;

/// The env var naming a dump to read instead of [`FIXTURE`].
const ENV: &str = "SEOUL_ORACLE_LATTICE";
/// The committed dump, whole (under 1 MB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/lattice.json");
/// The fixture's name in a STALE line.
const NAME: &str = "lattice";
/// The repo inputs the test reads: none (the seats and params are the dump's, the roof dims code), so the sidecar
/// (`tests/fixtures/lattice.inputs`) holds the fingerprint of no inputs and the fixture is never stale.
const INPUTS: [OracleInput; 0] = [];
/// The repo, which the empty [`INPUTS`] never read.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// Plan points and parameters: the design's parity tolerance (section 9).
const VALUE_TOL: f64 = 1e-9;

/// The dump and the Shell built from its seats.
struct Oracle {
    dump: Value,
    shell: ShellData,
}

/// The dump, or `None` when the fixture is stale (its line printed). Only [`lattice_matches_the_python`] checks (and,
/// with `SEOUL_ORACLE_RECORD`, records) the sidecar, so the tests never write and read it at once; the others read
/// the dump through [`load`].
fn oracle() -> Option<Oracle> {
    oracle::fresh(NAME, Path::new(FIXTURE), Path::new(REPO), &INPUTS)
        .unwrap()
        .then(load)
}

/// The dump and its Shell.
fn load() -> Oracle {
    let path = std::env::var(ENV).unwrap_or_else(|_| FIXTURE.to_owned());
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let root: Vec2 = serde_json::from_value(dump["root"].clone()).unwrap();
    let params: ShellParams = serde_json::from_value(dump["params"].clone()).unwrap();
    let seats: Vec<Seat> = serde_json::from_value(dump["seats"].clone()).unwrap();
    let shell = build_shell(root, seats, params).unwrap();
    Oracle { dump, shell }
}

fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}
fn num(v: &Value) -> f64 {
    v.as_f64().expect("a number")
}
fn int(v: &Value) -> usize {
    usize::try_from(v.as_u64().expect("an index")).unwrap()
}
fn p2(v: &Value) -> Vec2 {
    serde_json::from_value(v.clone()).expect("a plan point")
}

/// The worst deviation per family of values, printed at the end.
#[derive(Default)]
struct Worst(BTreeMap<&'static str, f64>);

impl Worst {
    fn abs(&mut self, what: &'static str, at: &str, got: f64, want: f64) {
        let d = (got - want).abs();
        assert!(d <= VALUE_TOL, "{what} {at}: {got} against the Python's {want} ({d})");
        let e = self.0.entry(what).or_insert(0.0);
        *e = e.max(d);
    }
    fn pt(&mut self, what: &'static str, at: &str, got: Vec2, want: &Value) {
        let want = p2(want);
        self.abs(what, at, got.x, want.x);
        self.abs(what, at, got.y, want.y);
    }
}

/// A kind as the dump names it.
fn kind_name(v: &Value) -> &str {
    v.as_str().expect("a kind")
}

fn check_ref(at: &str, got: BoundRef, want: &Value) {
    assert_eq!(got.kind.py_name(), kind_name(&want["kind"]), "{at}: kind");
    assert_eq!(got.key, int(&want["key"]), "{at}: key");
}

fn check_lines(w: &mut Worst, what: &'static str, at: &str, got: &[Line], want: &Value) {
    let want = arr(want);
    assert_eq!(got.len(), want.len(), "{at}: {what} count");
    for (i, (g, e)) in got.iter().zip(want).enumerate() {
        let at = format!("{at} {what}[{i}]");
        assert_eq!(
            (g.lobe, g.tower, g.index),
            (int(&e["lobe"]), int(&e["tower"]), int(&e["index"])),
            "{at}"
        );
        check_ref(&format!("{at} start"), g.start, &e["start"]);
        check_ref(&format!("{at} end"), g.end, &e["end"]);
        w.pt(what, &at, g.a, &e["a"]);
        w.pt(what, &at, g.b, &e["b"]);
    }
}

fn spans(v: &Value) -> Vec<RibSpan> {
    arr(v)
        .iter()
        .map(|s| RibSpan {
            s0: num(&s["s0"]),
            s1: num(&s["s1"]),
        })
        .collect()
}

#[test]
fn lattice_matches_the_python() {
    let Some(Oracle { dump, shell }) = oracle() else {
        return;
    };
    assert_eq!(
        int(&dump["edge_samples"]),
        RoofDims::EDGE_SAMPLES as usize,
        "EDGE_SAMPLES"
    );
    assert_eq!(int(&dump["course_div"]), RoofDims::COURSE_DIV as usize, "COURSE_DIV");
    for kind in [BoundKind::Spine, BoundKind::Tower, BoundKind::Mouth, BoundKind::Return] {
        let name = kind.py_name();
        assert_eq!(dump["kinds"][name].as_str(), Some(name), "the Python's {name} kind");
    }
    let mut w = Worst::default();
    let lobes = arr(&dump["lobes"]);
    assert_eq!(lobes.len(), shell.edges.len(), "the lobes");
    let (mut lines, mut nodes, mut skipped, mut courses) = (0, 0, 0, 0);
    for (k, want) in lobes.iter().enumerate() {
        let at = format!("lobe {k}");
        let got = lobe_lines(&shell, k).unwrap();
        w.abs("rib step", &at, got.rib_step, num(&dump["rib_step"]));
        w.abs("course step", &at, got.course_step, num(&dump["course_step"]));
        let bounds = arr(&want["bounds"]);
        assert_eq!(got.bounds.len(), bounds.len(), "{at}: bounds");
        for (i, (g, e)) in got.bounds.iter().zip(bounds).enumerate() {
            let at = format!("{at} bound {i}");
            check_ref(&at, g.of, e);
            w.pt("bounds", &at, g.a, &e["a"]);
            w.pt("bounds", &at, g.b, &e["b"]);
        }
        for (f, e) in got.foci.iter().zip(arr(&want["foci"])) {
            w.pt("foci", &at, *f, e);
        }
        for (fam, e) in got.families.iter().zip(arr(&want["families"])) {
            check_lines(&mut w, "ribs", &at, fam, e);
            lines += fam.len();
        }
        let next = (k + 1) % shell.edges.len();
        for (tower, e) in [k, next].into_iter().zip(arr(&want["courses"])) {
            let c = pencil(&shell, k, tower, got.course_step, &got.bounds).unwrap();
            check_lines(&mut w, "courses", &at, &c, e);
            courses += c.len();
        }
        let crossings = arr(&want["crossings"]);
        assert_eq!(got.crossings.len(), crossings.len(), "{at}: crossings");
        for (i, (g, e)) in got.crossings.iter().zip(crossings).enumerate() {
            let at = format!("{at} crossing {i}");
            assert_eq!((g.first, g.second), (int(&e["first"]), int(&e["second"])), "{at}");
            w.pt("crossings", &at, g.xy, &e["xy"]);
        }
        let s = arr(&want["spans"]);
        let kept = kept_crossings(&got, [&spans(&s[0]), &spans(&s[1])]).unwrap();
        let want_kept = arr(&want["kept"]);
        assert_eq!(kept.kept.len(), want_kept.len(), "{at}: kept crossings");
        for (g, e) in kept.kept.iter().zip(want_kept) {
            let at = format!("{at} node {}", g.number);
            assert_eq!(
                (g.number, g.at.first, g.at.second),
                (int(&e["number"]), int(&e["first"]), int(&e["second"])),
                "{at}"
            );
            w.abs("kept sa, sb", &at, g.sa, num(&e["sa"]));
            w.abs("kept sa, sb", &at, g.sb, num(&e["sb"]));
        }
        assert_eq!(kept.skipped as usize, int(&want["skipped"]), "{at}: N_SKIPPED");
        nodes += kept.kept.len();
        skipped += kept.skipped;
    }
    let tile: Vec<i64> = arr(&dump["tile"]).iter().map(|v| v.as_i64().unwrap()).collect();
    for cell in arr(&dump["raised"]) {
        let (i, j) = (cell[0].as_i64().unwrap(), cell[1].as_i64().unwrap());
        let got = raised(i, j, tile[0], tile[1], tile[2]).unwrap();
        assert_eq!(got, cell[2].as_bool().unwrap(), "raised({i}, {j})");
    }
    println!(
        "lattice: {lines} ribs, {nodes} nodes, {skipped} skipped, {courses} course lines, {} raised cells",
        arr(&dump["raised"]).len()
    );
    for (what, d) in &w.0 {
        println!("  {what}: worst {d:e}");
    }
}

/// The lines' guarantees on the dump's Shell: each line runs inside its lobe from a chord its family may enter by
/// (its own tower's edge, the lobe's mouth or return), its indices count from 1 without a gap, every crossing lies
/// inside both lines, and the kept crossings are numbered 1.. in the crossings' order with the rest counted.
#[test]
fn lines_hold_their_rules() {
    let Oracle { shell, .. } = load();
    let n = shell.edges.len();
    for k in 0..n {
        let got = lobe_lines(&shell, k).unwrap();
        let poly: Vec<Vec2> = got.bounds.iter().map(|b| b.a).collect();
        for (fam, tower) in got.families.iter().zip([k, (k + 1) % n]) {
            for (i, l) in fam.iter().enumerate() {
                assert_eq!(l.index, i + 1, "lobe {k}: the fan has no gap");
                assert_eq!(l.tower, tower);
                let entry_ok = match l.start.kind {
                    BoundKind::Tower => l.start.key == tower,
                    BoundKind::Mouth | BoundKind::Return => l.start.key == k,
                    BoundKind::Spine => false,
                };
                assert!(entry_ok, "lobe {k} line {}: enters by {:?}", l.index, l.start);
                let mid = Vec2::new((l.a.x + l.b.x) / 2.0, (l.a.y + l.b.y) / 2.0);
                assert!(
                    point_in_polygon(&poly, mid),
                    "lobe {k} line {}: its middle is inside",
                    l.index
                );
            }
        }
        for c in &got.crossings {
            let (a, b) = (&got.families[0][c.first], &got.families[1][c.second]);
            assert_eq!(segments_cross(a.a, a.b, b.a, b.b), Some(c.xy));
            let on = |l: &Line| (dist(l.a, c.xy) + dist(c.xy, l.b) - dist(l.a, l.b)).abs() <= VALUE_TOL;
            assert!(on(a) && on(b), "lobe {k}: a crossing on both lines");
        }
        let open = |f: usize| {
            vec![
                RibSpan {
                    s0: 0.0,
                    s1: f64::INFINITY
                };
                got.families[f].len()
            ]
        };
        let all = kept_crossings(&got, [&open(0), &open(1)]).unwrap();
        assert_eq!(
            all.kept.len(),
            got.crossings.len(),
            "lobe {k}: every crossing inside open runs"
        );
        assert!(all.kept.iter().enumerate().all(|(i, c)| c.number == i + 1));
        let none = |f: usize| vec![RibSpan { s0: 0.0, s1: 0.0 }; got.families[f].len()];
        let empty = kept_crossings(&got, [&none(0), &none(1)]).unwrap();
        assert_eq!(
            empty.skipped as usize,
            got.crossings.len(),
            "lobe {k}: none inside empty runs"
        );
        assert!(kept_crossings(&got, [&[], &open(1)]).is_err() || got.crossings.is_empty());
    }
}

/// `segments_cross` leaves out a crossing within EPS of either segment's end, and `raised` follows Python's `%`.
#[test]
fn segment_ends_and_raised_cells() {
    let (a, b) = (Vec2::new(0.0, 0.0), Vec2::new(2.0, 0.0));
    assert_eq!(
        segments_cross(a, b, Vec2::new(1.0, -1.0), Vec2::new(1.0, 1.0)),
        Some(Vec2::new(1.0, 0.0))
    );
    assert_eq!(segments_cross(a, b, Vec2::new(0.0, -1.0), Vec2::new(0.0, 1.0)), None);
    assert_eq!(segments_cross(a, b, Vec2::new(1.0, 0.0), Vec2::new(1.0, 1.0)), None);
    assert_eq!(segments_cross(a, b, Vec2::new(0.0, 1.0), Vec2::new(2.0, 1.0)), None);
    let (ta, tb, m) = (
        i64::from(RoofDims::TILE_A),
        i64::from(RoofDims::TILE_B),
        i64::from(RoofDims::TILE_MOD),
    );
    assert_eq!(raised(0, 0, ta, tb, m), Some(true));
    assert_eq!(raised(-m, 0, ta, tb, m), Some(true));
    assert_eq!(raised(1, 0, ta, tb, m), Some(ta % m == 0));
    assert_eq!(raised(1, 2, ta, tb, 0), None);
    assert_eq!(raised(i64::MAX, 2, 2, tb, m), None);
}

/// The node's build reads the shell element linked from layer 2 and gives `lobe_lines` with no rows or keep-outs.
#[test]
fn the_node_builds_the_lobes_lines() {
    let Oracle { shell, .. } = load();
    let id = ids::link(Layer::Fill, &shell_id().unwrap()).unwrap();
    let out = ElementOut {
        rows: seoul_core::ElementRows::new(seoul_core::ElementId::new(shell_id().unwrap().as_str()).unwrap()),
        keep_outs: Vec::new(),
        facts: shell.clone(),
        layout: (),
    };
    let bytes: Arc<[u8]> = graph::encode(&out).unwrap().into_bytes().into();
    let inputs = BuildInputs::new(BTreeMap::from([(id, bytes)]));
    for k in 0..shell.edges.len() {
        let built = build_lines(&inputs, u32::try_from(k).unwrap()).unwrap();
        let want: LobeLines = lobe_lines(&shell, k).unwrap();
        assert_eq!(built.facts, want);
        assert!(built.rows.parts.is_empty() && built.keep_outs.is_empty());
        assert_eq!(
            built.rows.id.as_str(),
            lines_id(u32::try_from(k).unwrap()).unwrap().as_str()
        );
    }
}
