//! Package S5's fills against the held Python Site page (`seoul_site::oracle`): the forecourt strips, the exits, the
//! walks, the face kerbs and the footpath groups, built on the repo's SiteView (`support/site_view.rs`) and Kit, their
//! parts keyed by their own Meta and family and compared key by key as multisets at page precision. Prints each key's
//! counts and any difference (`cargo test -p seoul-site --test fills_s5 -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

#[path = "support/site_view.rs"]
mod site_view;

use std::collections::{BTreeMap, BTreeSet};

use kit::Kit;
use poly::band::band_yrange;
use seoul_core::compact::hidden::{CRow, hides};
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::finishes::Finishes;
use seoul_core::finishes::{FinishKey, Swatches};
use seoul_core::pyround;
use seoul_core::rows::{Part, Ref};
use seoul_core::{ElementId, ElementRows};
use seoul_site::consts::base::kit_reads::BRASS_LINE_PATH;
use seoul_site::consts::base::{D_LINK, D_PLAZA_R, D_PRIMARY, D_WALK};
use seoul_site::consts::geom::BAND_EPS;
use seoul_site::facts::{FillFacts, PathLine, PieceRow};
use seoul_site::fills::footpath::{Ground, links, north, south, yard};
use seoul_site::fills::out::Out;
use seoul_site::fills::path::Paving;
use seoul_site::fills::{exit, face_kerb, forecourt, walk};
use seoul_site::names::ids::{self, FORECOURTS};
use seoul_site::names::kinds::FILL_ORDER;
use seoul_site::names::rows::{EXIT_COMPONENT, role};
use seoul_site::oracle::{OracleKey, OracleRow, PageOracle, compare, family_of};
use seoul_site::primaries::frame::roads::boulevard_band;
use seoul_site::primaries::view::poly_center;

/// The page's places (`seoul_plan.DIGITS`): a piece's place compares at this.
const PAGE_DIGITS: i32 = 3;

/// The step between the link runs' starts the rule is tested at, studs.
const LINK_SCAN: f64 = 7.0;

/// The path names S5 lays, by their heads (the forecourt, the walks and corners, the footpath groups).
const NAME_HEADS: [&str; 7] = [
    "forecourt",
    "tower",
    "south",
    "north",
    "promenade",
    "link",
    "yard_needle",
];

/// Each part of `e` keyed by its own Meta row and its model's family.
fn keyed(e: &ElementRows, into: &mut BTreeMap<OracleKey, Vec<Part>>) {
    for p in &e.parts {
        let meta = &e.meta[usize::try_from(p.meta).unwrap() - 1];
        let Ref::Local(m) = p.model else {
            panic!("a part with no local model")
        };
        let model = &e.models[usize::try_from(m).unwrap() - 1];
        let k = OracleKey {
            source_id: meta.source_id.clone(),
            component: meta.component.clone(),
            placement: meta.placement.clone(),
            family: family_of(&model.name).to_owned(),
        };
        into.entry(k).or_default().push(p.clone());
    }
}

/// Whether a page key is S5's.
fn ours(k: &OracleKey) -> bool {
    match k.component.as_str() {
        c if c == role::TOWER_KERB || c == EXIT_COMPONENT => true,
        c if c == role::PATH || c == role::PATH_PAD => NAME_HEADS.iter().any(|h| k.placement.starts_with(h)),
        _ => false,
    }
}

/// Whether a part's finish hides what it covers (the compaction's `opaque`).
fn opaque(sw: &Finishes, p: &Part) -> bool {
    sw.swatch_of(&FinishKey::of(&p.finish).unwrap()).unwrap().opaque()
}

fn element(kind: &str, key: &str) -> Out {
    Out::new(ElementId::of(ids::SECTION, kind, key).unwrap())
}

#[test]
fn s5s_fills_meet_the_page() {
    let repo = site_view::repo();
    let view = site_view::site_view(&repo);
    let kit = Kit::load(&repo).unwrap();
    let sw = Finishes::load(&repo).unwrap();
    let pv = Paving::new(&view.facts.district, kit.number(&COPLANAR_SET_PATH).unwrap());
    let brass_w = kit.number(&BRASS_LINE_PATH).unwrap();
    let joint_tol = kit.number(&JOINT_TOL_PATH).unwrap();
    assert!(FILL_ORDER.contains(&seoul_site::names::kinds::FOOTPATH));
    let d = &view.facts.district;
    let mut built = BTreeMap::new();
    let mut lost = Vec::new();
    let mut bollards = Vec::new();
    for n in FORECOURTS {
        let mut o = element(seoul_site::names::kinds::FORECOURT, &ids::forecourt_key(n));
        forecourt::forecourt(&mut o, &view, &pv, n).unwrap();
        keyed(&o.finish(FillFacts::default(), &sw, d).unwrap().rows, &mut built);
    }
    for e in &view.facts.archive.exits {
        let key = e.route_id.rsplit('.').next().unwrap();
        let mut o = element(seoul_site::names::kinds::EXIT, key);
        exit::exit(&mut o, &view, &pv, e, brass_w).unwrap();
        let out = o.finish(FillFacts::default(), &sw, d).unwrap();
        bollards.extend(out.facts.pieces.iter().cloned());
        keyed(&out.rows, &mut built);
    }
    let mut lane: Vec<PathLine> = Vec::new();
    for (fi, t) in view.towers.iter().enumerate() {
        let mut o = element(seoul_site::names::kinds::WALK, t.key());
        walk::walks(&mut o, &view, &pv, fi, D_WALK).unwrap();
        let out = o.finish(FillFacts::default(), &sw, d).unwrap();
        lane.extend(out.facts.paths.iter().cloned());
        keyed(&out.rows, &mut built);
        let mut o = element(seoul_site::names::kinds::FACE_KERB, t.key());
        face_kerb::face_kerbs(&mut o, &view, &pv, fi, (D_WALK, joint_tol)).unwrap();
        keyed(&o.finish(FillFacts::default(), &sw, d).unwrap().rows, &mut built);
    }
    // One element per footpath group, as the nodes lay them (each compacted on its own).
    let g = Ground::new(&view, &pv, D_WALK);
    let group = |key: &str| element(seoul_site::names::kinds::FOOTPATH, key);
    let mut o = group(ids::FOOTPATHS[0]);
    south(&mut o, &g).unwrap();
    keyed(&o.finish(FillFacts::default(), &sw, d).unwrap().rows, &mut built);
    let mut o = group(ids::FOOTPATHS[1]);
    lost.extend(north::north(&mut o, &g).unwrap());
    keyed(&o.finish(FillFacts::default(), &sw, d).unwrap().rows, &mut built);
    for (k, key) in links::LINKS.iter().enumerate() {
        let mut o = group(key);
        lost.extend(links::link(&mut o, &g, k).unwrap());
        keyed(&o.finish(FillFacts::default(), &sw, d).unwrap().rows, &mut built);
    }
    let mut o = group(ids::YARD_PATH);
    let (yard_x, yard_lost) = yard::yard_link(&mut o, &g, &lane).unwrap();
    lost.extend(yard_lost);
    keyed(&o.finish(FillFacts::default(), &sw, d).unwrap().rows, &mut built);
    println!("yard_link_x {yard_x}; lost {lost:?}");
    // The links' lines against their `far` (D link off the walk edge): whether link_line's rule moved them.
    let band = boulevard_band(d, &view.facts.block);
    for (k, name) in links::LINKS.iter().enumerate() {
        let sg = if k == 0 { -1.0 } else { 1.0 };
        let far = band[k] + sg * D_LINK;
        let ys: BTreeSet<i64> = built
            .iter()
            .filter(|(key, _)| key.component == role::PATH && key.placement == *name)
            .flat_map(|(_, v)| v.iter().map(|p| p.centre[1].0))
            .collect();
        println!("{name}: far {far:.3}, its rows' y {ys:?}");
    }
    // The exits' bollards, each one of the page's Pieces at page precision.
    let page = PageOracle::load(&repo).unwrap();
    let place = |p: &PieceRow| {
        (
            p.kind.clone(),
            p.at.map(|v| pyround(v, PAGE_DIGITS).to_bits()),
            pyround(p.yaw, PAGE_DIGITS).to_bits(),
            p.seed,
        )
    };
    let on_page: Vec<_> = page.pieces().iter().map(place).collect();
    let unmatched: Vec<&PieceRow> = bollards.iter().filter(|b| !on_page.contains(&place(b))).collect();
    println!("{} exit bollards, {} not on the page", bollards.len(), unmatched.len());
    assert!(unmatched.is_empty(), "bollards not on the page: {unmatched:?}");

    let keys: BTreeSet<OracleKey> = page.keys().filter(|k| ours(k)).chain(built.keys()).cloned().collect();
    let (mut same, mut bad, mut rounded, mut hidden) = (0, Vec::new(), Vec::new(), Vec::new());
    for k in &keys {
        let parts = built.get(k).map_or(&[][..], Vec::as_slice);
        let got: Vec<OracleRow> = parts.iter().map(OracleRow::from).collect();
        let d = compare(page.rows(k), &got);
        same += d.same;
        if !d.is_equal() {
            println!(
                "{} {} {} {}: page {} built {} same {} missing {} extra {}",
                k.source_id,
                k.component,
                k.placement,
                k.family,
                page.rows(k).len(),
                got.len(),
                d.same,
                d.missing.len(),
                d.extra.len()
            );
            for m in &d.missing {
                println!("  missing {:?} {:?} {:?} {}", m.centre, m.size, m.angles, m.finish);
            }
            for x in &d.extra {
                println!("  extra   {:?} {:?} {:?} {}", x.centre, x.size, x.angles, x.finish);
            }
            let containers: Vec<Part> = built
                .iter()
                .filter(|(o, _)| *o != k)
                .flat_map(|(_, v)| v.iter().filter(|p| opaque(&sw, p)).cloned())
                .collect();
            let extra: Vec<&Part> = d
                .extra
                .iter()
                .filter_map(|x| parts.iter().find(|p| OracleRow::from(*p) == *x))
                .collect();
            if d.missing.len() == d.extra.len() && d.missing.iter().zip(&d.extra).all(|(m, x)| within_a_step(m, x)) {
                rounded.push(k.clone());
            } else if d.missing.is_empty()
                && extra.len() == d.extra.len()
                && extra.iter().all(|x| hidden_by(x, &containers))
            {
                hidden.push(k.clone());
            } else {
                bad.push(k.clone());
            }
        }
    }
    println!(
        "{} keys, {same} rows equal; {} keys a lattice step off (a page-rounded input), {} with rows another key's \
         part hides (the Python's section-wide compaction removes them; S8's diff lists them), {} keys differ",
        keys.len(),
        rounded.len(),
        hidden.len(),
        bad.len()
    );
    assert!(lost.is_empty(), "lost links: {lost:?}");
    assert!(bad.is_empty(), "{} keys differ", bad.len());
}

/// Whether two rows agree but for at most one lattice step in each place and size (an input the page holds rounded to
/// its places, such as the held District block's yard).
fn within_a_step(a: &OracleRow, b: &OracleRow) -> bool {
    let near = |x: &[geom::Milli; 3], y: &[geom::Milli; 3]| x.iter().zip(y).all(|(p, q)| (p.0 - q.0).abs() <= 1);
    a.shape == b.shape
        && a.finish == b.finish
        && a.flags == b.flags
        && near(&a.centre, &b.centre)
        && near(&a.size, &b.size)
        && near(&a.angles, &b.angles)
}

/// Whether one of `containers` (opaque parts of S5's other keys) hides `x` by seoul-core's compaction rule (`hides`):
/// what the Python's section-wide compaction removes and a per-element one can't.
fn hidden_by(x: &Part, containers: &[Part]) -> bool {
    let row = CRow::new(usize::MAX, x.clone(), String::new());
    containers.iter().enumerate().any(|(i, c)| {
        let boxed = CRow::new(i + 1, c.clone(), String::new());
        hides(&boxed, &boxed.frame(), &row)
    })
}

/// `link_line`'s passes as the Python runs them (`seoul_landscape.py:623`, at most `LINK_STEPS` 16): the reference
/// the one-pass rule is held to; `None` where they don't settle.
fn link_line_passes(g: &Ground<'_>, sg: f64, edge_y: f64, x_start: f64) -> Option<f64> {
    const LINK_STEPS: usize = 16;
    let v = g.view;
    let r = D_PLAZA_R + g.pv.joint;
    let gap = D_PRIMARY / 2.0 + g.walk_w + 2.0 * g.pv.joint;
    let parts: Vec<&Vec<geom::Vec2>> = v
        .foundation_parts
        .iter()
        .flatten()
        .filter(|q| (poly_center(q).y - v.root.y) * sg > 0.0)
        .collect();
    let far = edge_y + sg * D_LINK;
    let mut yl = far;
    for _ in 0..LINK_STEPS {
        let x_end = v.circle_x(yl, r, true);
        let over: Vec<(f64, f64)> = parts.iter().filter_map(|q| band_yrange(q, x_start, x_end)).collect();
        let mut near = far;
        if !over.is_empty() {
            near = if sg > 0.0 {
                far.min(over.iter().map(|b| b.0).fold(f64::INFINITY, f64::min) - gap)
            } else {
                far.max(over.iter().map(|b| b.1).fold(f64::NEG_INFINITY, f64::max) + gap)
            };
        }
        if (near - yl).abs() < BAND_EPS {
            return Some(near);
        }
        yl = near;
    }
    None
}

#[test]
fn link_lines_rule_meets_the_pythons_passes() {
    let repo = site_view::repo();
    let view = site_view::site_view(&repo);
    let kit = Kit::load(&repo).unwrap();
    let pv = Paving::new(&view.facts.district, kit.number(&COPLANAR_SET_PATH).unwrap());
    let g = Ground::new(&view, &pv, D_WALK);
    let band = boulevard_band(&view.facts.district, &view.facts.block);
    let (x0, x1) = (view.frame().bounds[0], view.root.x - D_PLAZA_R);
    let (mut cases, mut moved, mut unsettled) = (0, 0, 0);
    for (k, sg) in [(0, -1.0), (1, 1.0)] {
        let far = band[k] + sg * D_LINK;
        let mut x = x0;
        while x < x1 {
            match link_line_passes(&g, sg, band[k], x) {
                Some(want) => {
                    let got = links::link_line(&g, sg, band[k], x).unwrap();
                    assert!(
                        (got - want).abs() <= BAND_EPS,
                        "side {sg} x {x}: rule {got}, passes {want}"
                    );
                    cases += 1;
                    moved += usize::from((got - far).abs() > BAND_EPS);
                }
                None => unsettled += 1,
            }
            x += LINK_SCAN;
        }
    }
    println!(
        "link_line: {cases} runs agree with the passes, {moved} of them off far; {unsettled} the passes don't settle"
    );
    assert!(
        moved > 0,
        "no run moved the line off far: the rule's candidates went untested"
    );
}
