//! The rib frames against the Python's (package P13): builds the Shell from the seats the dump holds
//! (`oracle/dump_ribframes.py`; its header says how to run it and `oracle/sample_ribframes.py` how the fixture is
//! sampled), the lattice's lines on it and the members' stand-ins, then lays every first family rib and every second
//! (on the first family's frames) and compares within the design's parity tolerance: the stand-ins, each rib's end
//! faces and span, every laid run's ends, faces, crossings and stations (the settle literal), the frames the fixture
//! keeps, each rib's built range, and the kept crossings from the Rust spans. A second family end at a first family
//! rib stops on that rib's frames' planes, not its built solids (design rule B6), so second family runs may differ
//! where that moved a stop: they are counted and printed by kind, and the invariant test holds the rule.
//! SEOUL_ORACLE_RIBFRAMES=<dump.json> cargo test -p seoul-roof --test ribframes_oracle -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod support;

use std::collections::BTreeMap;
use std::path::Path;
use std::sync::Arc;

use geom::pymath::dist;
use geom::{Vec2, Vec3};
use graph::{BuildInputs, InputId};
use kit::Kit;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH, KitDetail};
use seoul_core::facts::shell::{Seat, ShellData, ShellParams};
use seoul_core::oracle::{self, OracleInput};
use seoul_core::sources::kit_path;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_roof::ElementOut;
use seoul_roof::error::RoofError;
use seoul_roof::joint::Section;
use seoul_roof::joint::mitre::Shape;
use seoul_roof::joint::wedge::RunFrame;
use seoul_roof::lattice::crossings::{RibSpan, kept_crossings};
use seoul_roof::lattice::lines::{LobeLines, lobe_lines};
use seoul_roof::lattice::lines_id;
use seoul_roof::names::ids;
use seoul_roof::names::kinds::Layer;
use seoul_roof::names::rows::family::{FIRST, SECOND};
use seoul_roof::primaries::shell_id;
use seoul_roof::ribs::RibKey;
use seoul_roof::ribs::face::{FaceKind, KIND_HUB, KIND_RIB};
use seoul_roof::ribs::frames::{
    LobeCtx, RibFrameSpec, RibFrames, build_crossings, build_ribframes, crossings_id, crossings_of, rib_frames,
    ribframes_id,
};
use seoul_roof::ribs::lay::{BackFn, EndStop, FaceRef, RunFrames, fill_back};
use seoul_roof::ribs::members::Members;
use seoul_roof::ribs::rib::RibRules;
use seoul_roof::ribs::runs::{rib_line, span};
use seoul_roof::ribs::stop::Stop;
use seoul_roofshell::{ShellEval, build_shell};
use serde_json::Value;

/// The env var naming a dump to read instead of [`FIXTURE`].
const ENV: &str = "SEOUL_ORACLE_RIBFRAMES";
/// The committed sample of the dump (under 1 MB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/ribframes.json");
/// The fixture's name in a STALE line.
const NAME: &str = "ribframes";
/// The repo inputs the test reads: Kit.Detail's three tolerances (the seats and params are the dump's, the roof
/// dims code).
const INPUTS: [OracleInput; 3] = [
    OracleInput::Kit(&JOINT_TOL_PATH),
    OracleInput::Kit(&COPLANAR_SET_PATH),
    OracleInput::Kit(&COPLANAR_TOL_PATH),
];
/// The design's parity tolerance (section 9), relative where a value's size passes 1 (S's parity is the spec's 1e-9
/// relative, seoul-roofshell's oracle). Deviations past it are counted and printed, not failed: the frames read S's
/// normal by central differences and cut lines nearly parallel to the spines (spans to about 1e-7), and the
/// golden-section stations of `rise_split` resolve a smooth peak only to about the square root of S's noise (stations,
/// frames and extents to a few 1e-4 on the fixture).
const VALUE_TOL: f64 = 1e-9;
/// What fails: a deviation the game could show, one step of the output lattice (`geom::lattice::MILLI`).
const SHOWN: f64 = 1.0 / geom::lattice::MILLI as f64;

/// The parity tolerance at `want`'s size ([`VALUE_TOL`]).
fn tol(want: f64) -> f64 {
    VALUE_TOL * want.abs().max(1.0)
}

/// The dump and what the Rust builds from it.
struct Oracle {
    dump: Value,
    shell: ShellData,
    rules: RibRules,
    members: Members,
    /// Kit.Detail's `COPLANAR_TOL`, which the rules halve.
    coplanar_tol: f64,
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
fn v3(v: &Value) -> Vec3 {
    let a = arr(v);
    Vec3::new(num(&a[0]), num(&a[1]), num(&a[2]))
}

/// The dump, or `None` when the fixture is stale (its line printed).
fn oracle(check: bool) -> Option<Oracle> {
    let repo = support::repo();
    if check && !oracle::fresh(NAME, Path::new(FIXTURE), &repo, &INPUTS).unwrap() {
        return None;
    }
    let path = std::env::var(ENV).unwrap_or_else(|_| FIXTURE.to_owned());
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let root: Vec2 = serde_json::from_value(dump["root"].clone()).unwrap();
    let params: ShellParams = serde_json::from_value(dump["params"].clone()).unwrap();
    let seats: Vec<Seat> = serde_json::from_value(dump["seats"].clone()).unwrap();
    let shell = build_shell(root, seats, params).unwrap();
    let kit = Kit::load(&repo).unwrap();
    let d = KitDetail::load(&kit).unwrap();
    let rules = RibRules::new(d.joint_tol.value, d.coplanar_set.value, d.coplanar_tol.value);
    let sections: Vec<Section> = shell
        .seats
        .iter()
        .map(|s| Section {
            w: s.spine_section.w,
            h: s.spine_section.h,
        })
        .collect();
    let members = Members::stand_ins(&shell, &sections).unwrap();
    Some(Oracle {
        dump,
        shell,
        rules,
        members,
        coplanar_tol: d.coplanar_tol.value,
    })
}

/// The worst deviation per family of values, the values past the parity tolerance, and the mismatches by kind.
#[derive(Default)]
struct Tally {
    worst: BTreeMap<&'static str, f64>,
    past: BTreeMap<&'static str, usize>,
    off: BTreeMap<String, usize>,
    turns: usize,
    /// First family ribs whose runs the Rust lays otherwise than the Python, matched by the Python's fill turn.
    first_turned: usize,
}

impl Tally {
    fn record(&mut self, what: &'static str, d: f64, want: f64) {
        let e = self.worst.entry(what).or_insert(0.0);
        *e = e.max(d);
        if d > tol(want) {
            *self.past.entry(what).or_insert(0) += 1;
        }
    }
    fn abs(&mut self, what: &'static str, at: &str, got: f64, want: f64) {
        let d = (got - want).abs();
        assert!(d <= SHOWN, "{what} {at}: {got} against the Python's {want} ({d})");
        self.record(what, d, want);
    }
    fn v3(&mut self, what: &'static str, at: &str, got: Vec3, want: Vec3) {
        self.abs(what, at, got.x, want.x);
        self.abs(what, at, got.y, want.y);
        self.abs(what, at, got.z, want.z);
    }
    /// Whether `got` is within a lattice step of `want`, recording its deviation when it is.
    fn near(&mut self, what: &'static str, got: f64, want: f64) -> bool {
        let d = (got - want).abs();
        if d > SHOWN {
            return false;
        }
        self.record(what, d, want);
        true
    }
    fn miss(&mut self, kind: String) {
        *self.off.entry(kind).or_insert(0) += 1;
    }
}

fn check_box(t: &mut Tally, what: &'static str, at: &str, got: &Shape, want: &Value) {
    t.v3(what, at, got.c, v3(&want["c"]));
    t.v3(what, at, got.ex, v3(&want["ex"]));
    t.v3(what, at, got.ey, v3(&want["ey"]));
    let size = arr(&want["size"]);
    for (g, w) in got.size.iter().zip(size) {
        t.abs(what, at, *g, num(w));
    }
}

/// A face's kind as the Python names it, and its key; a rib face's key is its crossing's NODE number (0 when the
/// ribs only come close), from `numbers` by (first place, second place).
fn face_key(f: FaceRef, second: usize, numbers: &BTreeMap<(usize, usize), usize>) -> (&'static str, usize) {
    match f.kind {
        FaceKind::Rib => (KIND_RIB, numbers.get(&(f.key, second)).copied().unwrap_or(0)),
        k => (k.py_name(), f.key),
    }
}

fn want_face(v: &Value) -> Option<(String, usize)> {
    (!v.is_null()).then(|| (v["kind"].as_str().unwrap().to_owned(), int(&v["key"])))
}

/// Whether an end differs from the Python's only by the draw-back of a fill whose top lies at the piece's end alone
/// (its bottom edge lagging): the fill stands no higher than the piece's end, so the exact turn is 0, which the Rust
/// takes, while the Python measures its top points' reach from the corners as rows give them, and where that rounds
/// above 0 it divides by it and turns the fill by up to a right angle, drawing the end back by up to the rib's depth.
/// `moved` is the Python's range end less the Rust's along the line (either way: a test lays the Python's turn as the
/// full depth too).
fn unturned(rules: &RibRules, run: &RunFrames, stop: &EndStop, moved: f64) -> bool {
    let k = stop.piece;
    let degenerate = !stop.stop.across
        && stop.stop.far > 0.0
        && stop.stop.fill > rules.coplanar_set
        && (stop.back == 0.0 || stop.back == rules.sec.h);
    let (Some(f), Some(w)) = (run.frames.get(k), run.stations.get(k..k + 2)) else {
        return false;
    };
    let along = moved * f.length / (w[1] - w[0]);
    degenerate && along.abs() <= rules.sec.h + SHOWN
}

/// A fill's draw-back as the Python's rounding may give it: the rib's depth where the fill's top lies at the piece's
/// end alone ([`unturned`]), else the exact one.
fn rounded_back(sh: &ShellData, rules: &RibRules, f: &RunFrame, stop: &Stop, high: bool) -> Result<f64, RoofError> {
    if !stop.across && stop.far > 0.0 {
        return Ok(rules.sec.h);
    }
    fill_back(sh, rules, f, stop, high)
}

/// The lobe's ribs laid: every first family rib, then every second on them.
fn lay_lobe(o: &Oracle, lines: &LobeLines, back: BackFn) -> [Vec<RibFrames>; 2] {
    let c = LobeCtx {
        sh: &o.shell,
        rules: &o.rules,
        members: &o.members,
        lines,
        back,
    };
    let firsts: Vec<RibFrames> = (0..lines.families[0].len())
        .map(|i| rib_frames(&c, FIRST, i, &[]).unwrap())
        .collect();
    let seconds = (0..lines.families[1].len())
        .map(|j| rib_frames(&c, SECOND, j, &firsts).unwrap())
        .collect();
    [firsts, seconds]
}

/// The Python's laid runs of one rib, each with the run it was first guessed as when past_end moved it.
fn python_runs(runs: &[Value], family: u32, index: usize) -> Vec<(&Value, Option<&Value>)> {
    let mine: Vec<&Value> = runs
        .iter()
        .filter(|r| int(&r["family"]) == family as usize && int(&r["index"]) == index)
        .collect();
    let mut out = Vec::new();
    let mut i = 0;
    while i < mine.len() {
        if mine[i]["moved"].is_null() {
            out.push((mine[i], None));
            i += 1;
        } else {
            out.push((mine[i + 1], Some(mine[i])));
            i += 2;
        }
    }
    out
}

/// One laid run against the Python's; `Err` names the first thing that differs.
fn check_run(
    t: &mut Tally,
    got: &RunFrames,
    (want, guess): (&Value, Option<&Value>),
    second: usize,
    numbers: &BTreeMap<(usize, usize), usize>,
) -> Result<(), &'static str> {
    if got.moved_from.is_some() != guess.is_some() {
        return Err("past_end");
    }
    if let (Some(g), Some(w)) = (got.moved_from, guess)
        && !(t.near("runs", g.s0, num(&w["a"])) && t.near("runs", g.s1, num(&w["b"])))
    {
        return Err("guessed ends");
    }
    if !(t.near("runs", got.a, num(&want["a"])) && t.near("runs", got.b, num(&want["b"]))) {
        return Err("ends");
    }
    for (g, w) in [(got.start, &want["start"]), (got.end, &want["end"])] {
        let g = g.map(|f| face_key(f, second, numbers));
        if g.map(|(k, n)| (k.to_owned(), n)) != want_face(w) {
            return Err("faces");
        }
    }
    let ss = arr(&want["ss"]);
    if got.stations.len() != ss.len() {
        return Err("station count");
    }
    for (g, w) in got.stations.iter().zip(ss) {
        if !t.near("stations", *g, num(w)) {
            return Err("stations");
        }
    }
    let at: Vec<usize> = arr(&want["at"]).iter().map(|p| int(&arr(p)[1])).collect();
    let mut mine: Vec<usize> = got.crossings.iter().map(|&(_, i)| i).collect();
    mine.sort_unstable();
    let mut at = at;
    at.sort_unstable();
    if mine != at {
        return Err("crossing stations");
    }
    if let Some(frames) = want["frames"].as_array() {
        if frames.len() != got.frames.len() {
            return Err("frame count");
        }
        for (g, w) in got.frames.iter().zip(frames) {
            let w: Vec<f64> = arr(w).iter().map(num).collect();
            let vals = [
                g.o.x, g.o.y, g.o.z, g.t.x, g.t.y, g.t.z, g.up.x, g.up.y, g.up.z, g.length,
            ];
            if !vals.iter().zip(&w).all(|(a, b)| t.near("frames", *a, *b)) {
                return Err("frames");
            }
        }
    }
    Ok(())
}

#[test]
fn ribframes_match_the_python() {
    let Some(o) = oracle(true) else { return };
    let values = &o.dump["values"];
    let mut t = Tally::default();
    t.abs("values", "RIB_RISE", o.rules.rib_rise, num(&values["RIB_RISE"]));
    t.abs("values", "JOINT_TOL", o.rules.joint_tol, num(&values["JOINT_TOL"]));
    t.abs(
        "values",
        "COPLANAR_SET",
        o.rules.coplanar_set,
        num(&values["COPLANAR_SET"]),
    );
    t.abs("values", "sag", o.rules.sag, num(&values["sag"]));
    t.abs("values", "slack", o.rules.slack, num(&values["slack"]));
    t.abs("values", "reach", o.members.reach, num(&values["reach"]));
    assert_eq!(int(&values["EDGE_SAMPLES"]), RoofDims::EDGE_SAMPLES as usize);
    assert_eq!(o.dump["kinds"]["rib"].as_str(), Some(KIND_RIB));
    assert_eq!(o.dump["kinds"]["hub"].as_str(), Some(KIND_HUB));
    let boxes = &o.dump["members"];
    for (what, got, want) in [
        ("spine boxes", &o.members.spine_boxes, &boxes["spine_boxes"]),
        ("chord boxes", &o.members.chord_boxes, &boxes["chord_boxes"]),
    ] {
        assert_eq!(got.len(), arr(want).len(), "{what}");
        for (i, (g, w)) in got.iter().zip(arr(want)).enumerate() {
            check_box(&mut t, "boxes", &format!("{what} {i}"), g, w);
        }
    }
    let (mut runs_n, mut stations_n, mut kept_n) = (0, 0, 0);
    let (mut laid_stations, mut python_stations, mut moved, mut largest) = ([0; 2], [0; 2], [(0, 0); 2], 0.0_f64);
    for (k, want) in arr(&o.dump["lobes"]).iter().enumerate() {
        let lines = lobe_lines(&o.shell, k).unwrap();
        for fam in [FIRST, SECOND] {
            let want_lines = arr(&want["lines"][fam as usize]);
            let want_spans = arr(&want["spans"][fam as usize]);
            for (i, line) in lines.families[fam as usize].iter().enumerate() {
                let at = format!("lobe {k} family {fam} rib {i}");
                let r = rib_line(&o.members, fam, i, line).unwrap();
                for (g, w) in [(&r.start, &want_lines[i]["start"]), (&r.end, &want_lines[i]["end"])] {
                    assert_eq!(
                        (g.kind.py_name(), g.key),
                        (w["kind"].as_str().unwrap(), int(&w["key"])),
                        "{at}"
                    );
                    t.v3("faces", &at, g.near.q, v3(&w["q"]));
                    t.v3("faces", &at, g.near.m, v3(&w["m"]));
                }
                let sp = span(&o.shell, &o.rules, &o.members, &r).unwrap();
                let w = &want_spans[i];
                t.abs("spans", &at, sp.s0, num(&w["s0"]));
                t.abs("spans", &at, sp.s1, num(&w["s1"]));
                for (g, w) in [(&sp.start, &w["start"]), (&sp.end, &w["end"])] {
                    assert_eq!(
                        (g.kind.py_name(), g.key),
                        (w["kind"].as_str().unwrap(), int(&w["key"])),
                        "{at} span"
                    );
                }
            }
        }
        let laid = lay_lobe(&o, &lines, fill_back);
        let rounded = lay_lobe(&o, &lines, rounded_back);
        let kept = crossings_of(&lines, &laid.iter().flatten().cloned().collect::<Vec<_>>()).unwrap();
        let python_spans = |fam: usize| -> Vec<RibSpan> {
            arr(&want["spans"][fam])
                .iter()
                .map(|s| RibSpan {
                    s0: num(&s["s0"]),
                    s1: num(&s["s1"]),
                })
                .collect()
        };
        let python_kept = kept_crossings(&lines, [&python_spans(0), &python_spans(1)]).unwrap();
        assert_eq!(kept.skipped, python_kept.skipped, "lobe {k}: N_SKIPPED");
        assert_eq!(kept.kept.len(), python_kept.kept.len(), "lobe {k}: kept");
        for (g, w) in kept.kept.iter().zip(&python_kept.kept) {
            assert_eq!((g.number, g.at.first, g.at.second), (w.number, w.at.first, w.at.second));
        }
        kept_n += kept.kept.len();
        let numbers: BTreeMap<(usize, usize), usize> = kept
            .kept
            .iter()
            .map(|c| ((c.at.first, c.at.second), c.number))
            .collect();
        let runs = arr(&want["runs"]);
        for fam in [FIRST, SECOND] {
            let f = fam as usize;
            for r in laid[f].iter().flat_map(|rf| &rf.runs) {
                laid_stations[f] += r.stations.len().saturating_sub(2);
                if let Some(g) = r.moved_from {
                    moved[f].0 += 1;
                    largest = largest.max((g.s0 - r.a).abs()).max((g.s1 - r.b).abs());
                }
            }
            for r in runs.iter().filter(|r| int(&r["family"]) == f) {
                if r["moved"].is_null() {
                    python_stations[f] += arr(&r["ss"]).len().saturating_sub(2);
                } else {
                    moved[f].1 += 1;
                }
            }
        }
        for fam in [FIRST, SECOND] {
            let extents = arr(&want["extents"][fam as usize]);
            for (i, exact) in laid[fam as usize].iter().enumerate() {
                let at = format!("lobe {k} family {fam} rib {i}");
                let py = python_runs(runs, fam, exact.rib.index as usize);
                let second = if fam == SECOND { i } else { usize::MAX };
                let same = |t: &mut Tally, rf: &RibFrames| -> Result<(), &'static str> {
                    if rf.runs.len() != py.len() {
                        return Err("run count");
                    }
                    for (g, w) in rf.runs.iter().zip(&py) {
                        check_run(t, g, *w, second, &numbers)?;
                    }
                    Ok(())
                };
                let mut rf = exact;
                if let Err(why) = same(&mut t, exact) {
                    if fam == FIRST {
                        rf = &rounded[0][i];
                        assert!(same(&mut t, rf).is_ok(), "{at}: {why} differs from the Python's");
                        t.first_turned += 1;
                    } else if same(&mut Tally::default(), &rounded[1][i]).is_ok() {
                        t.miss(format!("family {fam}: {why}, as the Python's fill turn gives"));
                    } else {
                        t.miss(format!("family {fam}: {why}"));
                    }
                }
                runs_n += rf.runs.len();
                stations_n += rf
                    .runs
                    .iter()
                    .map(|g| g.stations.len().saturating_sub(2))
                    .sum::<usize>();
                let want_ext = &extents[i];
                let ends_ok = |t: &mut Tally, rf: &RibFrames| -> bool {
                    match (rf.extent, want_ext.as_array()) {
                        (None, None) => true,
                        (Some(e), Some(w)) => [
                            (
                                e.0,
                                num(&w[0]),
                                rf.runs.first().and_then(|r| r.stops[0].map(|s| (r, s))),
                            ),
                            (e.1, num(&w[1]), rf.runs.last().and_then(|r| r.stops[1].map(|s| (r, s)))),
                        ]
                        .into_iter()
                        .all(|(got, want, stop)| {
                            t.near("extents", got, want)
                                || stop.is_some_and(|(run, stop)| {
                                    let turned = unturned(&o.rules, run, &stop, want - got);
                                    t.turns += usize::from(turned);
                                    turned
                                })
                        }),
                        _ => false,
                    }
                };
                if !ends_ok(&mut t, rf) {
                    if fam == FIRST {
                        let r = &rounded[0][i];
                        assert!(
                            same(&mut t, r).is_ok() && ends_ok(&mut t, r),
                            "{at}: extent {:?} against the Python's {want_ext}",
                            rf.extent
                        );
                        t.turns += 1;
                    } else if ends_ok(&mut Tally::default(), &rounded[1][i]) {
                        t.miss(format!("family {fam}: extent, as the Python's fill turn gives"));
                    } else {
                        t.miss(format!("family {fam}: extent"));
                    }
                }
            }
        }
    }
    println!("ribframes: {runs_n} laid runs, {stations_n} inner stations, {kept_n} kept crossings (as compared)");
    println!(
        "as the nodes build them: inner stations by family {laid_stations:?} against the Python's {python_stations:?}; \
         runs past_end moved by family (Rust, Python) {moved:?}, the largest move {largest}; first family ribs laid \
         otherwise than the Python where its fill turn differs: {}",
        t.first_turned
    );
    println!("worst deviations: {:?}", t.worst);
    println!("values past {VALUE_TOL} (relative past 1): {:?}", t.past);
    println!(
        "ends whose fill turn the Python's rounding decides (the Rust's exact 0, the Python's up to RIB_H): {}",
        t.turns
    );
    println!(
        "second family differences (rule B6, or the fill turn where named): {:?}",
        t.off
    );
}

/// Rule B6: a second family end at a first family rib stops on that rib's frames' planes (or a member's solid it meets
/// first), never on built solids; and a first family rib's crossings hold stations.
#[test]
fn second_ends_stop_on_first_planes() {
    let Some(o) = oracle(false) else { return };
    let mut checked = 0;
    for k in 0..arr(&o.dump["lobes"]).len() {
        let lines = lobe_lines(&o.shell, k).unwrap();
        let [firsts, seconds] = lay_lobe(&o, &lines, fill_back);
        for f in &firsts {
            for run in &f.runs {
                for &(_, i) in &run.crossings {
                    assert!(i > 0 && i + 1 < run.stations.len(), "a crossing at a run's end");
                }
            }
        }
        for s in &seconds {
            for run in &s.runs {
                for (face, stop) in [(run.start, run.stops[0]), (run.end, run.stops[1])] {
                    let (Some(face), Some(stop)) = (face, stop) else {
                        continue;
                    };
                    if face.kind != FaceKind::Rib || stop.landed {
                        continue;
                    }
                    let first = &firsts[face.key];
                    let on_first = first.pieces().iter().any(|(_, _, f)| {
                        [1.0, -1.0].iter().any(|&sign| {
                            let m = f.b * sign;
                            let q = f.o + m * (o.rules.sec.w / 2.0);
                            m == stop.stop.met.m && q == stop.stop.met.q
                        })
                    });
                    let on_member = o.members.placed.iter().any(|p| p.solid.contains(&stop.stop.met));
                    let on_fallback = {
                        let met = stop.stop.met;
                        let p = met.q - met.m * (o.rules.sec.w / 2.0);
                        let line = &lines.families[0][face.key];
                        let d = (line.b - line.a) * (1.0 / dist(line.a, line.b));
                        let (_, _, b) = o.shell.frame(p.plan(), d).unwrap();
                        b == met.m || b * -1.0 == met.m
                    };
                    assert!(
                        on_first || on_member || on_fallback,
                        "lobe {k} second rib {}: a stop off every first family plane",
                        s.pos
                    );
                    checked += 1;
                }
            }
        }
    }
    assert!(checked > 0, "no second family end met a first family rib");
    println!("{checked} second family ends at first family ribs, each on the first's frame planes");
}

/// An element's output as the graph carries it.
fn encoded<F: serde::Serialize>(id: &graph::NodeId, facts: F) -> Arc<[u8]> {
    let out = ElementOut {
        rows: seoul_core::ElementRows::new(seoul_core::ElementId::new(id.as_str()).unwrap()),
        keep_outs: Vec::new(),
        facts,
        layout: (),
    };
    graph::encode(&out).unwrap().into_bytes().into()
}

/// The nodes' builds read their inputs and give what the pure functions give: lobe 0's ribs (a SECOND rib on every
/// FIRST frame) and its kept crossings.
#[test]
fn the_nodes_build_the_frames_and_the_crossings() {
    let Some(o) = oracle(false) else { return };
    let lobe = 0;
    let lines = lobe_lines(&o.shell, lobe).unwrap();
    let k = u32::try_from(lobe).unwrap();
    let mut values = BTreeMap::new();
    values.insert(
        ids::link(Layer::Fill, &shell_id().unwrap()).unwrap(),
        encoded(&shell_id().unwrap(), o.shell.clone()),
    );
    values.insert(
        ids::link(Layer::Fill, &lines_id(k).unwrap()).unwrap(),
        encoded(&lines_id(k).unwrap(), lines.clone()),
    );
    for (path, value) in [
        (&JOINT_TOL_PATH, o.rules.joint_tol),
        (&COPLANAR_SET_PATH, o.rules.coplanar_set),
        (&COPLANAR_TOL_PATH, o.coplanar_tol),
    ] {
        let bytes: Arc<[u8]> = graph::encode(&value).unwrap().into_bytes().into();
        values.insert(InputId::Source(kit_path(path).unwrap()), bytes);
    }
    let [firsts, seconds] = lay_lobe(&o, &lines, fill_back);
    for f in &firsts {
        let id = ribframes_id(f.rib).unwrap();
        values.insert(ids::link(Layer::Fill, &id).unwrap(), encoded(&id, f.clone()));
    }
    let inputs = BuildInputs::new(values.clone());
    let first_index: Vec<u32> = firsts.iter().map(|f| f.rib.index).collect();
    let spec = |rib: RibKey| RibFrameSpec {
        rib,
        tiles: Vec::new(),
        first: if rib.family == SECOND {
            first_index.clone()
        } else {
            Vec::new()
        },
    };
    for want in [&firsts[0], &seconds[seconds.len() / 2]] {
        let built = build_ribframes(&inputs, &spec(want.rib)).unwrap();
        assert_eq!(&built.facts, want);
        assert!(built.rows.parts.is_empty() && built.keep_outs.is_empty());
        assert_eq!(built.rows.id.as_str(), ribframes_id(want.rib).unwrap().as_str());
    }
    for f in &seconds {
        let id = ribframes_id(f.rib).unwrap();
        values.insert(ids::link(Layer::Fill, &id).unwrap(), encoded(&id, f.clone()));
    }
    let ribs: Vec<RibKey> = firsts.iter().chain(&seconds).map(|f| f.rib).collect();
    let built = build_crossings(&BuildInputs::new(values), k, &ribs).unwrap();
    let all: Vec<RibFrames> = firsts.iter().chain(&seconds).cloned().collect();
    assert_eq!(built.facts, crossings_of(&lines, &all).unwrap());
    assert_eq!(built.rows.id.as_str(), crossings_id(k).unwrap().as_str());
}
