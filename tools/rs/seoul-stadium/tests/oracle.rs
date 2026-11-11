//! The oracle for `seoul.stadium.joints.all`: the Python's own joint records (`dump_form_joints.py`'s `joints`) fed
//! to [`joints_all`] give `seoul_stadium.joints_at`'s galleries, bearings, tower names and records (its `joints_at`).
//! The records are seoul-towers' to match (its own oracle); this checks the assignment alone, so it is exact. It reads
//! seoul-towers' committed dump, or the one `SEOUL_ORACLE_FORM_JOINTS=<out.json>` names.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec2;
use seoul_core::facts::joint::{JointRecord, JointRing, JointTerrace, Opening};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::frames::Frames;
use seoul_stadium::joints_all;
use serde_json::Value;

/// The environment variable naming a dump to read instead of [`FIXTURE`] (seoul-towers' oracle's).
const ORACLE_VAR: &str = "SEOUL_ORACLE_FORM_JOINTS";
/// The committed dump, seoul-towers' fixture (its `oracle/dump_form_joints.py`'s output, whole). This test reads no
/// repo input (the assignment's inputs are the dump's own records), so the fixture's inputs sidecar is seoul-towers'
/// to check, not this test's.
const FIXTURE: &str = concat!(
    env!("CARGO_MANIFEST_DIR"),
    "/../seoul-towers/tests/fixtures/form_joints.json"
);
/// The dump's tower order (`seoul_stadium.TOWER_NAMES`' order).
const TOWERS: [(&str, TowerKey); 3] = [
    ("Needle", TowerKey::Needle),
    ("Gust", TowerKey::Gust),
    ("SkyGate", TowerKey::SkyGate),
];

fn num(v: &Value) -> f64 {
    v.as_f64().unwrap()
}

fn pt(v: &Value) -> Vec2 {
    Vec2::new(num(&v[0]), num(&v[1]))
}

fn pts(v: &Value) -> Vec<Vec2> {
    v.as_array().unwrap().iter().map(pt).collect()
}

/// A dump record as a [`JointRecord`].
fn record(key: TowerKey, v: &Value) -> JointRecord {
    JointRecord {
        key,
        name: v["name"].as_str().unwrap().to_owned(),
        centre: pt(&v["centre"]),
        face: pts(&v["face"]),
        opening: Opening {
            half_deg: num(&v["opening"]["half_deg"]),
            edges: [pt(&v["opening"]["edges"][0]), pt(&v["opening"]["edges"][1])],
            width: num(&v["opening"]["width"]),
        },
        seam: pts(&v["seam"]),
        crescent: pts(&v["crescent"]),
        gaps: [num(&v["gaps"][0]), num(&v["gaps"][1])],
        ring: JointRing {
            outline: pts(&v["ring"]["outline"]),
            top_z: num(&v["ring"]["top_z"]),
        },
        terrace: JointTerrace {
            z: num(&v["terrace"]["z"]),
        },
        arch: v["arch"].as_array().map(|_| pt(&v["arch"])),
    }
}

#[test]
fn the_galleries_match_the_python() {
    let path = std::env::var(ORACLE_VAR).unwrap_or_else(|_| FIXTURE.to_owned());
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
    let ctx = Frames {
        // the plan helpers read no height
        root: pt(&dump["values"]["root"]).at_z(0.0),
        m_per_stud: num(&dump["values"]["m_per_stud"]),
        fall_z: 0.0,
    };
    let records: Vec<JointRecord> = TOWERS
        .iter()
        .map(|(name, key)| record(*key, &dump["joints"][*name]))
        .collect();
    let got = joints_all(&ctx, &records).unwrap();
    let want = dump["joints_at"].as_array().unwrap();
    assert_eq!(got.len(), want.len());
    for (g, w) in got.iter().zip(want) {
        assert_eq!(w["gallery"], g.gallery.as_str());
        assert_eq!(num(&w["deg"]).to_bits(), g.deg.to_bits());
        assert_eq!(w["tower_name"], g.tower_name.as_str());
        let key = TOWERS.iter().find(|(_, k)| *k == g.record.key).unwrap().0;
        assert_eq!(record(g.record.key, &w["record"]), g.record, "{key}'s record");
    }
}
