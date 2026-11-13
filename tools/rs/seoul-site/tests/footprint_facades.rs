//! The Stage B footprints (package S7) from b6's Towers facts (`tools/rs/seoul-facades/facts/towers.json`), and the
//! whole Site built on them (`support/site_run.rs`'s `build_stage_b`, the run's default):
//! - each footprint is counter-clockwise, simple and outside the drum's outer line, as are its parts, each convex and
//!   within the polygon's bounds;
//! - on the build: no blocking `site.*` FAIL (every outcome printed), no change the diff leaves unexplained, no Site
//!   part's plan centre inside a tower's hall (`hall.outline`), and a Site part's walkable top over each of the corner
//!   holes of `docs/reviews/64-towers-review.md` finding 2 (the review's twelve centroids, in its raster band); printed
//!   beside:
//!   the per-element diff against the held Python page (`seoul_site::diff`, with the Stage B footprints' case), each
//!   apron's part count, the page's parts in each hall and in each tower's grade parts, and the diff's changes within
//!   SETBACK of each footprint.
//!
//! Prints the figures (`cargo test -p seoul-site --test footprint_facades -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "support/site_run.rs"]
mod site_run;

use std::collections::BTreeMap;
use std::path::Path;

use geom::Vec2;
use poly::eps::ON_SEGMENT_EPS;
use seoul_core::Frames;
use seoul_core::consts::drum::outer_line;
use seoul_core::decode::{DecodedSection, read_section};
use seoul_core::diff_parts::part;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::Finishes;
use seoul_site::ElementOut;
use seoul_site::checks::outcome::{report as check_report, tier_table};
use seoul_site::consts::district::SETBACK;
use seoul_site::diff::stage_b::{east_edges, footprint_boxes};
use seoul_site::diff::{Causes, report};
use seoul_site::facts::FillFacts;
use seoul_site::fills::apron;
use seoul_site::inputs::towers_facts::{TowersFacts, from_repo};
use seoul_site::names::ids::RAMP;
use seoul_site::oracle::{PAGES, SECTION, key_of, stage_a_section};
use seoul_site::primaries::footprint::cut::inside;
use seoul_site::primaries::footprint::facades::footprint_of;
use seoul_site::section::page::{page, write};

/// The review's corner holes (finding 2's table, hole centroids), by tower.
const HOLES: [(TowerKey, [(f64, f64); 4]); 3] = [
    (
        TowerKey::Gust,
        [(1323.0, -89.0), (1805.0, 179.0), (1599.0, 549.0), (1117.0, 280.0)],
    ),
    (
        TowerKey::Needle,
        [(1985.0, -462.0), (1985.0, 62.0), (2517.0, -461.0), (2517.0, 61.0)],
    ),
    (
        TowerKey::SkyGate,
        [(1811.0, -580.0), (1319.0, -307.0), (1128.0, -651.0), (1620.0, -924.0)],
    ),
];
/// The review's raster band: a part's walkable top between these z (finding 2's evidence).
const TOP_BAND: (f64, f64) = (-1.0, 0.3);
/// A local axis this near vertical is a flat part's height.
const VERTICAL: f64 = 0.99;

fn facts() -> TowersFacts {
    from_repo(&site_run::repo()).unwrap()
}

/// `p` outside the drum's outer line or on it (a crossing the cut made, within the float's reach of the line).
fn outside(line: &[Vec2], p: Vec2) -> bool {
    !inside(line, p) || poly::locate::dist_pt_poly(p, line) <= ON_SEGMENT_EPS
}

fn bounds(points: &[Vec2]) -> [f64; 4] {
    points.iter().fold(
        [f64::INFINITY, f64::INFINITY, f64::NEG_INFINITY, f64::NEG_INFINITY],
        |[x0, y0, x1, y1], p| [x0.min(p.x), y0.min(p.y), x1.max(p.x), y1.max(p.y)],
    )
}

#[test]
fn the_facades_footprints_hold_their_invariants() {
    let ctx = Frames::load(&site_run::repo()).unwrap();
    let line = outer_line(&ctx);
    let f = facts();
    for t in TowerKey::ALL {
        let tf = f.tower(t).unwrap();
        let fp = footprint_of(tf, &ctx).unwrap();
        let b = bounds(&fp.points);
        println!(
            "footprint {}: {} points (facts {}), {} parts (facts {}), bounds {b:?} (facts {:?})",
            t.key(),
            fp.points.len(),
            tf.footprint.len(),
            fp.parts.len(),
            tf.grade_parts.len(),
            bounds(&tf.footprint)
        );
        assert_eq!(fp.tower, t);
        assert!(poly::polygon::signed_area(&fp.points) > 0.0, "{}: CCW", t.key());
        assert!(poly::simple::is_simple(&fp.points), "{}: simple", t.key());
        assert!(
            fp.points.iter().all(|&p| outside(&line, p)),
            "{}: outside the line",
            t.key()
        );
        let [x0, y0, x1, y1] = b;
        for q in &fp.parts {
            assert!(poly::convex::is_convex_any(q), "{}: convex part {q:?}", t.key());
            assert!(poly::polygon::signed_area(q) > 0.0, "{}: CCW part", t.key());
            assert!(
                q.iter().all(|&p| outside(&line, p)),
                "{}: part outside the line",
                t.key()
            );
            let [a0, b0, a1, b1] = bounds(q);
            assert!(
                a0 >= x0 && b0 >= y0 && a1 <= x1 && b1 <= y1,
                "{}: part within the bounds",
                t.key()
            );
        }
    }
}

/// The page of the Stage B build written under the test's target folder, decoded.
fn built_page() -> DecodedSection {
    let repo = site_run::repo();
    let p = page(site_run::build_stage_b(), &Finishes::load(&repo).unwrap()).unwrap();
    let root = Path::new(env!("CARGO_TARGET_TMPDIR")).join("seoul-site-stage-b");
    write(&root.join(PAGES), &p).unwrap();
    read_section(&root.join(PAGES), SECTION).unwrap()
}

/// The parts of `s` whose plan centre is inside one of `outlines`, by model family.
fn inside_of(s: &DecodedSection, outlines: &[Vec<Vec2>]) -> BTreeMap<String, usize> {
    let mut out = BTreeMap::new();
    for p in &s.rows.parts {
        let [x, y, _] = p.centre_f64();
        let c = Vec2::new(x, y);
        if outlines.iter().any(|o| poly::locate::point_in_polygon(o, c)) {
            let fam = key_of(&s.rows, p).map_or_else(String::new, |k| k.family);
            *out.entry(fam).or_insert(0) += 1;
        }
    }
    out
}

/// Whether a flat part of `s` has its top in [`TOP_BAND`] over the plan point `q`.
fn covered(s: &DecodedSection, q: Vec2) -> bool {
    s.rows.parts.iter().any(|row| {
        let p = part("", row);
        let r = p.frame.rotation;
        let Some(k) = (0..3).find(|&k| r.column(k).z.abs() > VERTICAL) else {
            return false;
        };
        let pos = p.frame.position;
        let size = [p.size.x, p.size.y, p.size.z];
        let top = pos.z + size[k] / 2.0 * r.column(k).z.abs();
        let (dx, dy) = (q.x - pos.x, q.y - pos.y);
        top >= TOP_BAND.0
            && top <= TOP_BAND.1
            && (0..3)
                .filter(|&i| i != k)
                .all(|i| (dx * r.column(i).x + dy * r.column(i).y).abs() <= size[i] / 2.0)
    })
}

#[test]
fn the_stage_b_build_passes_its_checks_clears_the_halls_and_fills_the_corners() {
    // The figures below are printed for the director's review of the diff; the assertions are the invariants.
    let repo = site_run::repo();
    let b = site_run::build_stage_b();
    let table = tier_table(&repo).unwrap();
    let r = check_report(&table, &b.outcomes().unwrap()).unwrap();
    for line in r.lines() {
        println!("{line}");
    }
    let committed = stage_a_section(&repo).unwrap();
    let built = built_page();
    let ramp = b
        .view
        .openings
        .iter()
        .flatten()
        .find(|o| o.key == RAMP.key)
        .map(|o| o.rect);
    let boxes = footprint_boxes(&b.view.footprints, &b.view.block.plate_cuts);
    let edges = east_edges(b.view.frame.east, b.view.district.plates_east);
    let causes = Causes::new(b.view.district.joint, ramp)
        .with_footprints(boxes)
        .with_east_edges(edges);
    let diff = report(&committed, &built, &causes).unwrap();
    println!("{}", diff.text().lines().take(80).collect::<Vec<_>>().join("\n"));
    for c in diff.unexplained() {
        let at = c.b.as_ref().or(c.a.as_ref()).map(|p| (p.centre, p.size));
        println!("unexplained: {} {:?} at {at:?}", c.element, c.kind);
    }
    assert!(diff.unexplained().is_empty(), "the diff leaves changes unexplained");
    for t in TowerKey::ALL {
        let apron: ElementOut<FillFacts> = b.get(&apron::id(t.key()).unwrap()).unwrap();
        println!("{} apron: {} parts", t.key(), apron.rows.parts.len());
    }
    println!(
        "parts: page {}, built {}",
        committed.rows.parts.len(),
        built.rows.parts.len()
    );
    let f = facts();
    for t in TowerKey::ALL {
        let tf = f.tower(t).unwrap();
        let hall = std::slice::from_ref(&tf.hall.outline);
        let in_hall = inside_of(&built, hall);
        println!(
            "{} hall: page {:?}, built {in_hall:?}",
            t.key(),
            inside_of(&committed, hall)
        );
        assert!(in_hall.is_empty(), "{}: Site parts in the hall", t.key());
        println!(
            "{} grade parts: page {:?}, built {:?}",
            t.key(),
            inside_of(&committed, &tf.grade_parts),
            inside_of(&built, &tf.grade_parts)
        );
    }
    let mut near: BTreeMap<(&str, String), usize> = BTreeMap::new();
    for c in diff.diff.elements.iter().flat_map(|e| e.changes()) {
        let Some(at) = c.b.as_ref().or(c.a.as_ref()) else {
            continue;
        };
        let p = Vec2::new(at.centre.x, at.centre.y);
        if let Some(fp) = b.view.footprints.iter().find(|fp| {
            poly::locate::point_in_polygon(&fp.points, p) || poly::locate::dist_pt_poly(p, &fp.points) <= SETBACK
        }) {
            *near.entry((fp.tower.key(), format!("{:?}", c.kind))).or_insert(0) += 1;
        }
    }
    println!("changes within SETBACK of a footprint, by tower and kind: {near:?}");
    for (t, holes) in HOLES {
        for (x, y) in holes {
            let q = Vec2::new(x, y);
            println!(
                "{} hole ({x}, {y}): page {}, built {}",
                t.key(),
                covered(&committed, q),
                covered(&built, q)
            );
            assert!(covered(&built, q), "{} hole ({x}, {y}) open", t.key());
        }
    }
    assert_eq!(r.counts().blocking_fail, 0, "a blocking check failed");
}
