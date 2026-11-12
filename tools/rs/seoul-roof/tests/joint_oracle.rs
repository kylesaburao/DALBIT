//! The joint module against the Python on sampled bars: the dump `oracle/dump_joint.py` writes (its header says how to
//! run it): the committed subset ([`FIXTURE`]), or the full dump `SEOUL_ORACLE_JOINT` names. Every value is compared
//! within the design's parity tolerance and every branch (none, a raise, which closers) exactly.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod reader;
mod support;

use std::fs;
use std::path::Path;

use serde_json::Value;

use reader::{Check, SHOWN, bar, got, got_value, num, piece, run_frame, section, shape, turn_piece, vec3};
use seoul_core::consts::kit_refs::{
    COPLANAR_SET_PATH, JOINT_ASPECT_PATH, JOINT_SECTION_PATH, JOINT_TOL_PATH, SEAM_W_PATH,
};
use seoul_core::oracle::{self, OracleInput};
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_roof::joint::corner::{Corner, caps, corner, pokes, snaps};
use seoul_roof::joint::mitre::{Shape, back, closers, first_way, pad, thick, wedge};
use seoul_roof::joint::turn::{backs, reach_backs, straight};
use seoul_roof::joint::wedge::{FillStop, Piece, fill_wedge, mitre, station_caps, written};
use seoul_roof::joint::{BACK_SHARE, Bar, JointRules, PAD_REACH, PAD_WAYS, Result, Section};

/// The env var naming a dump to read instead of [`FIXTURE`].
const ORACLE: &str = "SEOUL_ORACLE_JOINT";
/// The committed subset of the dump: `oracle/sample_joint.py`'s, which keeps every `EVERY`-th record of the pairs,
/// turns, pads, fills and stations, counted from the first and always with the last, and the rules whole (the full
/// dump is over 1 MB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/joint.json");
/// The fixture's name in a STALE line.
const NAME: &str = "joint";
/// The repo inputs the test reads (`KitDetail::load`'s six, the joint rules): the sidecar (`tests/fixtures/joint.inputs`)
/// holds their fingerprint at the dump.
const INPUTS: [OracleInput; 6] = [
    OracleInput::Kit(&SEAM_W_PATH),
    OracleInput::Kit(&JOINT_TOL_PATH),
    OracleInput::Kit(&COPLANAR_TOL_PATH),
    OracleInput::Kit(&COPLANAR_SET_PATH),
    OracleInput::Kit(&JOINT_SECTION_PATH),
    OracleInput::Kit(&JOINT_ASPECT_PATH),
];

fn check_corner(c: &mut Check, at: &str, want: &Value, result: &Result<Option<Corner>>) {
    c.outcome(at, want, got(result), |c, g| {
        c.vec(&format!("{at}.p"), &want["p"], g.p);
        c.vec(&format!("{at}.o"), &want["o"], g.o);
        c.vec(&format!("{at}.i"), &want["i"], g.i);
        for (k, e) in g.ends.iter().enumerate() {
            c.vec(&format!("{at}.ends[{k}].point"), &want["ends"][k]["point"], e.point);
            c.vec(&format!("{at}.ends[{k}].run"), &want["ends"][k]["run"], e.run);
            c.num(&format!("{at}.ends[{k}].short"), &want["ends"][k]["short"], e.short);
        }
        c.vec(&format!("{at}.u"), &want["u"], g.u);
        c.vec(&format!("{at}.i_m"), &want["i_m"], g.i_m);
        c.num(&format!("{at}.hw_m"), &want["hw_m"], g.hw_m);
        c.vec(&format!("{at}.n"), &want["n"], g.normal);
        let points = g.points();
        if want["points"].as_array().map(Vec::len) == Some(points.len()) {
            for (k, p) in points.iter().enumerate() {
                c.vec(&format!("{at}.points[{k}]"), &want["points"][k], *p);
            }
        } else {
            c.fail(at, "points differ in count".to_owned());
        }
        c.num(&format!("{at}.gap"), &want["gap"], g.gap(&[]).unwrap());
        let pk = pokes(g);
        c.outcome(
            &format!("{at}.pokes"),
            &want["pokes"],
            got_value(&pk),
            |c, &(a, b, s)| {
                for (k, x) in [a, b, s].into_iter().enumerate() {
                    c.num(&format!("{at}.pokes[{k}]"), &want["pokes"][k], x);
                }
            },
        );
        let t = thick(g);
        c.outcome(&format!("{at}.thick"), &want["thick"], got_value(&t), |c, t| {
            c.num(&format!("{at}.thick"), &want["thick"], *t);
        });
        c.num(&format!("{at}.back"), &want["back"], back(g));
        if let Ok(t) = t {
            c.outcome(&format!("{at}.wedge"), &want["wedge"], got(&wedge(g, t)), |c, s| {
                c.shape(&format!("{at}.wedge"), &want["wedge"], s);
            });
        }
    });
}

fn check_rules(want: &Value, r: &JointRules) {
    for (key, value) in [
        ("tol", r.tol),
        ("section", r.section),
        ("coplanar_set", r.coplanar_set),
        ("joint_aspect", r.joint_aspect),
        ("pad", r.pad_size),
        ("pad_reach", PAD_REACH),
        ("back_share", BACK_SHARE),
    ] {
        assert_eq!(
            num(&want[key]),
            value,
            "rule {key}: the dump's against Kit's and the ported constants"
        );
    }
    assert_eq!(want["pad_ways"].as_u64(), Some(PAD_WAYS as u64));
}

fn check_pairs(c: &mut Check, pairs: &Value, r: &JointRules) {
    for (k, p) in pairs.as_array().unwrap().iter().enumerate() {
        let at = format!("pairs[{k}] ({})", p["kind"]);
        let (m, n, mw, nw) = (bar(&p["m"]), bar(&p["n"]), bar(&p["mw"]), bar(&p["nw"]));
        c.flag(&format!("{at}.snaps"), &p["snaps"], snaps(&m, &n, r.tol));
        check_corner(c, &format!("{at}.mn"), &p["mn"], &corner(&m, &n, r.tol, r.section));
        check_corner(c, &format!("{at}.nm"), &p["nm"], &corner(&n, &m, r.tol, r.section));
        let cuts = caps(&m, &n, r.tol, r.section);
        c.outcome(&format!("{at}.caps"), &p["caps"], got_value(&cuts), |c, &(a, b)| {
            c.num(&format!("{at}.caps[0]"), &p["caps"][0], a);
            c.num(&format!("{at}.caps[1]"), &p["caps"][1], b);
        });
        c.shapes(
            &format!("{at}.closers"),
            &p["closers"],
            &closers(&m, &n, r, None, &[], first_way),
        );
        let on_written = closers(&m, &n, r, Some((&mw, &nw)), &[], first_way);
        c.shapes(&format!("{at}.closers_written"), &p["closers_written"], &on_written);
    }
}

fn check_turns(c: &mut Check, turns: &Value, r: &JointRules) {
    for (k, t) in turns.as_array().unwrap().iter().enumerate() {
        let at = format!("turns[{k}]");
        let (p1, p2) = (turn_piece(&t["t1"], &t["axes1"]), turn_piece(&t["t2"], &t["axes2"]));
        let sec = Section {
            w: num(&t["w"]),
            h: num(&t["h"]),
        };
        let rb = reach_backs(&p1, &p2, sec);
        c.outcome(
            &format!("{at}.reach_backs"),
            &t["reach_backs"],
            got(&rb),
            |c, &(a, b)| {
                c.num(&format!("{at}.reach_backs[0]"), &t["reach_backs"][0], a);
                c.num(&format!("{at}.reach_backs[1]"), &t["reach_backs"][1], b);
            },
        );
        let bk = backs(&p1, num(&t["len1"]), &p2, num(&t["len2"]), sec);
        c.outcome(&format!("{at}.backs"), &t["backs"], got_value(&bk), |c, &(a, b)| {
            c.num(&format!("{at}.backs[0]"), &t["backs"][0], a);
            c.num(&format!("{at}.backs[1]"), &t["backs"][1], b);
        });
        c.flag(
            &format!("{at}.straight"),
            &t["straight"],
            straight(&p1, &p2, sec, r.tol),
        );
    }
}

fn check_pads(c: &mut Check, pads: &Value, r: &JointRules) {
    for (k, p) in pads.as_array().unwrap().iter().enumerate() {
        let at = format!("pads[{k}]");
        let (b, point) = (bar(&p["bar"]), vec3(&p["p"]));
        c.num(&format!("{at}.dist"), &p["dist"], b.dist_to(point, false).unwrap());
        c.num(
            &format!("{at}.dist_wedge"),
            &p["dist_wedge"],
            b.dist_to(point, true).unwrap(),
        );
        for way in 0..PAD_WAYS {
            let want = &p["ways"][way];
            let got_pad = pad(&b, point, r.pad_size, r.tol, way);
            c.outcome(&format!("{at}.ways[{way}]"), want, got(&got_pad), |c, s| {
                c.shape(&format!("{at}.ways[{way}]"), want, s);
            });
        }
    }
}

fn check_fills(c: &mut Check, fills: &Value) {
    for (k, f) in fills.as_array().unwrap().iter().enumerate() {
        let stop = FillStop {
            s: num(&f["s"]),
            across: f["across"].as_bool().unwrap(),
            far: num(&f["far"]),
            fill: num(&f["fill"]),
        };
        let w = fill_wedge(&run_frame(&f["frame"]), section(f), &stop, f["high"].as_bool().unwrap());
        c.shape(&format!("fills[{k}]"), &f["wedge"], &w);
    }
}

fn check_piece(c: &mut Check, at: &str, want: &Value, got: Option<Piece>) {
    c.compared += 1;
    match got {
        None if want.is_null() => {}
        Some(p) if !want.is_null() => {
            c.num(&format!("{at}.lo"), &want["lo"], p.lo);
            c.num(&format!("{at}.hi"), &want["hi"], p.hi);
        }
        _ => c.fail(at, "a piece on one side only".to_owned()),
    }
}

/// Each box the dump read back (`_read`) against [`written`]: the lattice rounds as the Python's `round(v, 3)` does, so
/// the row it writes reads back as the Python's.
fn check_written(c: &mut Check, at: &str, reads: &Value) {
    for (j, x) in reads.as_array().unwrap().iter().enumerate() {
        let at = format!("{at}.reads[{j}]");
        let want = &x["read"];
        match written(&shape(&x["shape"])) {
            Ok(w) => {
                c.vec(&format!("{at}.c"), &want["c"], w.c);
                for (a, axis) in w.axes.iter().enumerate() {
                    c.vec(&format!("{at}.axes[{a}]"), &want["axes"][a], *axis);
                }
                for (i, v) in w.size.iter().enumerate() {
                    c.num(&format!("{at}.size[{i}]"), &want["size"][i], *v);
                }
            }
            Err(e) => c.fail(&at, format!("written raised: {e}")),
        }
    }
}

fn check_stations(c: &mut Check, stations: &Value, r: &JointRules) {
    for (k, s) in stations.as_array().unwrap().iter().enumerate() {
        let at = format!("stations[{k}]");
        let sec = section(s);
        let reads: Vec<(Shape, Bar)> = s["reads"]
            .as_array()
            .unwrap()
            .iter()
            .map(|x| (shape(&x["shape"]), bar(&x["read"])))
            .collect();
        let written = |sh: &Shape| -> Result<Bar> {
            reads
                .iter()
                .find(|(x, _)| x == sh)
                .map(|(_, b)| *b)
                .ok_or(seoul_roof::joint::JointError::Empty("the dump's read of this box"))
        };
        check_written(c, &at, &s["reads"]);
        let (p1, p2) = (piece(&s["p1"]), piece(&s["p2"]));
        let Ok(capped) = station_caps(p1, p2, sec, r, written) else {
            c.fail(&at, "station_caps raised".to_owned());
            continue;
        };
        check_piece(c, &format!("{at}.pieces[0]"), &s["pieces"][0], capped.pieces.0);
        check_piece(c, &format!("{at}.pieces[1]"), &s["pieces"][1], capped.pieces.1);
        c.shapes(&format!("{at}.caps"), &s["caps"], &Ok(capped.caps));
        c.compared += 1;
        if s["no_room"].as_u64() != Some(capped.no_room as u64) {
            c.fail(
                &format!("{at}.no_room"),
                format!("python {}, rust {}", s["no_room"], capped.no_room),
            );
        }
        let built = (piece(&s["pieces"][0]), piece(&s["pieces"][1]));
        let held: Vec<Shape> = s["caps"].as_array().unwrap().iter().map(shape).collect();
        let laid = mitre((p1, p2), built, &held, sec, r, written, first_way);
        c.shapes(&format!("{at}.mitre"), &s["mitre"], &laid);
    }
}

#[test]
fn joint_matches_the_python() {
    let path = std::env::var(ORACLE).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), &support::repo(), &INPUTS).unwrap() {
        return;
    }
    let dump: Value = serde_json::from_str(&fs::read_to_string(&path).unwrap()).unwrap();
    let r = support::rules();
    check_rules(&dump["rules"], &r);
    let mut c = Check::default();
    check_pairs(&mut c, &dump["pairs"], &r);
    check_turns(&mut c, &dump["turns"], &r);
    check_pads(&mut c, &dump["pads"], &r);
    check_fills(&mut c, &dump["fills"]);
    check_stations(&mut c, &dump["stations"], &r);
    println!(
        "joint oracle: {} values compared, {} differ",
        c.compared,
        c.failed.len()
    );
    for f in c.failed.iter().take(SHOWN) {
        println!("  {f}");
    }
    assert!(c.failed.is_empty(), "{} values differ from the Python", c.failed.len());
}
