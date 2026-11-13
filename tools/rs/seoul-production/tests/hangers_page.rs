//! The ring hangers and their saddles against Production's committed page (package PR3; design section 11: a
//! difference goes to the director first). Two runs of the port:
//! - the control: the Python's spine curves as `seoul_roof.spine_curves_of` cuts them since 7b028a97f (by the tower's
//!   members alone, design decision 1), `seoul-roof/tests/fixtures/spines.json`'s `by_member`, give the page's
//!   `Rig.Hangers` exactly, every Saddle's `Size` and `Angles` after the page's rounding, and the page's `Hangers`
//!   parts. The dump's shipped `points` come from a Python ref that still cut NEEDLE's spine at its fin; on them
//!   [`FIN_CUT_MOVES`] (hanger 010 and saddle 013) differ from the page, and nothing else;
//! - the Rust curves (`spine_curve` on that dump's Shell and towers' members, as the Roof's spines oracle builds them):
//!   the page's `Rig.Hangers` exactly too, saddles as the control's. A hanger that moves (a RingGap would follow it)
//!   fails here, by id, and goes to the director before PR3 lands.
//!
//! `cargo test -p seoul-production --test hangers_page`
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "rig/mod.rs"]
mod rig;
#[path = "../../seoul-roof/tests/spines/mod.rs"]
mod spines;
mod support;

use graph::NodeId;
use seoul_core::facts::peers::{Hanger, Saddle};
use seoul_core::facts::{MemberSection, SpineCurve};
use seoul_core::pyround;
use seoul_production::detail::PRECISION;
use seoul_production::names::rows::model;
use seoul_production::rig::hangers::{archive_hangers, hangers, hangers_id};
use seoul_production::rig::rings::rig_rings;
use seoul_roof::names::keepout::{FIXTURE, class};
use seoul_roof::spines::curve::spine_curve;
use serde_json::Value;

use rig::{assert_parts, element, page_rig, page_rows};

/// The dump's curves cut by the tower's members alone: the Python's `spine_curves_of` since 7b028a97f.
const BY_MEMBER: &str = "by_member";
/// The dump's shipped curves: its Python ref still cut NEEDLE's spine at its fin.
const SHIPPED: &str = "points";
/// The hanger and saddle the fin cut moves (NEEDLE's spine over the outer house ring).
const FIN_CUT_MOVES: [&str; 2] = ["house.rigging.ring_hanger.010", "house.rigging.hanger_saddle.013"];

/// The Roof's committed spines dump.
const SPINES: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../seoul-roof/tests/fixtures/spines.json");

fn dump() -> Value {
    serde_json::from_str(&std::fs::read_to_string(SPINES).unwrap()).unwrap()
}

/// The dump's curves of `key` (`by_member`: the Python's member cut, decision 1; `points`: the dump's shipped curves),
/// in the dump's order.
fn dumped_curves(d: &Value, key: &str) -> Vec<SpineCurve> {
    spines::arr(&d["curves"])
        .iter()
        .map(|c| {
            let points = spines::pts(&c[key]);
            SpineCurve {
                tower: serde_json::from_value(c["tower"].clone()).unwrap(),
                spring: points[0],
                points,
                section: MemberSection {
                    w: spines::f(&c["section"][0]),
                    h: spines::f(&c["section"][1]),
                },
            }
        })
        .collect()
}

/// The Rust curves on the dump's Shell, each cut by its tower's members' `fixture` keep-outs.
fn rust_curves(d: &Value) -> Vec<SpineCurve> {
    let sh = spines::shell(d);
    let owner = NodeId::new("seoul.roof.keepoff.test").unwrap();
    let fixture = class(FIXTURE).unwrap();
    sh.seats
        .iter()
        .enumerate()
        .map(|(i, seat)| {
            let members: Vec<_> = spines::arr(&d["seats"][i]["tower_members"])
                .iter()
                .map(spines::member)
                .collect();
            let keep = spines::fixture_keep_outs(&owner, &members);
            spine_curve(&sh, seat, keep.as_slice(), &fixture).unwrap()
        })
        .collect()
}

/// The hangers element on `curves`.
fn on(curves: &[SpineCurve]) -> seoul_production::ElementOut<Vec<Hanger>> {
    let (archive, frames, _) = support::load();
    let rings = rig_rings(&frames, archive.objects()).unwrap();
    let primary = archive_hangers(&frames, archive.objects()).unwrap();
    hangers(element(&hangers_id().unwrap()), curves, &rings, &primary).unwrap()
}

/// A saddle as the page holds it: every value rounded.
fn paged(s: &Saddle) -> Saddle {
    let r = |p: geom::Vec3| {
        geom::Vec3::new(
            pyround(p.x, PRECISION),
            pyround(p.y, PRECISION),
            pyround(p.z, PRECISION),
        )
    };
    Saddle {
        id: s.id.clone(),
        seat: s.seat,
        c: s.c,
        size: r(s.size),
        angles: r(s.angles),
    }
}

/// A hanger as the page holds it.
fn paged_hanger(h: &Hanger) -> Hanger {
    Hanger {
        bar: h.bar.clone(),
        saddle: h.saddle.as_ref().map(paged),
    }
}

#[test]
fn the_control_on_the_python_curves_is_the_page() {
    let out = on(&dumped_curves(&dump(), BY_MEMBER));
    let got: Vec<Hanger> = out.facts.iter().map(paged_hanger).collect();
    let page = page_rig().hangers;
    assert_eq!(got.len(), page.len(), "hangers");
    for (g, w) in got.iter().zip(&page) {
        assert_eq!(g, w, "{}", w.bar.id);
    }
    let rows = page_rows();
    let mut count = 0;
    for h in &out.facts {
        count += assert_parts(&out.rows, &rows, &h.bar.id, model::HANGERS);
        if let Some(s) = &h.saddle {
            count += assert_parts(&out.rows, &rows, &s.id, model::HANGERS);
        }
    }
    let saddles = got.iter().filter(|h| h.saddle.is_some()).count();
    println!(
        "hangers control: {} hangers, {saddles} saddles and {count} parts as the page's",
        got.len()
    );
}

#[test]
fn the_rust_curves_hangers_are_the_page() {
    let out = on(&rust_curves(&dump()));
    let got: Vec<Hanger> = out.facts.iter().map(paged_hanger).collect();
    let page = page_rig().hangers;
    assert_eq!(got.len(), page.len(), "hangers");
    for (g, w) in got.iter().zip(&page) {
        assert_eq!(g, w, "{}: the Rust curves move it", w.bar.id);
    }
    let rows = page_rows();
    let mut count = 0;
    for h in &out.facts {
        count += assert_parts(&out.rows, &rows, &h.bar.id, model::HANGERS);
        if let Some(s) = &h.saddle {
            count += assert_parts(&out.rows, &rows, &s.id, model::HANGERS);
        }
    }
    println!(
        "hangers on the Rust curves: {} hangers and {count} parts as the page's",
        got.len()
    );
}

#[test]
fn the_dumps_fin_cut_curve_moves_one_hanger_and_its_saddle() {
    let out = on(&dumped_curves(&dump(), SHIPPED));
    let page = page_rig().hangers;
    let mut moved = Vec::new();
    for (g, w) in out.facts.iter().map(paged_hanger).zip(&page) {
        if g.bar != w.bar {
            moved.push(w.bar.id.clone());
        }
        if g.saddle != w.saddle {
            moved.extend(w.saddle.as_ref().map(|s| s.id.clone()));
        }
    }
    assert_eq!(moved, FIN_CUT_MOVES, "the shipped curves' moves");
    println!("hangers on the dump's shipped (fin cut) curves: {moved:?} differ from the page");
}
