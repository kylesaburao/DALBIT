//! The primaries against the Python (design section 9, P8): the dump `oracle/dump_primaries.py` writes (its header says
//! how to run it), the committed copy ([`FIXTURE`]) or the dump `SEOUL_ORACLE_PRIMARIES` names.
//! - Parity, from the repo's archive and datum: the trusses, the drum's top, the heights, the roof band and the shell's
//!   params, within [`VALUE_TOL`].
//! - Parity, from the dump's inputs (each tower's exposed envelopes and stone, its seat lines at the heights the seat
//!   reads them): the members, the face rays, the seat's heights and band, the band's members and the face within
//!   [`VALUE_TOL`]; the spring within FIT_TOL (rule A1's exact slide against the Python's bisection: design section 10
//!   ruling 10 accepts the move, printed).
//! - Invariants: the spring's plate clears every seat line (`plate_gap >= 0`: its set-back there is nothing), and the
//!   tower edge chain stands SLOT_W less the lattice step off the seat lines and BEAM_GAP less it off the keep-offs
//!   (decision 2, asserted in the build and again here); the Shell builds over the Rust seats (the return lands on the
//!   chain). The chain's distance from the Python's is printed.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::Path;

use datum::{Datum, Item};
use geom::Vec2;
use kit::Kit;
use seoul_core::archive::Archive;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::GLASS_T_PATH;
use seoul_core::consts::seat::shoe_depth;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::shell::{ChainSource, Seat};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{MemberFace, RoofTower, Truss};
use seoul_core::frames::Frames;
use seoul_core::oracle::{self, OracleInput};
use seoul_roof::primaries::band::{band, drum_top, seat_frame};
use seoul_roof::primaries::edge::clear;
use seoul_roof::primaries::error::{PrimaryError, Result};
use seoul_roof::primaries::keepoff::keep_offs;
use seoul_roof::primaries::seat::{face_rays, plate_setback, seat};
use seoul_roof::primaries::shell::{params, shell};
use seoul_roof::primaries::slot::slot_lines;
use seoul_roof::primaries::tower::members;
use seoul_roof::primaries::{root, trusses::trusses};
use seoul_roofshell::consts::EPS;
use serde_json::Value;

/// The env var naming a dump to read instead of [`FIXTURE`].
const ORACLE: &str = "SEOUL_ORACLE_PRIMARIES";
/// The committed copy of the dump (35 kB, whole).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/primaries.json");
/// The fixture's name in a STALE line.
const NAME: &str = "primaries";
/// The repo inputs the test reads: the chords, the frames' datum items, and the seat's SHOE_DEPTH (TIER, GLASS_T).
/// The sidecar (`tests/fixtures/primaries.inputs`) holds their fingerprint at the dump.
const INPUTS: [OracleInput; 6] = [
    OracleInput::Role(RoofDims::ARCHIVE_CHORD),
    OracleInput::Datum(Item::GroundZ),
    OracleInput::Datum(Item::MPerStud),
    OracleInput::Datum(Item::FallZ),
    OracleInput::Datum(Item::Tier),
    OracleInput::Kit(&GLASS_T_PATH),
];
/// The repo.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// The design's parity tolerance for values (design section 9).
const VALUE_TOL: f64 = 1e-9;

fn f(v: &Value) -> f64 {
    v.as_f64().expect("a number")
}
fn p2(v: &Value) -> Vec2 {
    Vec2::new(f(&v[0]), f(&v[1]))
}
fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}
fn outline(v: &Value) -> Vec<Vec2> {
    arr(v).iter().map(p2).collect()
}
fn near(what: &str, got: f64, want: f64, tol: f64) {
    assert!((got - want).abs() <= tol, "{what}: {got} against the Python's {want}");
}
fn near_pt(what: &str, got: Vec2, want: Vec2, tol: f64) {
    near(what, got.x, want.x, tol);
    near(what, got.y, want.y, tol);
}

fn member(v: &Value) -> (Vec2, Vec2, Vec2, f64, f64) {
    (p2(&v["a"]), p2(&v["b"]), p2(&v["out"]), f(&v["z0"]), f(&v["z1"]))
}

fn same_members(what: &str, got: &[MemberFace], want: &Value) {
    let want = arr(want);
    assert_eq!(got.len(), want.len(), "{what}: member count");
    for (g, w) in got.iter().zip(want) {
        let (a, b, out, z0, z1) = member(w);
        near_pt(what, g.a, a, VALUE_TOL);
        near_pt(what, g.b, b, VALUE_TOL);
        near_pt(what, g.out, out, VALUE_TOL);
        near(what, g.z0, z0, VALUE_TOL);
        near(what, g.z1, z1, VALUE_TOL);
    }
}

fn role(name: &str) -> RigRole {
    [
        RigRole::Footing,
        RigRole::Column,
        RigRole::ColumnFoot,
        RigRole::CollectingBeam,
    ]
    .into_iter()
    .find(|r| r.name() == name)
    .expect("a rig role")
}

fn envelope(v: &Value) -> RigEnvelope {
    let v3 = |x: &Value| geom::Vec3::new(f(&x[0]), f(&x[1]), f(&x[2]));
    RigEnvelope {
        id: v["id"].as_str().unwrap().to_owned(),
        role: role(v["role"].as_str().unwrap()),
        c: v3(&v["c"]),
        s: v3(&v["s"]),
        yaw: f(&v["yaw"]),
        exposed: v["exposed"].as_str().and_then(TowerKey::from_key),
    }
}

/// An outline the dump holds at height `z` (within [`VALUE_TOL`]), from the lists `(z, outline)` given.
fn lookup(tables: &[(f64, Vec<Vec2>)], z: f64) -> Result<Vec<Vec2>> {
    tables
        .iter()
        .find(|(h, _)| (h - z).abs() <= VALUE_TOL)
        .map(|(_, o)| o.clone())
        .ok_or(PrimaryError::RayMisses {
            what: "the dump's heights",
            bearing: z,
        })
}

/// The least distance from `p` to the polyline.
fn to_chain(p: Vec2, chain: &[Vec2]) -> f64 {
    chain
        .windows(2)
        .map(|w| poly::locate::point_segment_distance(p, w[0], w[1]))
        .fold(f64::INFINITY, f64::min)
}

#[test]
fn primaries_match_the_python() {
    let path = std::env::var(ORACLE).unwrap_or_else(|_| FIXTURE.to_owned());
    let repo = Path::new(REPO);
    if path == FIXTURE && !oracle::fresh(NAME, Path::new(FIXTURE), repo, &INPUTS).unwrap() {
        return;
    }
    let dump: Value = serde_json::from_str(&fs::read_to_string(&path).unwrap()).unwrap();
    let kit = std::sync::Arc::new(Kit::load(repo).unwrap());
    let frames = Frames::from_datum(&Datum::from_kit(std::sync::Arc::clone(&kit)).unwrap()).unwrap();
    let archive = Archive::load(repo).unwrap();
    let chords: Vec<_> = archive.role(RoofDims::ARCHIVE_CHORD).into_iter().cloned().collect();

    let ts: Vec<Truss> = trusses(&frames, &chords).unwrap();
    let want_ts = arr(&dump["trusses"]);
    assert_eq!(ts.len(), want_ts.len(), "truss count");
    for (t, w) in ts.iter().zip(want_ts) {
        for (got, key) in [(t.angle, "angle"), (t.z, "z"), (t.w, "w"), (t.h, "h")] {
            near("truss", got, f(&w[key]), VALUE_TOL);
        }
    }
    near("drum top", drum_top(&frames), f(&dump["drum_top"]), VALUE_TOL);
    let (roof_band, hs) = band(&frames, &ts).unwrap();
    near("band z0", roof_band.z0, f(&dump["band"][0]), VALUE_TOL);
    near("band z1", roof_band.z1, f(&dump["band"][1]), VALUE_TOL);
    near("centre", hs.centre_z, f(&dump["heights"][0]), VALUE_TOL);
    near("crown", hs.crown_z, f(&dump["heights"][1]), VALUE_TOL);
    let depth = shoe_depth(datum::TIER.glass_in, kit.number(&GLASS_T_PATH).unwrap());
    let p = params(&frames, depth);
    let wp = &dump["params"];
    for (got, key) in [
        (p.centre_z, "centre_z"),
        (p.mouth_crown_z, "mouth_crown_z"),
        (p.mouth_r, "mouth_r"),
        (p.smooth_max, "smooth_max"),
        (p.arrival_axis.unwrap(), "arrival_axis"),
        (p.landing_gap.unwrap(), "landing_gap"),
        (p.landing_depth.unwrap(), "landing_depth"),
        (p.landing_width.unwrap(), "landing_width"),
        (p.landing_margin.unwrap(), "landing_margin"),
    ] {
        near(key, got, f(&wp[key]), VALUE_TOL);
    }

    // Every tower's exposed envelopes, as `exposed` reads the rig's whole list (the marked rule needs one marked).
    let envs: Vec<RigEnvelope> = arr(&dump["towers"])
        .iter()
        .flat_map(|t| arr(&t["envelopes"]).iter().map(envelope))
        .collect();
    let mut seats: Vec<Seat> = Vec::new();
    for t in arr(&dump["towers"]) {
        let key = TowerKey::from_key(t["key"].as_str().unwrap()).unwrap();
        assert!(t["kit"].as_bool().unwrap(), "{key:?} is a kit tower");
        let stones: Vec<(f64, Vec<Vec2>)> = arr(&t["envelopes"])
            .iter()
            .filter(|e| e.get("mid").is_some())
            .map(|e| (f(&e["mid"]), outline(&e["stone"])))
            .collect();
        let stone = |z: f64| lookup(&stones, z);
        let ms = members(key, &envs, roof_band, root(), &stone).unwrap();
        same_members("members", &ms, &t["members"]);
        let tower = RoofTower {
            key,
            name: t["name"].as_str().unwrap().to_owned(),
            bearing: f(&t["bearing"]),
            half_deg: f(&t["half"]),
            members: ms,
        };
        let (right, left) = face_rays(&tower);
        near("right ray", right, f(&t["rays"][0]), VALUE_TOL);
        near("left ray", left, f(&t["rays"][1]), VALUE_TOL);

        let frame = seat_frame(&frames, &ts, tower.bearing).unwrap();
        assert_eq!(frame.truss, ts[usize::try_from(t["truss"].as_u64().unwrap()).unwrap()]);
        near("spring z", frame.spring_z, f(&t["spring_z"]), VALUE_TOL);
        near("deck z", frame.deck_z, f(&t["deck_z"]), VALUE_TOL);
        near("seat band z0", frame.band.z0, f(&t["seat_band"][0]), VALUE_TOL);
        near("seat band z1", frame.band.z1, f(&t["seat_band"][1]), VALUE_TOL);
        let mut tables: Vec<(f64, Vec<Vec2>)> = vec![(f(&t["spring_z"]), outline(&t["face_outline"]))];
        for list in ["plate", "seat"] {
            tables.extend(arr(&t[list]).iter().map(|h| (f(&h["z"]), outline(&h["outline"]))));
        }
        let outline_at = |z: f64| lookup(&tables, z);
        let lines = slot_lines(frame.band, &outline_at).unwrap();
        let offs = keep_offs(&tower.members, lines.band, &lines.outlines);
        same_members("band members", &offs.members, &t["band_members"]);
        let s = seat(&tower, &frame, root(), &outline_at, &lines, &offs).unwrap();

        let face = outline(&t["face"]);
        assert_eq!(s.face.len(), face.len(), "{key:?} face");
        for (g, w) in s.face.iter().zip(&face) {
            near_pt("face", *g, *w, VALUE_TOL);
        }
        let want = p2(&t["spring"]);
        let moved = (s.spring - want).length();
        println!(
            "{key:?}: spring {:?}, the Python's {want:?}, {moved:.3e} apart",
            s.spring
        );
        assert!(
            moved <= RoofDims::FIT_TOL,
            "{key:?}: the spring moved {moved} from the Python's"
        );
        let plate: Vec<Vec<Vec2>> = arr(&t["plate"]).iter().map(|h| outline(&h["outline"])).collect();
        let u = Vec2::new(-frame.truss.angle.cos(), -frame.truss.angle.sin());
        let left_over = plate_setback(&plate, s.spring, u, frame.section.w);
        assert!(
            left_over <= EPS,
            "{key:?}: the plate stays {left_over} inside a seat line"
        );

        clear(&s.edge, &lines, &offs).unwrap();
        let py: Vec<Vec2> = outline(&t["edge"]);
        let ours: Vec<Vec2> = s.edge.iter().map(|v| v.p).collect();
        let off = ours.iter().map(|p| to_chain(*p, &py)).fold(0.0_f64, f64::max);
        let back = py.iter().map(|p| to_chain(*p, &ours)).fold(0.0_f64, f64::max);
        let arcs = s
            .edge
            .iter()
            .filter(|v| matches!(v.source, ChainSource::MemberArc { .. }))
            .count();
        let bridges = s.edge.iter().filter(|v| v.source == ChainSource::Bridge).count();
        println!(
            "{key:?}: tower edge {} vertices (the Python's {}), {arcs} on member arcs, {bridges} bridges; \
             farthest from the Python's chain {off:.4}, the Python's from ours {back:.4}",
            ours.len(),
            py.len()
        );
        seats.push(s);
    }
    let data = shell(root(), seats, p).unwrap();
    println!(
        "shell: {} edges, {} returns, {} creases",
        data.edges.len(),
        data.returns.len(),
        data.creases.len()
    );
    assert_eq!(data.returns.len(), 1, "the arrival mouth's return lands on the chain");
}
