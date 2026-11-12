//! Package S6's fills and pieces against the committed Site page (`seoul_site::oracle`), on the real repo's SiteView
//! (`support/site_view.rs`): the yard and its booth, both service heads (their pavilions, door leaves, paths and pads),
//! the kerbs with the ramp's rail, the goods lift's landing, the heads' gates, lights and signs, and the yard's and the
//! ring's pieces in page order, compared key by key as multisets at page precision. Prints each key's counts
//! (`cargo test -p seoul-site --test fills_s6 -- --nocapture`).
//!
//! Two inputs come from the page, since their producer (S5's `site.footpath.yard`) isn't on this branch: the yard link's
//! x (the heads' pad's centre) and its run (the extent of the `yard_needle` path's rows). The path lamps and groves read
//! every fill's paths and tops, so whole-page parity (S8) compares them.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

#[path = "support/site_view.rs"]
mod site_view;

use std::collections::{BTreeMap, BTreeSet};

use geom::{Milli, Vec2};
use kit::Kit;
use seoul_core::ElementOut;
use seoul_core::compact::{Spec, compact};
use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
use seoul_core::finishes::{Finishes, Opaque};
use seoul_core::rows::{Cell, Ref, RowKey};
use seoul_site::consts::base::D_FRAME;
use seoul_site::consts::base::kit_reads::{BRASS_LINE_PATH, DOOR_H};
use seoul_site::consts::landscape::{APPROACH_PAD, HEAD_PAD, HEAD_SIGNS, PATH_SUFFIX, PLAN_TABLE, YARD_LINK};
use seoul_site::facts::{FillFacts, PathLine, PieceRow, PlanRect};
use seoul_site::fills::approach::{Link, approach_out};
use seoul_site::fills::frames::frames_out;
use seoul_site::fills::frames::kerb::strip;
use seoul_site::fills::service_head::{HeadKit, head_out};
use seoul_site::fills::yard::yard_out;
use seoul_site::names::ids::{GOODS_LIFT, HEADS, MAIN, NE_STAIR};
use seoul_site::names::rows::{house_source, role};
use seoul_site::oracle::{OracleKey, OracleRow, PageOracle, compare, family_of};
use seoul_site::pieces::ring_furniture::ring_out;
use seoul_site::primaries::view::{SiteView, grow_rect};

/// The page's places: a piece compares at this.
const PAGE_DIGITS: i32 = 3;
/// The committed Site page.
const PAGE: &str = "studio/context/SeoulPlanSite.luau";
/// The page's Gates key.
const GATES: &str = "Gates";
/// The page's Lights key.
const LIGHTS: &str = "Lights";

/// An element's rows compacted as the page's are (`seoul_plan.py:829`, the Site keeping no component), keyed as the
/// oracle keys the page's.
fn keyed(e: &ElementOut<FillFacts>) -> BTreeMap<OracleKey, Vec<OracleRow>> {
    let finishes = Finishes::load(&site_view::repo()).unwrap();
    let opaque = Opaque::for_rows(&finishes, &e.rows).unwrap();
    let spec = Spec {
        opaque: &|f| opaque.is_opaque(f),
        keep_components: BTreeSet::new(),
        extra_refs: Vec::new(),
        moving: BTreeSet::new(),
    };
    let compacted = compact(&e.rows, &spec).unwrap();
    let r = &compacted.rows;
    let mut out: BTreeMap<OracleKey, Vec<OracleRow>> = BTreeMap::new();
    for p in &r.parts {
        let meta = &r.meta[p.meta as usize - 1];
        let Ref::Local(m) = p.model else {
            panic!("a part with no local model")
        };
        let k = OracleKey {
            source_id: meta.source_id.clone(),
            component: meta.component.clone(),
            placement: meta.placement.clone(),
            family: family_of(&r.models[m as usize - 1].name).to_owned(),
        };
        out.entry(k).or_default().push(OracleRow::from(p));
    }
    out
}

/// Compares every key of `built` with the page's; returns how many rows differ and prints each key's counts.
fn diff_keys(o: &PageOracle, what: &str, built: &BTreeMap<OracleKey, Vec<OracleRow>>) -> usize {
    let mut off = 0;
    for (k, rows) in built {
        let d = compare(o.rows(k), rows);
        println!(
            "{what} {}/{}/{}: page {}, built {}, same {}",
            k.component,
            k.placement,
            k.family,
            o.rows(k).len(),
            rows.len(),
            d.same
        );
        off += d.missing.len() + d.extra.len();
    }
    off
}

/// The page keys `pick` takes, as a set of keys.
fn page_keys(o: &PageOracle, pick: impl Fn(&OracleKey) -> bool) -> Vec<OracleKey> {
    o.keys().filter(|k| pick(k)).cloned().collect()
}

fn kit() -> HeadKit {
    let kit = Kit::load(&site_view::repo()).unwrap();
    HeadKit {
        set: kit.number(&COPLANAR_SET_PATH).unwrap(),
        brass_w: kit.number(&BRASS_LINE_PATH).unwrap(),
        door_h: kit.number(&[PLAN_TABLE, DOOR_H]).unwrap(),
    }
}

/// The yard link's x: the landing's pad's centre on the page.
fn link_x(o: &PageOracle) -> f64 {
    let k = page_keys(o, |k| k.component == role::PATH_PAD && k.placement == APPROACH_PAD);
    o.rows(&k[0])[0].centre[0].to_f64()
}

/// The yard link's line, from the extent of its rows on the page (along y).
fn link_line(o: &PageOracle, x: f64) -> PathLine {
    let rows = o.select(|k| k.component == role::PATH && k.placement == YARD_LINK);
    let lo = rows
        .iter()
        .map(|r| r.centre[1].to_f64() - r.size[1].to_f64() / 2.0)
        .fold(f64::INFINITY, f64::min);
    let hi = rows
        .iter()
        .map(|r| r.centre[1].to_f64() + r.size[1].to_f64() / 2.0)
        .fold(f64::NEG_INFINITY, f64::max);
    PathLine {
        name: YARD_LINK.to_owned(),
        width: 0.0,
        class: String::new(),
        a: Vec2::new(x, lo),
        b: Vec2::new(x, hi),
        top: 0.0,
    }
}

fn view() -> SiteView {
    site_view::site_view(&site_view::repo())
}

fn oracle() -> PageOracle {
    PageOracle::load(&site_view::repo()).unwrap()
}

#[test]
fn the_yard_and_its_booth_match_the_page() {
    let (v, o) = (view(), oracle());
    let e = yard_out(&v, MAIN, kit().set).unwrap();
    let built = keyed(&e);
    let want = page_keys(&o, |k| k.component == role::YARD || k.component == role::YARD_BOOTH);
    assert_eq!(built.keys().cloned().collect::<Vec<_>>(), want);
    assert_eq!(diff_keys(&o, "yard", &built), 0);
    assert_eq!(e.rows.rows(RowKey::Signs).len(), 2);
}

/// The rows with their centres moved by `d` in plan.
fn shifted(rows: &[OracleRow], d: [f64; 2]) -> Vec<OracleRow> {
    let m = |v: Milli, by: f64| Milli::from_f64(v.to_f64() + by).unwrap();
    rows.iter()
        .cloned()
        .map(|mut r| {
            r.centre[0] = m(r.centre[0], d[0]);
            r.centre[1] = m(r.centre[1], d[1]);
            r
        })
        .collect()
}

/// A built gate's numbers: hx, hy, hz, width, cx, cy, open_yaw.
fn gate_numbers(e: &ElementOut<FillFacts>) -> Vec<Vec<f64>> {
    e.rows
        .rows(RowKey::Gates)
        .iter()
        .map(|g| {
            g.iter()
                .filter_map(|c| match c {
                    Cell::Num(m) => Some(m.to_f64()),
                    _ => None,
                })
                .collect()
        })
        .collect()
}

/// The committed page's gate rows' numbers (hx .. open_yaw), in head order.
fn page_gates() -> Vec<Vec<f64>> {
    page_rows(GATES).iter().map(|r| r[1..8].to_vec()).collect()
}

/// How far the committed page's NE stair head stands from the one built on Below's committed opening: the page's
/// gate hinge less the built one's. The page's head was built on an opening 2 west and 1 south of Below's committed
/// one (b5), an input cause.
fn ne_shift(v: &SiteView, o: &PageOracle) -> [f64; 2] {
    let e = head_out(v, NE_STAIR.key, Some(link_x(o)), &kit()).unwrap();
    let (built, page) = (&gate_numbers(&e)[0], &page_gates()[0]);
    [page[0] - built[0], page[1] - built[1]]
}

#[test]
fn the_service_heads_match_the_page() {
    let (v, o) = (view(), oracle());
    let x = link_x(&o);
    let d = ne_shift(&v, &o);
    println!("the NE stair head's input shift: {d:?}");
    let mut built_keys = Vec::new();
    for h in HEADS {
        let e = head_out(&v, h.key, Some(x), &kit()).unwrap();
        let mut built = keyed(&e);
        if h == NE_STAIR {
            built = built.into_iter().map(|(k, r)| (k, shifted(&r, d))).collect();
        }
        built_keys.extend(built.keys().cloned());
        assert_eq!(diff_keys(&o, h.key, &built), 0, "{}", h.key);
        assert!(e.facts.lost.is_empty(), "{:?}", e.facts.lost);
        assert_eq!(e.rows.rows(RowKey::Lights).len(), 1);
    }
    built_keys.sort();
    let want = page_keys(&o, |k| {
        k.component == role::SERVICE_HEAD
            || HEADS.iter().any(|h| k.placement == format!("{}{PATH_SUFFIX}", h.name))
            || k.placement == HEAD_PAD
    });
    assert_eq!(built_keys, want);
}

/// Whether `r`'s centre lies in the plan rect `b`.
fn within(r: &OracleRow, b: PlanRect) -> bool {
    let (x, y) = (r.centre[0].to_f64(), r.centre[1].to_f64());
    b[0] <= x && x <= b[2] && b[1] <= y && y <= b[3]
}

#[test]
fn the_kerbs_and_the_ramps_rail_match_the_page_but_for_input_causes() {
    let (v, o) = (view(), oracle());
    let e = frames_out(&v, MAIN, kit().set).unwrap();
    let built = keyed(&e);
    let want = page_keys(&o, |k| k.source_id == house_source(role::KERB));
    assert_eq!(built.keys().cloned().collect::<Vec<_>>(), want);
    let k = &want[0];
    let (f, j) = (D_FRAME, v.joint);
    let ne = v.heads.iter().find(|h| h.opening_name == NE_STAIR).unwrap();
    let ne_area = grow_rect(&ne.rect, f + j);
    let d = ne_shift(&v, &o);
    let rows = &built[k];
    let (near, rest): (Vec<OracleRow>, Vec<OracleRow>) = rows.iter().cloned().partition(|r| within(r, ne_area));
    let mut mine = shifted(&near, d);
    mine.extend(rest);
    let diff = compare(o.rows(k), &mine);
    println!(
        "kerbs: page {}, built {}, same {}",
        o.rows(k).len(),
        mine.len(),
        diff.same
    );
    // the input causes, each a rect the rows that differ lie in
    let goods = v.shafts.iter().find(|(_, n)| *n == GOODS_LIFT.name).unwrap().0;
    let causes = [
        // Below's ramp rounded to 3 places: the Python's north kerb met the ramp a hair inside a joint and ran in
        // lengths, each with its post; on the rounded ramp it runs whole, with posts every rail_step
        ("ramp north end", strip(v.ramp, 3, f, j)),
        // the page's rail along the ramp's east kerb is two rows where a chunk model ends (a part per model join)
        ("ramp east rail", strip(v.ramp, 2, f, j)),
        // Below's goods lift opening rounded to 3 places: its kerbs a thousandth wider than the Python's
        ("goods lift kerbs", grow_rect(&goods, f)),
    ];
    let mut counts = BTreeMap::new();
    for r in diff.missing.iter().chain(&diff.extra) {
        let cause = causes.iter().find(|(_, b)| within(r, *b)).map(|(n, _)| *n);
        assert!(cause.is_some(), "an unexplained kerb row: {r:?}");
        *counts.entry(cause.unwrap_or_default()).or_insert(0) += 1;
    }
    println!("kerb rows differing by input cause: {counts:?}");
}

#[test]
fn the_goods_lifts_landing_matches_the_page() {
    let (v, o) = (view(), oracle());
    let x = link_x(&o);
    let paths = [link_line(&o, x)];
    let link = Link {
        paths: &paths,
        x: Some(x),
    };
    let e = approach_out(&v, GOODS_LIFT.key, &link, kit().set).unwrap();
    let built = keyed(&e);
    let n = diff_keys(&o, "approach", &built);
    assert_eq!(n, 0);
}

/// A Pieces row on the page's lattice.
fn place(p: &PieceRow) -> (String, [i64; 4], u64) {
    let m = |v: f64| (geom::pymath::pyround(v, PAGE_DIGITS) * 1000.0).round() as i64;
    (p.kind.clone(), [m(p.at[0]), m(p.at[1]), m(p.at[2]), m(p.yaw)], p.seed)
}

#[test]
fn the_yards_and_the_rings_pieces_follow_each_other_on_the_page() {
    let (v, o) = (view(), oracle());
    let yard = yard_out(&v, MAIN, kit().set).unwrap().facts.pieces;
    let ring = ring_out(&v, MAIN).unwrap().facts.pieces;
    let mine: Vec<_> = yard.iter().chain(&ring).map(place).collect();
    let page: Vec<_> = o.pieces().iter().map(place).collect();
    let at = page
        .iter()
        .position(|p| *p == mine[0])
        .expect("the yard's first piece on the page");
    let run = &page[at..at + mine.len()];
    let same = run.iter().zip(&mine).filter(|(a, b)| a == b).count();
    println!(
        "pieces: yard {} + ring {} from page index {at}: {same} of {} equal",
        yard.len(),
        ring.len(),
        mine.len()
    );
    for (i, (a, b)) in run.iter().zip(&mine).enumerate().filter(|(_, (a, b))| a != b).take(10) {
        println!("  {i}: page {a:?} built {b:?}");
    }
    assert_eq!(run, mine.as_slice());
}

/// The committed page's numeric rows under `k`.
fn page_rows(k: &str) -> Vec<Vec<f64>> {
    let page = luaupage::read_page_file(&site_view::repo().join(PAGE)).unwrap();
    let v = page.ret.as_map().and_then(|m| m.get(k)).unwrap();
    v.to_rows()
        .unwrap()
        .iter()
        .map(|r| r.iter().map(|n| n.value()).collect())
        .collect()
}

#[test]
fn the_heads_gates_lights_and_signs_match_the_page_in_number_and_place() {
    let (v, o) = (view(), oracle());
    let x = link_x(&o);
    let d = ne_shift(&v, &o);
    let mut gates = Vec::new();
    let (mut lights, mut signs) = (0, 0);
    for h in HEADS {
        let e = head_out(&v, h.key, Some(x), &kit()).unwrap();
        for mut g in gate_numbers(&e) {
            if h == NE_STAIR {
                // the hinge and the opening's centre, moved by the input shift
                for (i, by) in [(0, d[0]), (1, d[1]), (4, d[0]), (5, d[1])] {
                    g[i] = (g[i] + by) * 1000.0;
                    g[i] = g[i].round() / 1000.0;
                }
            }
            gates.push(g);
        }
        lights += e.rows.rows(RowKey::Lights).len();
        signs += e.rows.rows(RowKey::Signs).len();
    }
    assert_eq!(gates, page_gates());
    assert_eq!(lights, page_rows(LIGHTS).len());
    // two plates a head (the page's other signs are the booth's and the entry's)
    assert_eq!(signs, HEAD_SIGNS.len() * HEADS.len());
}
