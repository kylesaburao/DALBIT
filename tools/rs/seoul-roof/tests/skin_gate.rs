//! P15's named case and its crest seams (decision 4; inputs `tests/skin`).
//!
//! - The named joint: SKY GATE's seat-line corner, course 0229 (lobe 1, local course 85), laid on the Python's domain
//!   with no seam and no lift as `seoul_roof_skin` lays it, reproduces the page's 53 parts and the joint of 0.608 at
//!   (1528.05, -418.09): the figure the user's accepted entry holds (`skin::accept`).
//! - The inward steps: SKY GATE's two runs of reflex chain vertices, one under its beak bridge and one under the
//!   return's J bridge; NEEDLE's and GUST's chains have none. The crest seams are those bridges' start and end rays (three: the J bridge ends where
//!   the beak's starts).
//! - The accepted-entry rule: an entry matches only its own joint at its figure, and fails when the figure changes.
//!
//! cargo test -p seoul-roof --test skin_gate -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::print_stdout)]

mod skin;

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::shell::BridgeKind;
use seoul_core::facts::tower_key::TowerKey;
use seoul_roof::lattice::lines::lobe_lines;
use seoul_roof::skin::accept::{AcceptedJoint, HAIRLINE, judge};
use seoul_roof::skin::bay::HeadJoint;
use seoul_roof::skin::courses::{courses, pencils};
use seoul_roof::skin::crown::crown;
use seoul_roof::skin::domain::skin_domain;
use seoul_roof::skin::laying::{Lay, LayOut, lay_strip};
use seoul_roof::skin::part::StripId;
use seoul_roof::skin::seam::{covering, seams, steps};

/// The named joint: course 0229's head joint at SKY GATE's seat-line corner on the Python's lay (the user's figure,
/// brief 62 "P15 stop gate (2026-11-12)").
const NAMED: AcceptedJoint = AcceptedJoint {
    strip: StripId::Course(229),
    at: Vec2::new(1528.05, -418.09),
    opening: 0.608,
};
/// The named joint's lobe.
const LOBE: usize = 1;
/// SKY GATE's inward steps.
const SKY_GATE_STEPS: usize = 2;
/// SKY GATE's crest seams: its two steps' bridges' start and end rays, the J bridge's end on the beak's start.
const SKY_GATE_SEAMS: usize = 3;
/// How near the named point a joint is printed.
const NEAR: f64 = 20.0;

#[test]
fn course_0229_on_the_python_lay() {
    let s = skin::shell();
    let r = skin::rules();
    let cr = crown(&s, &r).unwrap();
    let entry = NAMED;
    let StripId::Course(number) = entry.strip else {
        panic!("the entry names a course")
    };
    let mut before = 0u32;
    for k in 0..LOBE {
        let poly = skin::python_poly(&s, k, &r);
        let p = pencils(&s, k, &poly).unwrap();
        before += u32::try_from(p.0.last - p.0.first).unwrap();
    }
    let poly = skin::python_poly(&s, LOBE, &r);
    let all = courses(LOBE, pencils(&s, LOBE, &poly).unwrap(), &r, before).unwrap();
    let course = all.iter().find(|c| c.strip.tag.strip == entry.strip).unwrap();
    let lay = Lay {
        shell: &s,
        rules: r,
        joints: &course.joints,
        pick: true,
        crown: &cr,
        seams: &[],
        lift: None,
    };
    let mut out = LayOut::default();
    lay_strip(&lay, &mut out, &course.strip, &poly).unwrap();
    let near = out
        .gaps
        .iter()
        .min_by(|a, b| dist(a.at, entry.at).total_cmp(&dist(b.at, entry.at)))
        .unwrap();
    let page = skin::page_skin();
    let theirs = page.get(&entry.strip.source_id()).map_or(0, Vec::len);
    println!(
        "course {number:04} (local {:?}): {} parts (page {theirs}); joint at ({:.2}, {:.2}) opening {:.4}",
        course.strip.tag.course,
        out.parts.len(),
        near.at.x,
        near.at.y,
        near.opening
    );
    assert_eq!(out.parts.len(), theirs);
    assert!(dist(near.at, entry.at) < 0.01, "{:?}", near.at);
    assert!((near.opening - entry.opening).abs() < 5e-4, "{}", near.opening);
}

#[test]
fn inward_steps_and_their_seams() {
    let s = skin::shell();
    let found = steps(&s);
    for st in &found {
        let key = s.seats[st.tower].key;
        let kinds = covering(&s, st).unwrap();
        let chain = &s.edges[st.tower].chain;
        let (p, q) = (chain[st.first], chain[st.last]);
        println!(
            "{key:?}: vertices {}..{} ({:.2}, {:.2}) to ({:.2}, {:.2}), covered by {kinds:?}",
            st.first, st.last, p.x, p.y, q.x, q.y
        );
        assert_eq!(key, TowerKey::SkyGate);
        assert_eq!(kinds.len(), 1, "one bridge covers each step");
    }
    assert_eq!(found.len(), SKY_GATE_STEPS);
    let kinds: Vec<BridgeKind> = found.iter().flat_map(|st| covering(&s, st).unwrap()).collect();
    assert!(kinds.iter().any(|k| matches!(k, BridgeKind::Beak { .. })));
    assert!(kinds.iter().any(|k| matches!(k, BridgeKind::ReturnJ { .. })));
    let list = seams(&s).unwrap();
    for sm in &list {
        println!(
            "seam: crease {} from ({:.2}, {:.2}) to ({:.2}, {:.2})",
            sm.crease, sm.outer.x, sm.outer.y, sm.inner.x, sm.inner.y
        );
    }
    assert_eq!(list.len(), SKY_GATE_SEAMS);
}

/// Course 0229 rule by rule (printed): the Python's domain and the decision-3 domain, each with no seam and with the
/// crest seams, no lift; each lay's parts and its head joints within a few studs of the named point.
#[test]
fn course_0229_rule_by_rule() {
    let s = skin::shell();
    let r = skin::rules();
    let cr = crown(&s, &r).unwrap();
    let entry = NAMED;
    let lines: Vec<_> = (0..s.seats.len()).map(|k| lobe_lines(&s, k).unwrap()).collect();
    let dom = skin_domain(LOBE, &lines, &s, &r).unwrap();
    let list = seams(&s).unwrap();
    let python = skin::python_poly(&s, LOBE, &r);
    for (name, poly, sm) in [
        ("python domain, no seam", &python, &[][..]),
        ("python domain, seams", &python, &list[..]),
        ("decision-3 domain, no seam", &dom.poly, &[][..]),
        ("decision-3 domain, seams", &dom.poly, &list[..]),
    ] {
        let all = courses(LOBE, pencils(&s, LOBE, poly).unwrap(), &r, dom.before).unwrap();
        let course = all.iter().find(|c| c.strip.tag.strip == entry.strip).unwrap();
        let lay = Lay {
            shell: &s,
            rules: r,
            joints: &course.joints,
            pick: true,
            crown: &cr,
            seams: sm,
            lift: None,
        };
        let mut out = LayOut::default();
        lay_strip(&lay, &mut out, &course.strip, poly).unwrap();
        println!("{name}: {} parts, {} splits", out.parts.len(), out.splits.len());
        for g in out.gaps.iter().filter(|g| dist(g.at, entry.at) < NEAR) {
            println!("  joint at ({:.2}, {:.2}): {:.4}", g.at.x, g.at.y, g.opening);
        }
    }
}

#[test]
fn an_entry_matches_its_figure_exactly() {
    let at = |opening: f64| HeadJoint {
        strip: NAMED.strip,
        opening,
        at: NAMED.at,
    };
    let held = judge(&[at(NAMED.opening)], &[NAMED]);
    assert_eq!((held.accepted.len(), held.fails()), (1, false));
    let moved = judge(&[at(NAMED.opening - HAIRLINE)], &[NAMED]);
    assert_eq!((moved.open.len(), moved.unmatched.len(), moved.fails()), (1, 1, true));
    let none = judge(&[at(NAMED.opening)], &[]);
    assert!(none.fails());
}
