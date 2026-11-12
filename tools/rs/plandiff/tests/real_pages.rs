//! The diff on the committed Seoul plan (read once through `luaupage`, by the test adapter in `common`): the plan against
//! itself reports nothing; every part nudged by less than MOVE_TOL reports nothing; one element shifted by a stud and
//! one part dropped report exactly those changes, with SKY GATE's seat-line corner as a named case and the dropped
//! part's element as a region group. Each diff's time prints (`cargo test --release -p plandiff --test real_pages --
//! --nocapture` for the release figures). Nothing here hard-codes a count, an element or a page: the pages regenerate.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod common;

use std::collections::{BTreeMap, BTreeSet};
use std::sync::LazyLock;
use std::time::Instant;

use geom::{Aabb3, Vec2, Vec3};
use plandiff::{Case, ChangeKind, Counts, Diff, MOVE_TOL, Options, Part, RegionGroup, diff};

/// The committed plan's parts, read once for every test here.
static PARTS: LazyLock<Vec<Part>> = LazyLock::new(|| {
    let start = Instant::now();
    let parts = common::seoul_parts();
    println!("read {} parts in {:.3} s", parts.len(), start.elapsed().as_secs_f64());
    parts
});

/// SKY GATE's seat-line corner (b3's analysis of the roof skin's gaps, scratchpad `b3/impl-gaps.md`): the nose of the
/// step at plan (1530.8, -410) and the 0.608 joint at (1528.05, -418.09), on lobe 1's courses 84 and 85. The box holds
/// both points with a few studs round them, over the roof's height there (the Roof parts near the corner lie between
/// z 104 and 112).
const SKY_GATE_CORNER: Vec2 = Vec2::new(1530.8, -410.0);
const SKY_GATE_JOINT: Vec2 = Vec2::new(1528.05, -418.09);
const CASE_MARGIN: f64 = 4.0;
const CASE_Z: (f64, f64) = (100.0, 115.0);
const SKY_GATE_CASE: &str = "SKY GATE seat-line corner";

/// The shift of the perturbed element: one stud, off every axis so a regular grid of parts can't alias onto itself.
const SHIFT: Vec3 = Vec3::new(0.6, 0.8, 0.0);
/// The nudge of every part in the jittered copy, kept under MOVE_TOL whatever its direction.
const JITTER: f64 = 0.02;
/// The jitter's directions cycle through these (a fixed spread, no generator).
const JITTER_DIRS: [Vec3; 4] = [
    Vec3::new(1.0, 0.0, 0.0),
    Vec3::new(0.0, -1.0, 0.0),
    Vec3::new(0.0, 0.0, 1.0),
    Vec3::new(-0.6, 0.0, 0.8),
];
const SLACK: f64 = 1e-6;
const REGION: &str = "former ACCEPT regions";

fn sky_gate_case() -> Case {
    let lo = Vec3::new(
        SKY_GATE_CORNER.x.min(SKY_GATE_JOINT.x) - CASE_MARGIN,
        SKY_GATE_CORNER.y.min(SKY_GATE_JOINT.y) - CASE_MARGIN,
        CASE_Z.0,
    );
    let hi = Vec3::new(
        SKY_GATE_CORNER.x.max(SKY_GATE_JOINT.x) + CASE_MARGIN,
        SKY_GATE_CORNER.y.max(SKY_GATE_JOINT.y) + CASE_MARGIN,
        CASE_Z.1,
    );
    Case {
        name: SKY_GATE_CASE.into(),
        description: "the roof skin where SKY GATE's step meets the seat line (b3: 4 holes and a 0.608 joint)".into(),
        aabb: Aabb3::new(lo, hi).unwrap(),
    }
}

fn options(join: bool) -> Options {
    Options {
        label_a: "committed SeoulPlan".into(),
        label_b: "committed SeoulPlan".into(),
        join,
        regions: Vec::new(),
        cases: vec![sky_gate_case()],
    }
}

fn timed(label: &str, a: &[Part], b: &[Part], options: &Options) -> Diff {
    let start = Instant::now();
    let d = diff(a, b, options).unwrap();
    println!(
        "{label}: {} parts, diff in {:.3} s",
        a.len(),
        start.elapsed().as_secs_f64()
    );
    d
}

fn all(d: &Diff) -> Counts {
    Counts::of(d.elements.iter().flat_map(|e| e.changes()))
}

#[test]
fn the_plan_against_itself_reports_nothing() {
    let parts = &*PARTS;
    let raw = timed("self-diff, raw", parts, parts, &options(false));
    assert_eq!(all(&raw).total(), 0);
    let joined = timed("self-diff, joined", parts, parts, &options(true));
    assert_eq!(all(&joined).total(), 0);
    assert!(joined.elements.iter().all(|e| e.raw.is_empty()));
    let text = joined.text();
    assert!(text.contains(&format!("VERDICT {SKY_GATE_CASE}: UNCHANGED")), "{text}");
    assert_eq!(joined.csv().lines().count(), 1);
    let (a, j): (usize, usize) = joined
        .elements
        .iter()
        .fold((0, 0), |(a, j), e| (a + e.parts[0], j + e.joined_parts.unwrap()[0]));
    println!("parts {a}, joined {j}");
}

#[test]
fn nudges_under_the_tolerance_report_nothing() {
    let parts = &*PARTS;
    let jittered: Vec<Part> = parts
        .iter()
        .enumerate()
        .map(|(i, p)| {
            let mut q = p.clone();
            q.frame.position = p.centre() + JITTER_DIRS[i % JITTER_DIRS.len()] * JITTER;
            q
        })
        .collect();
    let d = timed("jittered", parts, &jittered, &options(false));
    let c = all(&d);
    assert_eq!(c.total(), 0, "{c:?}");
}

/// The element with a part centred in SKY GATE's case box that has the most parts (then the first id).
fn element_in_the_case(parts: &[Part]) -> String {
    let case = sky_gate_case();
    let inside: BTreeSet<&str> = parts
        .iter()
        .filter(|p| case.aabb.contains_point(p.centre()))
        .map(|p| p.element.as_str())
        .collect();
    let mut sizes: BTreeMap<&str, usize> = BTreeMap::new();
    for p in parts.iter().filter(|p| inside.contains(p.element.as_str())) {
        *sizes.entry(p.element.as_str()).or_default() += 1;
    }
    let (element, _) = sizes
        .into_iter()
        .max_by(|x, y| x.1.cmp(&y.1).then(y.0.cmp(x.0)))
        .unwrap();
    element.to_owned()
}

#[test]
fn a_shifted_element_and_a_dropped_part_are_exactly_the_changes() {
    let parts = &*PARTS;
    let shifted = element_in_the_case(parts);
    let dropped = parts.iter().position(|p| p.element != shifted).unwrap();
    let dropped_element = parts[dropped].element.clone();
    let mut b: Vec<Part> = Vec::with_capacity(parts.len());
    for (i, p) in parts.iter().enumerate() {
        if i == dropped {
            continue;
        }
        let mut q = p.clone();
        if q.element == shifted {
            q.frame.position = p.centre() + SHIFT;
        }
        b.push(q);
    }
    let members: Vec<&Part> = parts.iter().filter(|p| p.element == shifted).collect();
    // No alias: no shifted part lands within MOVE_TOL of another like part of its element.
    for p in &members {
        let to = p.centre() + SHIFT;
        let alias = members
            .iter()
            .any(|q| q.shape == p.shape && q.finish == p.finish && q.centre().distance(to) <= MOVE_TOL);
        assert!(!alias, "the shift aliases in {shifted}");
    }
    let mut opts = options(false);
    opts.regions = vec![RegionGroup {
        name: REGION.into(),
        elements: BTreeSet::from([dropped_element.clone()]),
        boxes: Vec::new(),
    }];
    let d = timed("perturbed", parts, &b, &opts);
    let c = all(&d);
    assert_eq!(
        (c.removed, c.added, c.moved, c.turned),
        (1, 0, members.len(), 0),
        "{c:?}"
    );
    for e in d.elements.iter().filter(|e| !e.changes().is_empty()) {
        assert!(e.element == shifted || e.element == dropped_element, "{}", e.element);
    }
    for ch in d.elements.iter().flat_map(|e| e.changes()) {
        match ch.kind {
            ChangeKind::Moved => assert!((ch.distance - SHIFT.length()).abs() < SLACK, "{}", ch.distance),
            ChangeKind::Removed => assert_eq!(ch.a.as_ref().unwrap().index, dropped),
            _ => unreachable!(),
        }
    }
    let text = d.text();
    let main = text.split("REGION GROUPS").next().unwrap();
    assert!(!main.contains(&format!("ELEMENT {dropped_element}:")), "{text}");
    assert!(main.contains(&format!("ELEMENT {shifted}:")), "{text}");
    assert!(text.contains(&format!(
        "REGION GROUP {REGION}: added 0 removed 1 moved 0 turned 0 reflagged 0 in 1 elements"
    )));
    assert!(text.contains(&format!("VERDICT {SKY_GATE_CASE}: CHANGED")), "{text}");
    let summary: Vec<&str> = text
        .lines()
        .filter(|l| l.starts_with("VERDICT") || l.starts_with("TOTAL"))
        .collect();
    println!("shifted {shifted} ({} parts)\n{}", members.len(), summary.join("\n"));
}
