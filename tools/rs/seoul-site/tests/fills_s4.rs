//! Package S4's fills against the committed Site page (`seoul_site::oracle`): the entry plaza's parts and bollards from
//! the root, the drum, the boulevard's end and section and the house grid (DistrictPlan's and the Site page's values,
//! the archive's drum and Kit.Detail), compared key by key as multisets at page precision; and the entry's values'
//! drift against their Python. Prints each key's counts (`cargo test -p seoul-site --test fills_s4 -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

use std::path::{Path, PathBuf};

use geom::Vec2;
use kit::Kit;
use luaupage::Value;
use pysource::PySource;
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::rows::names::SIGN_PLATE;
use seoul_core::rows::Ref;
use seoul_core::{Archive, ElementId, Frames};
use seoul_site::consts::base::kit_reads::BRASS_LINE_PATH;
use seoul_site::consts::entry;
use seoul_site::consts::site::STADIUM_RADIUS;
use seoul_site::facts::{FillFacts, PieceRow};
use seoul_site::fills::entry::paving::EntryFrame;
use seoul_site::fills::entry::{marks, paving, totem};
use seoul_site::fills::out::Out;
use seoul_site::fills::plaza::slab::{ENTRY_PLACEMENT, Rules, Slab, lay};
use seoul_site::names::ids;
use seoul_site::names::kinds::ENTRY;
use seoul_site::names::rows::finish::{F_BRASS, SIGN_FONT};
use seoul_site::names::rows::{house_source, key, role};
use seoul_site::oracle::{OracleRow, PageOracle, compare};

/// The DistrictPlan page.
const DISTRICT_PAGE: &str = "studio/context/DistrictPlan.luau";
/// Dalbit-daero's street id on it.
const BV: &str = "BV";
/// The page's places (`seoul_plan.DIGITS`): a piece's place compares at this.
const PAGE_DIGITS: i32 = 3;

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn field<'a>(v: &'a Value, k: &str) -> &'a Value {
    v.as_map().and_then(|m| m.get(k)).unwrap_or_else(|| panic!("no {k}"))
}

fn list(v: &Value) -> &[Value] {
    match v {
        Value::List(l) => l,
        other => panic!("not a list: {other:?}"),
    }
}

/// A list of numbers (a list, or one flat row).
fn nums(v: &Value) -> Vec<f64> {
    match v {
        Value::List(l) => l.iter().map(|x| num(x, &[])).collect(),
        Value::Rows(r) => r.iter().flat_map(|row| row.iter().map(|n| n.value())).collect(),
        other => panic!("not numbers: {other:?}"),
    }
}

fn num(v: &Value, path: &[&str]) -> f64 {
    let mut cur = v;
    for k in path {
        cur = field(cur, k);
    }
    match cur {
        Value::Number(n) => n.value(),
        other => panic!("{path:?} isn't a number: {other:?}"),
    }
}

/// The house rules and the entry's frame, from the repo.
fn inputs() -> (Rules, EntryFrame) {
    let repo = repo();
    let dp = luaupage::read_tree(&repo.join(DISTRICT_PAGE)).unwrap();
    let kit = Kit::load(&repo).unwrap();
    let rules = Rules {
        joint: num(&dp, &["PLACES", "D", "joint_w"]),
        grid: num(&dp, &["PLACES", "D", "joint_step"]),
        band: num(&dp, &["PLACES", "D", "band_w"]),
        band_every: u32::try_from(num(&dp, &["PLACES", "D", "band_every"]) as i64).unwrap(),
        road_z: num(&dp, &["GROUND", "D", "road_z"]),
        max_part: num(&dp, &["GROUND", "D", "max_part"]),
        set: kit.number(&COPLANAR_SET_PATH).unwrap(),
        brass_w: kit.number(&BRASS_LINE_PATH).unwrap(),
    };
    let streets = list(field(&dp, "STREETS"));
    let bv = streets
        .iter()
        .find(|s| matches!(s.as_map().and_then(|m| m.get("id")), Some(Value::Str(id)) if id == BV))
        .unwrap();
    let lane = num(&dp, &["LANE"]);
    let half = num(bv, &["median"]) / 2.0 + num(bv, &["lanes"]) * lane;
    let walk = nums(field(bv, "sidewalks"))[0];
    let o = PageOracle::load(&repo).unwrap();
    let block = o.after(key::DISTRICT).unwrap();
    let y = num(block, &[key::BOULEVARD, key::Y]);
    let end_x = num(block, &[key::BOULEVARD, key::END_X]);
    let frames = Frames::load(&repo).unwrap();
    let archive = Archive::load(&repo).unwrap();
    let drum = frames.studs(archive.number(STADIUM_RADIUS).unwrap());
    let reach = half + walk;
    let edges = [y - reach, y + reach];
    let f = EntryFrame {
        x0: end_x + rules.joint / 2.0,
        y: edges,
        c: Vec2::new(frames.root.x, frames.root.y),
        rin: drum + rules.joint,
        walk_w: (edges[1] - edges[0]) / 2.0 - half,
    };
    (rules, f)
}

/// The rows `slabs` write under `role`, as the oracle compares them.
fn rows(role: &str, slabs: &[Slab], signs: &[(usize, &'static str, &'static str)]) -> Vec<OracleRow> {
    let mut out = Out::new(ElementId::of(ids::SECTION, ENTRY, role).unwrap());
    let at = lay(&mut out, role, ENTRY_PLACEMENT, slabs).unwrap();
    for &(i, face, text) in signs {
        out.writer()
            .sign(Ref::Local(at[i]), face, text, SIGN_FONT, F_BRASS, SIGN_PLATE)
            .unwrap();
    }
    let e = out.finish(FillFacts::default()).unwrap();
    e.rows.parts.iter().map(OracleRow::from).collect()
}

fn check(o: &PageOracle, role: &str, built: &[OracleRow]) {
    let page = o.select(|k| k.source_id == house_source(role) && k.component == role);
    let d = compare(&page, built);
    println!("{role}: page {}, built {}, same {}", page.len(), built.len(), d.same);
    assert!(d.is_equal(), "{role}: missing {:?}\nextra {:?}", d.missing, d.extra);
}

/// The towers' landmarks on SeoulPlan.luau's root, by tower.
fn landmarks() -> Vec<(seoul_core::facts::tower_key::TowerKey, Vec2)> {
    use seoul_core::facts::tower_key::TowerKey;
    let page = luaupage::read_page_file(&repo().join("studio/context/SeoulPlan.luau")).unwrap();
    let marks = field(field(&page.ret, "Root"), "landmarks");
    let names = [(TowerKey::Needle, "needle"), (TowerKey::Gust, "gust"), (TowerKey::SkyGate, "skyGate")];
    names
        .iter()
        .map(|(t, n)| {
            let p = nums(field(marks, n));
            (*t, Vec2::new(p[0], p[1]))
        })
        .collect()
}

#[test]
fn the_entry_parts_match_the_page() {
    let (rules, f) = inputs();
    let o = PageOracle::load(&repo()).unwrap();
    check(&o, role::ENTRY_PAVING, &rows(role::ENTRY_PAVING, &paving::paving(&f, &rules), &[]));
    check(&o, role::ENTRY_BORDER, &rows(role::ENTRY_BORDER, &marks::borders(&f, &rules), &[]));
    check(&o, role::ENTRY_AXIS, &rows(role::ENTRY_AXIS, &marks::axis(&f, &rules), &[]));
    check(&o, role::ENTRY_INLAY, &rows(role::ENTRY_INLAY, &marks::wordmark(&f, &rules), &[]));
    let parts = totem::totem(&f, &rules, &landmarks());
    let slabs: Vec<Slab> = parts.iter().map(|p| p.slab.clone()).collect();
    let signs: Vec<_> = parts
        .iter()
        .enumerate()
        .filter_map(|(i, p)| p.sign.map(|(face, text)| (i, face, text)))
        .collect();
    check(&o, role::ENTRY_TOTEM, &rows(role::ENTRY_TOTEM, &slabs, &signs));
}

fn place(p: &PieceRow) -> [i64; 3] {
    p.at.map(|v| (geom::pymath::pyround(v, PAGE_DIGITS) * 1000.0).round() as i64)
}

#[test]
fn the_bollards_across_the_boulevards_end_match_the_page() {
    let (_, f) = inputs();
    let built = paving::bollards(&f);
    let o = PageOracle::load(&repo()).unwrap();
    let x = place(&built[0])[0];
    let mut page: Vec<[i64; 3]> = o
        .pieces()
        .iter()
        .filter(|p| p.kind == built[0].kind && place(p)[0] == x)
        .map(place)
        .collect();
    let mut got: Vec<[i64; 3]> = built.iter().map(place).collect();
    page.sort_unstable();
    got.sort_unstable();
    println!("bollards: page {}, built {}", page.len(), got.len());
    assert_eq!(page, got);
}

#[test]
fn the_entry_values_match_their_python() {
    let src = PySource::load(&repo(), entry::ENTRY_PY).unwrap();
    for n in &entry::NUMBERS {
        assert_eq!(src.number(n.name, &[]).unwrap(), n.value, "{}", n.name);
    }
}
