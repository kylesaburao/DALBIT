//! The Stage A footprints (package S2) on the repo's archive, Kit and the Python's placed forms (seoul-towers'
//! committed dump, `tools/rs/seoul-towers/tests/fixtures/form_joints.json`): each footprint's bounding rect, at page
//! precision, is the held Python Site page's `District.PlateCuts` entry after the drum's square, and each footprint is
//! counter-clockwise, simple, outside the drum's outer line, the union of its convex parts, with its centroid inside.
//! Prints each footprint (`cargo test -p seoul-site --test footprint -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

use std::path::{Path, PathBuf};

use geom::Vec2;
use kit::Kit;
use luaupage::Value;
use seoul_core::consts::drum::outer_line;
use seoul_core::consts::kit_refs::SEAM_W_PATH;
use seoul_core::consts::seat::set;
use seoul_core::facts::form::{Block, FaceKind, PlacedForm, Shape};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::{Archive, Frames, pyround};
use seoul_site::names::rows::key;
use seoul_site::oracle::PageOracle;
use seoul_site::primaries::footprint::footprint;
use serde_json::Value as Json;

/// The Python's placed forms.
const FORMS: &str = "tools/rs/seoul-towers/tests/fixtures/form_joints.json";
/// The page's places (`seoul_plan.DIGITS`).
const PAGE_DIGITS: i32 = 3;
/// The page's rect keys, in `PlanRect` order.
const RECT_KEYS: [&str; 4] = ["x0", "y0", "x1", "y1"];
/// The parts' summed area against the footprint's, relative.
const AREA_REL: f64 = 1e-9;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn pt(v: &Json) -> Vec2 {
    Vec2::new(v[0].as_f64().unwrap(), v[1].as_f64().unwrap())
}

fn pts(v: &Json) -> Vec<Vec2> {
    v.as_array().unwrap().iter().map(pt).collect()
}

fn shape(v: &Json) -> Shape {
    let kinds = v["kinds"]
        .as_array()
        .unwrap()
        .iter()
        .map(|k| match k.as_str().unwrap() {
            "main" => FaceKind::Main,
            _ => FaceKind::Chamfer,
        })
        .collect();
    Shape {
        points: pts(&v["points"]),
        kinds,
    }
}

/// The Python's placed form of `t` from the dump.
fn form(dump: &Json, t: TowerKey) -> PlacedForm {
    let w = &dump["towers"][t.key()];
    PlacedForm {
        centre: pt(&w["centre"]),
        bearing_deg: w["bearing"].as_f64().unwrap(),
        blocks: w["form"]["blocks"]
            .as_array()
            .unwrap()
            .iter()
            .map(|b| Block {
                bottom: shape(&b["bottom"]),
                top: shape(&b["top"]),
                z0: b["z0"].as_f64().unwrap(),
                z1: b["z1"].as_f64().unwrap(),
            })
            .collect(),
        collar: (w["collar"][0].as_f64().unwrap(), w["collar"][1].as_f64().unwrap()),
        collar_outline: w["collar_outline"].as_array().unwrap().iter().map(pts).collect(),
    }
}

/// The held Python page's `District.PlateCuts`.
fn plate_cuts(o: &PageOracle) -> Vec<[f64; 4]> {
    let district = o.after(key::DISTRICT).unwrap().as_map().unwrap();
    let Some(Value::List(cuts)) = district.get(key::PLATE_CUTS) else {
        panic!("District.{} isn't a list", key::PLATE_CUTS)
    };
    cuts.iter()
        .map(|c| {
            let m = c.as_map().unwrap();
            RECT_KEYS.map(|k| match m.get(k) {
                Some(Value::Number(n)) => n.value(),
                other => panic!("{}.{k}: {other:?}", key::PLATE_CUTS),
            })
        })
        .collect()
}

/// `p` strictly inside the convex CCW polygon (`seoul_towers_drum_line.inside`, the cut's own test).
fn strictly_inside(poly: &[Vec2], p: Vec2) -> bool {
    let n = poly.len();
    (0..n).all(|k| {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x) > 0.0
    })
}

fn bounds(points: &[Vec2]) -> [f64; 4] {
    let fold = |f: fn(f64, f64) -> f64, init: f64, get: fn(&Vec2) -> f64| points.iter().map(get).fold(init, f);
    [
        fold(f64::min, f64::INFINITY, |p| p.x),
        fold(f64::min, f64::INFINITY, |p| p.y),
        fold(f64::max, f64::NEG_INFINITY, |p| p.x),
        fold(f64::max, f64::NEG_INFINITY, |p| p.y),
    ]
}

#[test]
fn the_footprints_meet_the_page_and_their_invariants() {
    let repo = repo();
    let dump: Json = serde_json::from_str(&std::fs::read_to_string(repo.join(FORMS)).unwrap()).unwrap();
    let archive = Archive::load(&repo).unwrap();
    let ctx = Frames::load(&repo).unwrap();
    let kit = Kit::load(&repo).unwrap();
    let set = set(kit.number(&SEAM_W_PATH).unwrap());
    let cuts = plate_cuts(&PageOracle::load(&repo).unwrap());
    assert_eq!(
        cuts.len(),
        1 + TowerKey::ALL.len(),
        "the drum's square, then a rect per tower"
    );
    let line = outer_line(&ctx);
    for (i, t) in TowerKey::ALL.into_iter().enumerate() {
        let fp = footprint(t, &form(&dump, t), &archive, &ctx, set).unwrap();
        let got = bounds(&fp.points).map(|v| pyround(v, PAGE_DIGITS));
        println!(
            "footprint {}: {} points, {} parts, bounds {got:?}, centroid {:?}",
            t.key(),
            fp.points.len(),
            fp.parts.len(),
            fp.centroid().unwrap()
        );
        assert_eq!(
            got,
            cuts[i + 1],
            "{}: bounding rect against PlateCuts[{}]",
            t.key(),
            i + 2
        );
        assert_eq!(fp.tower, t);
        assert!(poly::polygon::signed_area(&fp.points) > 0.0, "{}: CCW", t.key());
        assert!(poly::simple::is_simple(&fp.points), "{}: simple", t.key());
        for p in &fp.points {
            assert!(
                !strictly_inside(&line, *p),
                "{}: {p:?} inside the drum's outer line",
                t.key()
            );
        }
        let parts: f64 = fp.parts.iter().map(|q| poly::polygon::area(q)).sum();
        let whole = poly::polygon::area(&fp.points);
        assert!(
            (parts - whole).abs() <= AREA_REL * whole,
            "{}: parts {parts} against {whole}",
            t.key()
        );
        assert!(
            fp.parts.iter().all(|q| poly::convex::is_convex_any(q)),
            "{}: convex parts",
            t.key()
        );
        assert!(
            poly::locate::point_in_polygon(&fp.points, fp.centroid().unwrap()),
            "{}: centroid",
            t.key()
        );
    }
}
