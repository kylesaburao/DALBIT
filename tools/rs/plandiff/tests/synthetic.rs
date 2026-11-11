//! The diff on small made-up plans: each change kind, what isn't a change, the join, regions, cases, the report, the
//! CSV and the errors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;

use geom::{Aabb3, RowAngles, Vec3};
use plandiff::{Case, ChangeKind, Counts, Diff, Options, Part, PlanDiffError, RegionGroup, Shape, Side, diff};

const EL: &str = "seoul.roof.deck.lobe1";
const OTHER: &str = "seoul.roof.deck.lobe2";
const CONCRETE: &str = "P:Concrete";
const STEEL: &str = "P:Steel";
/// Parts spaced this far apart can't match each other (more than plandiff's MATCH_RADIUS).
const APART: f64 = 20.0;
/// A board's size, and its halves'.
const BOARD: Vec3 = Vec3::new(4.0, 1.0, 0.5);
const HALF_BOARD: Vec3 = Vec3::new(2.0, 1.0, 0.5);
/// Moves under and over plandiff's MOVE_TOL (0.1).
const SMALL_MOVE: f64 = 0.05;
const BIG_MOVE: f64 = 0.2;
/// A quarter turn, degrees, and float slack for the measures.
const QUARTER: f64 = 90.0;
const HALF_TURN: f64 = 180.0;
const SLACK: f64 = 1e-6;

fn at(x: f64, y: f64, z: f64) -> Vec3 {
    Vec3::new(x, y, z)
}

fn yawed(yaw: f64) -> RowAngles {
    RowAngles {
        yaw,
        ..RowAngles::default()
    }
}

fn block(element: &str, centre: Vec3, size: Vec3, angles: RowAngles, finish: &str) -> Part {
    Part::from_row(element, Shape::Block, centre, size, angles, finish, "")
}

fn board(x: f64) -> Part {
    block(EL, at(x, 0.0, 0.0), BOARD, RowAngles::default(), CONCRETE)
}

fn counts(d: &Diff) -> Counts {
    Counts::of(d.elements.iter().flat_map(|e| e.changes()))
}

fn raw_counts(d: &Diff) -> Counts {
    Counts::of(d.elements.iter().flat_map(|e| e.raw.iter()))
}

fn plain() -> Options {
    Options {
        label_a: "a".into(),
        label_b: "b".into(),
        ..Options::default()
    }
}

/// The brief's synthetic plan: kept, removed, moved 0.05, moved 0.2, turned, added.
fn plans() -> (Vec<Part>, Vec<Part>) {
    let a = vec![
        board(0.0),
        board(APART),
        board(2.0 * APART),
        board(3.0 * APART),
        board(4.0 * APART),
    ];
    let mut turned = board(4.0 * APART);
    turned.frame = geom::Frame::from_row(turned.centre(), yawed(QUARTER));
    let b = vec![
        board(0.0),
        board(2.0 * APART + SMALL_MOVE),
        board(3.0 * APART + BIG_MOVE),
        turned,
        board(5.0 * APART),
    ];
    (a, b)
}

#[test]
fn each_kind_of_change() {
    let (a, b) = plans();
    let d = diff(&a, &b, &plain()).unwrap();
    let c = counts(&d);
    assert_eq!((c.removed, c.added, c.moved, c.turned), (1, 1, 1, 1));
    let changes = d.elements[0].changes();
    let removed = changes.iter().find(|c| c.kind == ChangeKind::Removed).unwrap();
    assert_eq!(removed.a.as_ref().unwrap().index, 1);
    let added = changes.iter().find(|c| c.kind == ChangeKind::Added).unwrap();
    assert_eq!(added.b.as_ref().unwrap().index, 4);
    let moved = changes.iter().find(|c| c.kind == ChangeKind::Moved).unwrap();
    assert!((moved.distance - BIG_MOVE).abs() < SLACK, "{}", moved.distance);
    assert_eq!(
        (moved.a.as_ref().unwrap().index, moved.b.as_ref().unwrap().index),
        (3, 2)
    );
    let turned = changes.iter().find(|c| c.kind == ChangeKind::Turned).unwrap();
    assert!((turned.rotation - QUARTER).abs() < SLACK, "{}", turned.rotation);
    assert!(turned.distance < SLACK);
}

#[test]
fn a_turn_written_as_swapped_sizes_measures_its_turn() {
    // (4, 1) at yaw 0 against (1, 4) at yaw 0: the same angles, but the solid turned a quarter.
    let swapped = block(
        EL,
        at(0.0, 0.0, 0.0),
        Vec3::new(BOARD.y, BOARD.x, BOARD.z),
        yawed(0.0),
        CONCRETE,
    );
    let d = diff(&[board(0.0)], &[swapped], &plain()).unwrap();
    let changes = d.elements[0].changes();
    assert_eq!(changes.len(), 1);
    assert_eq!(changes[0].kind, ChangeKind::Turned);
    assert!((changes[0].rotation - QUARTER).abs() < SLACK, "{}", changes[0].rotation);
}

#[test]
fn the_same_solid_written_another_way_is_no_change() {
    let cube = Vec3::new(1.0, 1.0, 1.0);
    let rod = Vec3::new(4.0, 0.5, 0.5);
    let a = vec![
        block(EL, at(0.0, 0.0, 0.0), BOARD, yawed(0.0), CONCRETE),
        block(EL, at(APART, 0.0, 0.0), BOARD, yawed(0.0), CONCRETE),
        block(EL, at(2.0 * APART, 0.0, 0.0), cube, yawed(0.0), CONCRETE),
        Part::from_row(
            EL,
            Shape::Cylinder,
            at(3.0 * APART, 0.0, 0.0),
            rod,
            yawed(0.0),
            STEEL,
            "",
        ),
    ];
    let rolled = RowAngles {
        roll: QUARTER / 2.0,
        ..RowAngles::default()
    };
    let b = vec![
        block(EL, at(0.0, 0.0, 0.0), BOARD, yawed(HALF_TURN), CONCRETE),
        block(
            EL,
            at(APART, 0.0, 0.0),
            Vec3::new(BOARD.y, BOARD.x, BOARD.z),
            yawed(QUARTER),
            CONCRETE,
        ),
        block(EL, at(2.0 * APART, 0.0, 0.0), cube, yawed(QUARTER), CONCRETE),
        Part::from_row(EL, Shape::Cylinder, at(3.0 * APART, 0.0, 0.0), rod, rolled, STEEL, ""),
    ];
    let d = diff(&a, &b, &plain()).unwrap();
    assert_eq!(counts(&d).total(), 0, "{}", d.text());
}

#[test]
fn parts_match_only_inside_their_element_and_finish() {
    let a = vec![board(0.0), board(APART)];
    let mut moved_element = board(0.0);
    moved_element.element = OTHER.into();
    let mut refinished = board(APART);
    refinished.finish = STEEL.into();
    let d = diff(&a, &[moved_element, refinished], &plain()).unwrap();
    let c = counts(&d);
    assert_eq!((c.removed, c.added, c.moved), (2, 2, 0));
}

#[test]
fn a_split_board_is_two_raw_parts_and_one_joined() {
    let a = vec![board(0.0)];
    let half = HALF_BOARD.x / 2.0;
    let b = vec![
        block(EL, at(-half, 0.0, 0.0), HALF_BOARD, RowAngles::default(), CONCRETE),
        block(EL, at(half, 0.0, 0.0), HALF_BOARD, RowAngles::default(), CONCRETE),
    ];
    let raw = diff(&a, &b, &plain()).unwrap();
    let c = counts(&raw);
    assert_eq!((c.removed, c.added), (1, 2));
    let joined = diff(&a, &b, &Options { join: true, ..plain() }).unwrap();
    let e = &joined.elements[0];
    assert_eq!(e.parts, [1, 2]);
    assert_eq!(e.joined_parts, Some([1, 1]));
    assert_eq!(counts(&joined).total(), 0);
    let r = raw_counts(&joined);
    assert_eq!((r.removed, r.added), (1, 2));
    let text = joined.text();
    assert!(
        text.contains(
            "added 0 removed 0 moved 0 turned 0 reflagged 0; raw added 2 removed 1 moved 0 turned 0 reflagged 0"
        ),
        "{text}"
    );
    assert!(text.contains("TOTAL parts A 1 B 2 (joined A 1 B 1)"), "{text}");
}

#[test]
fn the_join_follows_the_python_rule() {
    // seoul_rows_compact.py: faces at most JOIN_GAP (0.01) apart, aligned within the quantum (0.001), the same finish.
    let piece = |x: f64, y: f64, finish: &str| block(EL, at(x, y, 0.0), HALF_BOARD, RowAngles::default(), finish);
    let w = HALF_BOARD.x;
    let near_gap = 0.005;
    let far_gap = 0.02;
    let off_line = 0.002;
    let row = vec![
        piece(0.0, 0.0, CONCRETE),
        piece(w + near_gap, 0.0, CONCRETE),
        piece(2.0 * w + 2.0 * near_gap, 0.0, CONCRETE),
        piece(0.0, APART, CONCRETE),
        piece(w + far_gap, APART, CONCRETE),
        piece(0.0, 2.0 * APART, CONCRETE),
        piece(w, 2.0 * APART, STEEL),
        piece(0.0, 3.0 * APART, CONCRETE),
        piece(w, 3.0 * APART + off_line, CONCRETE),
    ];
    let d = diff(&row, &row, &Options { join: true, ..plain() }).unwrap();
    // The first three join into one; every other pair stays two.
    assert_eq!(d.elements[0].joined_parts, Some([7, 7]));
}

#[test]
fn a_shifted_grid_reports_every_part_moved_by_the_shift() {
    let spacing = 0.4;
    let shift = Vec3::new(0.6, 0.8, 0.0);
    let small = Vec3::new(0.3, 0.3, 0.3);
    let side = 5;
    let mut a = Vec::new();
    for i in 0..side {
        for j in 0..side {
            let c = at(f64::from(i) * spacing, f64::from(j) * spacing, 0.0);
            a.push(block(EL, c, small, RowAngles::default(), CONCRETE));
        }
    }
    let b: Vec<Part> = a
        .iter()
        .map(|p| block(EL, p.centre() + shift, small, RowAngles::default(), CONCRETE))
        .collect();
    let d = diff(&a, &b, &plain()).unwrap();
    let changes = d.elements[0].changes();
    assert_eq!(Counts::of(changes).moved, a.len(), "{}", d.text());
    for c in changes {
        assert!((c.distance - shift.length()).abs() < SLACK);
        assert_eq!(c.a.as_ref().unwrap().index, c.b.as_ref().unwrap().index);
    }
}

#[test]
fn regions_take_their_changes_out_of_the_main_list() {
    let (a, mut b) = plans();
    let mut lone_a = board(0.0);
    lone_a.element = OTHER.into();
    let mut a = a;
    a.push(lone_a);
    b.push({
        let mut p = board(BIG_MOVE);
        p.element = OTHER.into();
        p
    });
    let by_box = Aabb3::new(at(3.0 * APART - 1.0, -1.0, -1.0), at(3.0 * APART + 1.0, 1.0, 1.0)).unwrap();
    let options = Options {
        regions: vec![
            RegionGroup {
                name: "former ACCEPT regions".into(),
                elements: BTreeSet::from([OTHER.to_owned()]),
                boxes: Vec::new(),
            },
            RegionGroup {
                name: "boxed".into(),
                elements: BTreeSet::new(),
                boxes: vec![by_box],
            },
        ],
        ..plain()
    };
    let d = diff(&a, &b, &options).unwrap();
    let text = d.text();
    let main = text.split("REGION GROUPS").next().unwrap();
    assert!(!main.contains(OTHER), "{text}");
    assert!(
        text.contains("MAIN LIST (outside every region group): 1 elements changed"),
        "{text}"
    );
    assert!(
        text.contains(
            "REGION GROUP former ACCEPT regions: added 0 removed 0 moved 1 turned 0 reflagged 0 in 1 elements"
        ),
        "{text}"
    );
    // The part moved out of the box (centre 3 * APART to 3 * APART + 0.2) is the boxed group's.
    assert!(
        text.contains("REGION GROUP boxed: added 0 removed 0 moved 1 turned 0 reflagged 0 in 1 elements"),
        "{text}"
    );
    assert!(
        text.contains(&format!(
            "ELEMENT {EL}: parts A 5 B 5; added 1 removed 1 moved 0 turned 1 reflagged 0"
        )),
        "{text}"
    );
}

#[test]
fn cases_list_their_changes_with_a_verdict() {
    let (a, b) = plans();
    let around = |x: f64| Aabb3::new(at(x - 0.5, -0.5, -0.5), at(x + 0.5, 0.5, 0.5)).unwrap();
    let options = Options {
        cases: vec![
            Case {
                name: "removed board".into(),
                description: "the board at 20 goes".into(),
                aabb: around(APART),
            },
            Case {
                name: "kept board".into(),
                description: "the board at 0 stays".into(),
                aabb: around(0.0),
            },
        ],
        ..plain()
    };
    let text = diff(&a, &b, &options).unwrap().text();
    assert!(
        text.contains("VERDICT removed board: CHANGED (added 0 removed 1 moved 0 turned 0 reflagged 0)"),
        "{text}"
    );
    assert!(text.contains("VERDICT kept board: UNCHANGED"), "{text}");
    assert!(
        text.contains(&format!("  {EL} removed block {CONCRETE} A #1 (20.000, 0.000, 0.000)")),
        "{text}"
    );
}

#[test]
fn the_report_and_csv_are_deterministic() {
    let (a, mut b) = plans();
    b[0].element = "with,comma \"quoted\"".into();
    let options = Options { join: true, ..plain() };
    let one = diff(&a, &b, &options).unwrap();
    let two = diff(&a, &b, &options).unwrap();
    assert_eq!(one.text(), two.text());
    assert_eq!(one.csv(), two.csv());
    let csv = one.csv();
    let lines: Vec<&str> = csv.lines().collect();
    assert_eq!(lines[0], plandiff::csv::CSV_HEADER);
    assert_eq!(lines.len(), 1 + counts(&one).total());
    assert!(csv.contains("joined,added,\"with,comma \"\"quoted\"\"\","), "{csv}");
    let columns = plandiff::csv::CSV_HEADER.split(',').count();
    assert!(
        lines
            .iter()
            .filter(|l| !l.contains('"'))
            .all(|l| l.split(',').count() == columns)
    );
}

#[test]
fn errors_name_what_is_wrong() {
    let flat = block(
        EL,
        at(0.0, 0.0, 0.0),
        Vec3::new(1.0, 0.0, 1.0),
        RowAngles::default(),
        CONCRETE,
    );
    match diff(&[board(0.0)], &[board(0.0), flat], &plain()) {
        Err(PlanDiffError::Part { side, index, .. }) => assert_eq!((side, index), (Side::B, 1)),
        other => panic!("{other:?}"),
    }
    let case = || Case {
        name: "twice".into(),
        description: String::new(),
        aabb: Aabb3::new(Vec3::ZERO, Vec3::ZERO).unwrap(),
    };
    let options = Options {
        cases: vec![case(), case()],
        ..plain()
    };
    assert!(matches!(
        diff(&[], &[], &options),
        Err(PlanDiffError::DuplicateName { what: "case", .. })
    ));
}

#[test]
fn crossing_members_keep_their_own_partners_when_nudged() {
    // Two like members crossing at one centre (a brace): nudged under MOVE_TOL, each matches its own orientation's.
    let nudge = 0.02;
    let a = vec![
        block(EL, at(0.0, 0.0, 0.0), BOARD, yawed(QUARTER / 2.0), CONCRETE),
        block(EL, at(0.0, 0.0, 0.0), BOARD, yawed(-QUARTER / 2.0), CONCRETE),
    ];
    let b = vec![
        block(EL, at(nudge, 0.0, 0.0), BOARD, yawed(-QUARTER / 2.0), CONCRETE),
        block(EL, at(0.0, nudge / 2.0, 0.0), BOARD, yawed(QUARTER / 2.0), CONCRETE),
    ];
    let d = diff(&a, &b, &plain()).unwrap();
    assert_eq!(counts(&d).total(), 0, "{}", d.text());
}

fn flagged(x: f64, flags: &str) -> Part {
    Part::from_row(
        EL,
        Shape::Block,
        at(x, 0.0, 0.0),
        BOARD,
        RowAngles::default(),
        CONCRETE,
        flags,
    )
}

#[test]
fn a_flag_difference_alone_is_a_reflagged_change() {
    let d = diff(&[flagged(0.0, "ds")], &[flagged(0.0, "s")], &plain()).unwrap();
    let c = counts(&d);
    assert_eq!((c.added, c.removed, c.moved, c.turned, c.reflagged), (0, 0, 0, 0, 1));
    let ch = &d.elements[0].changes()[0];
    assert_eq!(ch.kind, ChangeKind::Reflagged);
    assert_eq!(ch.flags, Some(["ds".to_owned(), "s".to_owned()]));
    assert!(d.text().contains("reflagged 1"), "{}", d.text());
    assert!(d.text().contains("flags \"ds\" -> \"s\""), "{}", d.text());
    let same = diff(&[flagged(0.0, "s")], &[flagged(0.0, "s")], &plain()).unwrap();
    assert_eq!(counts(&same).total(), 0);
}

#[test]
fn a_moved_and_reflagged_part_counts_under_both() {
    let d = diff(&[flagged(0.0, "")], &[flagged(0.5, "s")], &plain()).unwrap();
    let c = counts(&d);
    assert_eq!((c.added, c.removed, c.moved, c.reflagged), (0, 0, 1, 1));
    assert_eq!(c.total(), 2);
}

#[test]
fn the_csv_row_carries_both_flags() {
    let d = diff(&[flagged(0.0, "ds")], &[flagged(0.0, "")], &plain()).unwrap();
    let csv = d.csv();
    assert!(csv.lines().next().unwrap().ends_with(",flags_a,flags_b"));
    let row = csv.lines().nth(1).unwrap();
    assert!(row.starts_with("raw,reflagged,"), "{row}");
    assert!(row.ends_with(",ds,"), "{row}");
}
