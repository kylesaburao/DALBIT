//! The face query on hand-built specs: the rhythm's edges, the union's ownership rules, the bands' and the collars'
//! eaves, and the stone the roof reads.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_core::facts::form::Block;
use seoul_core::facts::stone::{ProudKind, Zone};
use seoul_towerkit::eave::EaveOutline;
use seoul_towerkit::eaves::{band_eave, eave_at};
use seoul_towerkit::form::blocks_at;
use seoul_towerkit::rhythm::{kept_piers, slots, span_at};
use seoul_towerkit::{EdgeKind, FaceSection, edge_stone_at, face_section, nearest_loop, pushed, stone_at};
use support::{fixed, kit, near, prism, rect, shape, spec, v};

fn square_block() -> Block {
    prism(rect(0.0, 0.0, 100.0, 100.0), 0.0, 100.0)
}

fn count(section: &FaceSection, kind: EdgeKind) -> usize {
    section.edges.iter().filter(|e| e.kind == kind).count()
}

#[test]
fn the_rhythm_centres_its_slots_and_keeps_every_other_pier_in_a_zone() {
    let k = kit();
    assert_eq!(slots(&k, 40.0), vec![(12.0, 16.0), (24.0, 28.0)]);
    assert!(slots(&k, 19.0).is_empty());
    assert_eq!(
        kept_piers(8, 2).unwrap(),
        vec![true, false, true, false, false, true, false, true]
    );
    assert!(kept_piers(3, 0).is_err());
}

#[test]
fn a_plain_block_reads_its_corners_and_its_slots_as_recess_edges() {
    let s = spec(vec![square_block()], vec![], vec![], vec![]);
    let section = face_section(&s, 50.0).unwrap();
    assert_eq!(section.outlines, vec![rect(0.0, 0.0, 100.0, 100.0)]);
    // 100 long: 7 slots, end piers 12: per face 8 pier stretches and 7 slots.
    assert_eq!(section.edges.len(), 60);
    assert_eq!(count(&section, EdgeKind::Recess), 28);
    let first = section.edges[1];
    assert_eq!(
        (first.a, first.b, first.kind, first.depth),
        (v(12.0, 0.0), v(16.0, 0.0), EdgeKind::Recess, 3.0)
    );
    assert_eq!(first.normal, v(0.0, -1.0));
}

#[test]
fn a_zone_joins_the_slots_between_its_dropped_piers() {
    let zone = Zone {
        z0: 0.0,
        z1: 100.0,
        keep_every: 2,
    };
    let s = spec(vec![square_block()], vec![], vec![], vec![zone]);
    let section = face_section(&s, 50.0).unwrap();
    assert_eq!(section.edges.len(), 28);
    // Along the face at s / length: the float noise of the Python's own interpolation.
    let openings: Vec<(f64, f64)> = section.edges[..7]
        .iter()
        .filter(|e| e.kind == EdgeKind::Recess && e.a.y == 0.0 && e.b.y == 0.0)
        .map(|e| (e.a.x, e.b.x))
        .collect();
    let want = [(12.0, 28.0), (36.0, 64.0), (72.0, 88.0)];
    assert_eq!(openings.len(), want.len());
    for (got, want) in openings.iter().zip(want) {
        assert!(near(got.0, want.0) && near(got.1, want.1), "{got:?} against {want:?}");
    }
}

#[test]
fn a_frustum_counts_its_slots_at_its_narrow_end_and_centres_them() {
    let block = Block {
        bottom: shape(rect(0.0, 0.0, 100.0, 100.0)),
        top: shape(rect(10.0, 10.0, 90.0, 90.0)),
        z0: 0.0,
        z1: 100.0,
    };
    let s = spec(vec![block], vec![], vec![], vec![]);
    let section = face_section(&s, 50.0).unwrap();
    // 90 long at z 50; 80 at the narrow end: 6 slots, end pier 8, shifted 5.
    assert_eq!(count(&section, EdgeKind::Recess), 24);
    let first = section.edges[1];
    assert!(near(first.a.x, 5.0 + 13.0) && near(first.b.x, 5.0 + 17.0));
}

#[test]
fn a_band_splits_the_span_and_its_eave_rings_the_block() {
    let k = kit();
    let s = spec(vec![square_block()], vec![50.0], vec![], vec![]);
    assert_eq!(span_at(&s, 0, 45.0).unwrap(), (40.0, 50.0));
    assert_eq!(span_at(&s, 0, 52.0).unwrap(), (50.0, 100.0));
    assert_eq!(span_at(&s, 0, 10.0).unwrap(), (0.0, 40.0));
    assert!(span_at(&s, 0, 101.0).is_err());
    // Below its level top the eave's ring is the section.
    let ring = band_eave(&k, EaveOutline::Plain(&rect(0.0, 0.0, 100.0, 100.0)), 50.0).unwrap();
    let section = face_section(&s, 45.0).unwrap();
    assert_eq!(section.outlines, eave_at(&ring, 45.0).unwrap());
    assert_eq!(count(&section, EdgeKind::Band), section.edges.len());
    // Over it, the lifted corners join the block (their wall line is the block's face): one loop.
    let section = face_section(&s, 52.0).unwrap();
    assert_eq!(section.outlines.len(), 1);
    assert!(section.outlines[0].contains(&v(-3.0, -3.0)));
    assert!(!section.outlines[0].contains(&v(0.0, 0.0)));
    assert!(count(&section, EdgeKind::Band) > 0 && count(&section, EdgeKind::Recess) > 0);
    // Past its lift, the block alone.
    let section = face_section(&s, 55.0).unwrap();
    assert_eq!(
        (
            section.outlines.len(),
            section.edges.len(),
            count(&section, EdgeKind::Band)
        ),
        (1, 60, 0)
    );
}

#[test]
fn a_proud_solid_unions_into_the_stone_with_its_kind() {
    let fin = fixed(ProudKind::Fin, 0.0, 100.0, vec![rect(90.0, 40.0, 110.0, 60.0)]);
    let s = spec(vec![square_block()], vec![], vec![fin], vec![]);
    let section = face_section(&s, 50.0).unwrap();
    assert_eq!(
        section.outlines,
        vec![vec![
            v(0.0, 0.0),
            v(100.0, 0.0),
            v(100.0, 40.0),
            v(110.0, 40.0),
            v(110.0, 60.0),
            v(100.0, 60.0),
            v(100.0, 100.0),
            v(0.0, 100.0)
        ]]
    );
    assert_eq!(count(&section, EdgeKind::Fin), 3);
    // Above the solid's z1 it is gone.
    let s2 = spec(
        vec![square_block()],
        vec![],
        vec![fixed(ProudKind::Fin, 0.0, 50.0, vec![rect(90.0, 40.0, 110.0, 60.0)])],
        vec![],
    );
    assert_eq!(
        face_section(&s2, 50.0).unwrap().outlines,
        vec![rect(0.0, 0.0, 100.0, 100.0)]
    );
}

#[test]
fn a_shared_line_is_dropped_back_to_back_and_kept_once_by_the_lowest_owner() {
    // Back to back (opposite directions): both drop, the union runs across.
    let under = fixed(ProudKind::Band, 0.0, 100.0, vec![rect(0.0, -10.0, 100.0, 0.0)]);
    let s = spec(vec![square_block()], vec![], vec![under], vec![]);
    let section = face_section(&s, 50.0).unwrap();
    assert_eq!(section.outlines.len(), 1);
    let mut got = section.outlines[0].clone();
    got.sort_by(|a, b| a.x.total_cmp(&b.x).then(a.y.total_cmp(&b.y)));
    assert_eq!(
        got,
        vec![v(0.0, -10.0), v(0.0, 100.0), v(100.0, -10.0), v(100.0, 100.0)]
    );
    // The same direction: the block (owner 0) keeps the line, the band inside it adds nothing.
    let inside = fixed(ProudKind::Band, 0.0, 100.0, vec![rect(0.0, 0.0, 100.0, 10.0)]);
    let s = spec(vec![square_block()], vec![], vec![inside], vec![]);
    let section = face_section(&s, 50.0).unwrap();
    assert_eq!((section.edges.len(), count(&section, EdgeKind::Band)), (60, 0));
}

#[test]
fn the_collar_is_fixed_in_z_and_its_lifted_eave_corners_stand_apart() {
    let collar = fixed(ProudKind::Collar, 0.0, 30.0, vec![rect(-10.0, -10.0, 110.0, 110.0)]);
    let s = spec(vec![square_block()], vec![], vec![collar], vec![]);
    let low = face_section(&s, 5.0).unwrap();
    assert_eq!(low.outlines, vec![rect(-10.0, -10.0, 110.0, 110.0)]);
    assert_eq!(count(&low, EdgeKind::Collar), 4);
    assert_eq!(low, face_section(&s, 15.0).unwrap());
    // Under its level top the eave rings the collar.
    let mid = face_section(&s, 25.0).unwrap();
    assert_eq!(mid.outlines.len(), 1);
    assert_eq!(mid.outlines[0].len(), 20);
    assert_eq!(count(&mid, EdgeKind::Collar), mid.edges.len());
    // Over it the collar has ended: its lifted corners stand apart from the block.
    let high = face_section(&s, 32.0).unwrap();
    assert_eq!(high.outlines.len(), 5);
    let block = nearest_loop(&high.outlines, v(50.0, 50.0)).unwrap();
    assert_eq!(high.outlines[block], rect(0.0, 0.0, 100.0, 100.0));
    assert_eq!(stone_at(&s, v(50.0, 50.0), 32.0).unwrap(), rect(0.0, 0.0, 100.0, 100.0));
    let corner = stone_at(&s, v(1000.0, 1000.0), 32.0).unwrap();
    assert!(corner.contains(&v(113.0, 113.0)));
    // Past the lift, the block alone.
    assert_eq!(
        face_section(&s, 35.0).unwrap().outlines,
        vec![rect(0.0, 0.0, 100.0, 100.0)]
    );
}

#[test]
fn a_collar_of_several_outlines_rings_their_union_and_its_lifted_tip_parts_with_height() {
    // The collar round the block and a wrap standing off its +y side (NEEDLE's collar round its fins): its eave rings
    // their union, 8 corners, two of them reflex (60, 110) and (40, 110).
    let collar = fixed(
        ProudKind::Collar,
        0.0,
        30.0,
        vec![rect(-10.0, -10.0, 110.0, 110.0), rect(40.0, 100.0, 60.0, 140.0)],
    );
    let s = spec(vec![square_block()], vec![], vec![collar], vec![]);
    let mid = face_section(&s, 25.0).unwrap();
    assert_eq!(mid.outlines.len(), 1);
    assert_eq!(count(&mid, EdgeKind::Collar), mid.edges.len());
    // The wrap's two tip corners (63, 143) and (37, 143): the 20-long tip side eases over half of it each way, so at
    // 31 every tip segment stands over the top line and the two corners are one loop; at 32 its middle has dropped.
    let (left, right) = (v(37.0, 143.0), v(63.0, 143.0));
    let joined = face_section(&s, 31.0).unwrap();
    assert_eq!(joined.outlines.len(), 6);
    assert!(joined.outlines.iter().any(|o| o.contains(&left) && o.contains(&right)));
    let parted = face_section(&s, 32.0).unwrap();
    assert_eq!(parted.outlines.len(), 7);
    assert!(!parted.outlines.iter().any(|o| o.contains(&left) && o.contains(&right)));
    assert!(parted.outlines.iter().any(|o| o.contains(&left)) && parted.outlines.iter().any(|o| o.contains(&right)));
}

#[test]
fn stone_at_takes_the_loop_nearest_the_root_and_edge_stone_drops_the_fins() {
    let legs = spec(
        vec![
            prism(rect(0.0, 0.0, 40.0, 40.0), 0.0, 100.0),
            prism(rect(60.0, 0.0, 100.0, 40.0), 0.0, 100.0),
        ],
        vec![],
        vec![],
        vec![],
    );
    assert_eq!(face_section(&legs, 50.0).unwrap().outlines.len(), 2);
    assert_eq!(
        stone_at(&legs, v(-100.0, 20.0), 50.0).unwrap(),
        rect(0.0, 0.0, 40.0, 40.0)
    );
    assert_eq!(
        stone_at(&legs, v(200.0, 20.0), 50.0).unwrap(),
        rect(60.0, 0.0, 100.0, 40.0)
    );
    let fin = fixed(ProudKind::Fin, 0.0, 100.0, vec![rect(90.0, 40.0, 110.0, 60.0)]);
    let s = spec(vec![square_block()], vec![], vec![fin], vec![]);
    let root = v(200.0, 50.0);
    assert_eq!(stone_at(&s, root, 50.0).unwrap().len(), 8);
    assert_eq!(edge_stone_at(&s, root, 50.0).unwrap(), rect(0.0, 0.0, 100.0, 100.0));
}

#[test]
fn the_form_covers_its_top_and_refuses_heights_outside() {
    let s = spec(
        vec![
            prism(rect(0.0, 0.0, 100.0, 100.0), 0.0, 50.0),
            prism(rect(10.0, 10.0, 90.0, 90.0), 50.0, 100.0),
        ],
        vec![],
        vec![],
        vec![],
    );
    assert_eq!(blocks_at(&s.form, 50.0), vec![1]);
    assert_eq!(blocks_at(&s.form, 100.0), vec![1]);
    assert!(blocks_at(&s.form, 100.5).is_empty());
    assert!(face_section(&s, -1.0).is_err());
    assert!(face_section(&s, 100.5).is_err());
    assert_eq!(
        face_section(&s, 100.0).unwrap().outlines,
        vec![rect(10.0, 10.0, 90.0, 90.0)]
    );
}

#[test]
fn pushed_mitres_each_corner_and_refuses_a_fold() {
    let out = pushed(&rect(0.0, 0.0, 10.0, 10.0), 1.0).unwrap();
    assert_eq!(out, rect(-1.0, -1.0, 11.0, 11.0));
    assert!(pushed(&[v(0.0, 0.0), v(10.0, 0.0), v(5.0, 0.0)], 1.0).is_err());
}
