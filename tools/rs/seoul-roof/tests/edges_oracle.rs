//! The edges against the Python (package P10): the dump `oracle/dump_edges.py` writes (its header says how to run it),
//! the committed fixture ([`FIXTURE`]) or the dump `SEOUL_ORACLE_EDGES` names. The Shell is built from the dumped
//! seats; the end frames, every mouth and the arrival with its return, the tower edges, the spine lights, the return's
//! light band and every row are compared with the Python's plan under the design's rules (decision 1: no fin holes;
//! rule A8: the Python's fixed point run to convergence, which the closed form computes) within the parity
//! tolerance, rows within half the lattice's step, discrete structure exactly. Then the shipped Python's rows (fin
//! holes and `SOLVE_STEPS` as committed) are set beside the Rust's, model by model, for the diff report.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod edges_dump;
mod support;

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use edges_dump::rows::{RowList, compare_rows, python_rows, rust_rows, shipped_diff};
use edges_dump::{Check, PARITY, arr, curves, idx, num, shell, shoes};
use kit::Kit;
use seoul_core::ElementId;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_SECTION_PATH, JOINT_TOL_PATH};
use seoul_core::facts::SpineCurve;
use seoul_core::facts::mouth::StationJoint;
use seoul_core::oracle::{self, OracleInput};
use seoul_core::rows::writer::ElementWriter;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_roof::edges::arrival::{Return, arrival};
use seoul_roof::edges::consts::{EdgeKit, FIT_TOL, KIT_PATHS};
use seoul_roof::edges::emit::{Beam, beam_rows, model, sid, spine_rows, tower_rows};
use seoul_roof::edges::frames::{BeamEnd, Wedge, end_frames};
use seoul_roof::edges::lights::spine_lights;
use seoul_roof::edges::lineband::line_band;
use seoul_roof::edges::mouth::{Mouth, mouth};
use seoul_roof::edges::tower::tower_edge;
use seoul_roof::edges::{checks, wall_shoes};
use seoul_roof::names::rows::source;
use seoul_roofshell::ShellEval;
use serde_json::Value;

/// The env var naming a dump to read instead of [`FIXTURE`].
const ORACLE: &str = "SEOUL_ORACLE_EDGES";
/// The committed dump (whole: it is under 1 MB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/edges.json");
/// The fixture's name in a STALE line.
const NAME: &str = "edges";
/// The repo inputs the test reads: the Kit values of [`EdgeKit`] (the seats, curves and shoes are the dump's).
const INPUTS: [OracleInput; 5] = [
    OracleInput::Kit(&JOINT_TOL_PATH),
    OracleInput::Kit(&COPLANAR_SET_PATH),
    OracleInput::Kit(&JOINT_SECTION_PATH),
    OracleInput::Kit(&JOINT_ASPECT_PATH),
    OracleInput::Kit(&COPLANAR_TOL_PATH),
];

fn kit() -> EdgeKit {
    let k = Kit::load(&support::repo()).unwrap();
    let [tol, set, section, aspect, coplanar] = KIT_PATHS.map(|p| k.number(p).unwrap());
    EdgeKit {
        joint_tol: tol,
        coplanar_set: set,
        joint_section: section,
        joint_aspect: aspect,
        coplanar_tol: coplanar,
    }
}

fn wedge(c: &mut Check, at: &str, want: &Value, got: &Wedge) {
    c.v3(&format!("{at}.r"), &want["r"], got.r);
    c.v3(&format!("{at}.u"), &want["u"], got.u);
    c.v3(&format!("{at}.f"), &want["f"], got.f);
    c.num(&format!("{at}.thick"), &want["thick"], got.thick);
}

fn wedges(c: &mut Check, at: &str, want: &Value, got: &[Wedge]) {
    if c.count(at, want, got.len()) {
        for (k, w) in got.iter().enumerate() {
            wedge(c, &format!("{at}[{k}]"), &want[k], w);
        }
    }
}

fn end(c: &mut Check, at: &str, want: &Value, got: &BeamEnd, kit: &EdgeKit) {
    c.same(&format!("{at}.tower"), want["tower"].as_str(), Some(got.tower.key()));
    c.same(&format!("{at}.role"), want["role"].as_str(), Some(got.role.name()));
    c.v3(&format!("{at}.face"), &want["face"], got.face);
    c.v2(&format!("{at}.dir"), &want["dir"], got.dir);
    c.v2(&format!("{at}.inward"), &want["inward"], got.inward);
    c.pairs3(
        &format!("{at}.plate"),
        &Value::Array(vec![want["plate"].clone()]),
        &[got.plate],
    );
    wedges(c, &format!("{at}.wedges"), &want["wedges"], &got.wedges);
    c.v3(&format!("{at}.start"), &want["start"], got.start);
    let cut = &want["cut"];
    match &got.cut {
        None => c.same(&format!("{at}.cut"), arr(&cut[0]).len(), 0),
        Some(k) => {
            c.poly(&format!("{at}.cut.plate"), &cut[0], &k.plate);
            c.poly(&format!("{at}.cut.fill"), &cut[1], k.fill_kept(kit.coplanar_set));
        }
    }
}

fn joints(c: &mut Check, at: &str, want: &Value, got: &[StationJoint]) {
    if c.count(at, want, got.len()) {
        for (k, j) in got.iter().enumerate() {
            c.v3(&format!("{at}[{k}].at"), &want[k]["at"], j.at);
            c.num(&format!("{at}[{k}].pull"), &want[k]["pull"], j.pull);
            c.pairs3(
                &format!("{at}[{k}].core"),
                &Value::Array(vec![want[k]["core"].clone()]),
                &[j.core],
            );
        }
    }
}

fn nums(c: &mut Check, at: &str, want: &Value, got: &[f64]) {
    if c.count(at, want, got.len()) {
        for (k, g) in got.iter().enumerate() {
            c.num(&format!("{at}[{k}]"), &want[k], *g);
        }
    }
}

fn indices(v: &Value) -> Vec<usize> {
    arr(v).iter().map(idx).collect()
}

fn mouth_plan(c: &mut Check, want: &Value, m: &Mouth, kit: &EdgeKit) {
    let at = m.name.as_str();
    c.same(&format!("{at}.name"), want["name"].as_str(), Some(at));
    for (k, e) in m.ends.iter().enumerate() {
        end(c, &format!("{at}.ends[{k}]"), &want["ends"][k], e, kit);
    }
    c.pairs3(&format!("{at}.lengths"), &want["lengths"], &m.lengths);
    joints(c, &format!("{at}.joints"), &want["joints"], &m.joints);
    c.pairs3(&format!("{at}.strips"), &want["strips"], &m.strips);
    wedges(c, &format!("{at}.fills"), &want["fills"], &m.fills);
    nums(c, &format!("{at}.at"), &want["at"], &m.at);
    c.same(&format!("{at}.lit"), indices(&want["lit"]), m.lit.clone());
    c.pairs3(&format!("{at}.uplights"), &want["uplights"], &m.uplights);
    c.num(&format!("{at}.length"), &want["length"], m.length);
    nums(c, &format!("{at}.shoes"), &want["shoes"], &m.shoes);
    let wins: Vec<f64> = m.windows.iter().flat_map(|w| [w.0, w.1]).collect();
    let want_wins = Value::Array(arr(&want["windows"]).iter().flat_map(|w| arr(w).clone()).collect());
    nums(c, &format!("{at}.windows"), &want_wins, &wins);
}

fn return_plan(c: &mut Check, want: &Value, r: &Return, kit: &EdgeKit) {
    let at = r.name.as_str();
    end(c, &format!("{at}.ends[0]"), &want["ends"][0], &r.end, kit);
    c.pairs3(&format!("{at}.lengths"), &want["lengths"], &[r.length]);
    joints(
        c,
        &format!("{at}.joints"),
        &want["joints"],
        std::slice::from_ref(&r.joint),
    );
    c.pairs3(&format!("{at}.strips"), &want["strips"], &r.strips);
    wedges(c, &format!("{at}.fills"), &want["fills"], &r.fills);
    nums(c, &format!("{at}.at"), &want["at"], &[r.at]);
    c.same(&format!("{at}.lit"), indices(&want["lit"]), r.lit.clone());
    c.pairs3(&format!("{at}.uplights"), &want["uplights"], &r.uplights);
    c.num(&format!("{at}.length"), &want["length"], r.span);
}

#[test]
fn edges_match_the_python() {
    let path = std::env::var(ORACLE).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), &support::repo(), &INPUTS).unwrap() {
        return;
    }
    let d: Value = serde_json::from_str(&fs::read_to_string(&path).unwrap()).unwrap();
    let kit = kit();
    let mut c = Check::default();
    for (key, k) in [("JOINT_TOL", kit.joint_tol), ("COPLANAR_SET", kit.coplanar_set)] {
        c.num(&format!("kit.{key}"), &d["kit"][key], k);
    }
    c.num("kit.JOINT_SECTION", &d["kit"]["JOINT_SECTION"], kit.joint_section);
    c.num("kit.COPLANAR_TOL", &d["kit"]["COPLANAR_TOL"], kit.coplanar_tol);
    let s = shell(&d);
    let order: Vec<&str> = s.seats.iter().map(|q| q.key.key()).collect();
    c.same(
        "order",
        arr(&d["order"]).iter().map(|v| v.as_str().unwrap()).collect::<Vec<_>>(),
        order,
    );
    let shoes = shoes(&d);
    let ours = wall_shoes();
    c.same("shoes.count", shoes.angles.len(), ours.angles.len());
    for (k, (a, b)) in shoes.angles.iter().zip(&ours.angles).enumerate() {
        c.within(&format!("shoes.angles[{k}]"), *a, *b, edges_dump::PARITY);
    }
    c.same(
        "shoes.reach",
        (shoes.reach, shoes.end_reach),
        (ours.reach, ours.end_reach),
    );

    let frames = end_frames(&s).unwrap();
    for (i, pair) in frames.iter().enumerate() {
        for (side, f) in pair.iter().enumerate() {
            let want = &d["end_frames"][2 * i + side];
            c.v3(&format!("end_frames[{i}][{side}].face"), &want["face"], f.point);
            c.v2(&format!("end_frames[{i}][{side}].dir"), &want["dir"], f.dir);
        }
    }

    let plan = &d["plan"];
    let curves: Vec<SpineCurve> = curves(&d);
    let mut got_rows: BTreeMap<String, RowList> = BTreeMap::new();
    let mut ret_seen = 0;
    for k in 0..s.seats.len() {
        let mut w = ElementWriter::new(ElementId::new(format!("seoul.roof.mouth.k{k}")).unwrap());
        let m = if s.return_edge(k).is_some() {
            let (m, r) = arrival(&s, k, &shoes, &kit).unwrap();
            return_plan(&mut c, &plan["returns"][ret_seen], &r, &kit);
            let band = line_band(&r).unwrap();
            let want = &d["line_bands"][ret_seen];
            c.v3("line_band.a", &want["a"], band.a);
            c.v3("line_band.b", &want["b"], band.b);
            c.num("line_band.under", &want["under"], band.under);
            c.num("line_band.half_w", &want["half_w"], band.half_w);
            c.num("line_band.depth", &want["depth"], band.depth);
            let top = num(&want["under"]) + num(&want["depth"]);
            c.within(
                "the fact's top (the brace's under + depth)",
                top,
                band.fact().unwrap().top,
                PARITY,
            );
            checks::light_line(&r.name, &[r.at], &r.lit, r.span).unwrap();
            checks::uplight_count(&r.name, r.uplights.len(), &[], r.span).unwrap();
            let at = model(&mut w, &r.name, sid(source::RETURN_EDGE, k).unwrap()).unwrap();
            beam_rows(&mut w, &at, &Beam::from(&r), &kit).unwrap();
            ret_seen += 1;
            m
        } else {
            mouth(&s, k, &shoes, &kit).unwrap()
        };
        mouth_plan(&mut c, &plan["mouths"][k], &m, &kit);
        checks::light_line(&m.name, &m.at, &m.lit, m.length).unwrap();
        checks::uplight_count(&m.name, m.uplights.len(), &m.windows, m.length).unwrap();
        checks::uplight_window(&m).unwrap();
        let at = model(&mut w, &m.name, sid(source::MOUTH_EDGE, k).unwrap()).unwrap();
        beam_rows(&mut w, &at, &Beam::from(&m), &kit).unwrap();
        rust_rows(&w.finish(), &mut got_rows);
    }
    c.same("returns", arr(&plan["returns"]).len(), ret_seen);

    for (i, want) in arr(&plan["towers"]).iter().enumerate() {
        let te = tower_edge(&s, i, &frames[i], &curves[i], &kit).unwrap();
        let at = te.name.clone();
        c.same(&format!("{at}.name"), want["name"].as_str(), Some(at.as_str()));
        c.num(&format!("{at}.z0"), &want["z0"], te.z0);
        c.num(&format!("{at}.z1"), &want["z1"], te.z1);
        c.num(&format!("{at}.gap"), &want["gap"], te.gap);
        if c.count(&format!("{at}.runs"), &want["runs"], te.runs.len()) {
            for (r, run) in te.runs.iter().enumerate() {
                let wr = &want["runs"][r];
                if c.count(&format!("{at}.runs[{r}].quads"), &wr["quads"], run.quads.len()) {
                    for (q, poly) in run.quads.iter().enumerate() {
                        c.poly(&format!("{at}.runs[{r}].quads[{q}]"), &wr["quads"][q], poly);
                    }
                }
                if c.count(&format!("{at}.runs[{r}].inner"), &wr["inner"], run.inner.len()) {
                    for (q, ab) in run.inner.iter().enumerate() {
                        c.poly(&format!("{at}.runs[{r}].inner[{q}]"), &wr["inner"][q], ab);
                    }
                }
                if c.count(&format!("{at}.runs[{r}].uplights"), &wr["uplights"], run.uplights.len()) {
                    for (q, (p, yaw)) in run.uplights.iter().enumerate() {
                        c.v2(&format!("{at}.runs[{r}].uplights[{q}].c"), &wr["uplights"][q][0], *p);
                        c.num(
                            &format!("{at}.runs[{r}].uplights[{q}].yaw"),
                            &wr["uplights"][q][1],
                            *yaw,
                        );
                    }
                }
            }
        }
        let mut w = ElementWriter::new(ElementId::new(format!("seoul.roof.tower_edge.t{i}")).unwrap());
        let m = model(&mut w, &te.name, sid(source::TOWER_EDGE, i).unwrap()).unwrap();
        tower_rows(&mut w, &m, &te, &kit).unwrap();
        rust_rows(&w.finish(), &mut got_rows);
    }

    for (i, want) in arr(&plan["spines"]).iter().enumerate() {
        let sp = spine_lights(i, &curves[i], &kit).unwrap();
        c.same(&format!("{}.stations", sp.name), idx(&want["stations"]), sp.stations);
        c.pairs3(&format!("{}.housings", sp.name), &want["housings"], &sp.housings);
        let mut w = ElementWriter::new(ElementId::new(format!("seoul.roof.spine_lights.t{i}")).unwrap());
        let m = model(&mut w, &sp.name, sid(source::SPINE_LIGHT, i).unwrap()).unwrap();
        spine_rows(&mut w, &m, &sp).unwrap();
        rust_rows(&w.finish(), &mut got_rows);
    }

    let ruled = python_rows(&d["rows"]);
    compare_rows(&mut c, &ruled, &got_rows);
    c.report(NAME);
    println!("edges against the shipped Python (rule A8's sub-FIT_TOL moves, ruling 10; decision 1's fin trims):");
    let moved = shipped_diff(&d["shipped"]["rows"], &ruled);
    println!(
        "  the shipped fin trims: tower pieces {}, spine stations {}",
        d["shipped"]["tower_pieces"], d["shipped"]["spine_stations"]
    );
    assert!(c.failed.is_empty(), "{} values differ from the Python", c.failed.len());
    assert!(
        moved <= FIT_TOL,
        "a row moved {moved} from the shipped Python, past FIT_TOL"
    );
}
