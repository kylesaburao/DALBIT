//! The eave law and the eave as the face query reads it: a closed ring under the level top, the lifted corners alone
//! above it, nothing past the lift.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_core::facts::form::{FaceKind, Shape};
use seoul_towerkit::band_law;
use seoul_towerkit::eave::{EaveOutline, eave_ease, eave_ring};
use seoul_towerkit::eave_split::split;
use seoul_towerkit::eaves::eave_at;
use support::{area2, kit, near, rect, v};

#[test]
fn the_ease_is_one_at_the_vertex_and_zero_past_the_run() {
    assert_eq!(eave_ease(0.0, 20.0), 1.0);
    assert_eq!(eave_ease(20.0, 20.0), 0.0);
    assert_eq!(eave_ease(25.0, 20.0), 0.0);
    assert!(near(eave_ease(10.0, 20.0), 1.0 - std::f64::consts::FRAC_PI_4.cos()));
}

#[test]
fn a_square_rings_five_segments_a_side_from_its_lifted_corners() {
    let law = band_law(&kit());
    let square = rect(0.0, 0.0, 100.0, 100.0);
    let ring = eave_ring(EaveOutline::Plain(&square), 0.0, &law).unwrap();
    assert_eq!(ring.len(), 20);
    // The corner: proj + tip out on the mitre, lifted, h tall above its lift.
    let s = &ring[0];
    assert_eq!(s.inner[0], v(0.0, 0.0));
    assert_eq!(s.bottom[0].plan(), v(-3.0, -3.0));
    assert_eq!((s.bottom[0].z, s.top[0].z, s.bottom_inner[0].z), (5.0, 15.0, 0.0));
    // A level run's segment.
    let level = ring.iter().filter(|s| s.level).count();
    assert_eq!(level, 4);
    // Consecutive segments share their ends exactly.
    for k in 0..ring.len() {
        let (a, b) = (&ring[k], &ring[(k + 1) % ring.len()]);
        assert_eq!(a.inner[1], b.inner[0]);
        assert_eq!(a.top[1], b.top[0]);
        assert_eq!(a.mitre[1], b.mitre[0]);
    }
}

#[test]
fn the_eave_is_a_ring_below_its_level_top_and_corners_above() {
    let law = band_law(&kit());
    let square = rect(0.0, 0.0, 100.0, 100.0);
    let ring = eave_ring(EaveOutline::Plain(&square), 0.0, &law).unwrap();
    let whole = eave_at(&ring, 5.0).unwrap();
    assert_eq!(whole.len(), 1);
    assert_eq!(whole[0].len(), 20);
    assert_eq!(whole[0][0], v(-3.0, -3.0));
    // Over the level top (10) only the four lifted corners show, each a polygon back to the wall line.
    let corners = eave_at(&ring, 12.0).unwrap();
    assert_eq!(corners.len(), 4);
    for c in &corners {
        assert_eq!(c.len(), 6);
        assert!(area2(c) > 0.0);
    }
    // At the corners' tops and under the soffit's wall line: nothing.
    assert!(eave_at(&ring, 15.0).unwrap().is_empty());
    assert!(eave_at(&ring, -1.0).unwrap().is_empty());
}

#[test]
fn a_reflex_vertex_stands_level_on_its_plain_mitre() {
    let law = band_law(&kit());
    let ell = vec![
        v(0.0, 0.0),
        v(100.0, 0.0),
        v(100.0, 50.0),
        v(50.0, 50.0),
        v(50.0, 100.0),
        v(0.0, 100.0),
    ];
    let ring = eave_ring(EaveOutline::Plain(&ell), 0.0, &law).unwrap();
    let at = ring.iter().find(|s| s.inner[0] == v(50.0, 50.0)).unwrap();
    assert_eq!(at.bottom[0].plan(), v(52.0, 52.0));
    assert_eq!(at.lift[0], 0.0);
    // Side 2 runs from a corner to the reflex vertex: two curve segments, then one level to the vertex.
    assert_eq!(ring.iter().filter(|s| s.side == 2).count(), 3);
}

#[test]
fn a_chamfer_face_is_one_lifted_segment() {
    let law = band_law(&kit());
    let pts = vec![
        v(-30.0, -50.0),
        v(30.0, -50.0),
        v(50.0, -30.0),
        v(50.0, 30.0),
        v(30.0, 50.0),
        v(-30.0, 50.0),
        v(-50.0, 30.0),
        v(-50.0, -30.0),
    ];
    let kinds = [FaceKind::Main, FaceKind::Chamfer].repeat(4);
    let shape = Shape { points: pts, kinds };
    let ring = eave_ring(EaveOutline::Shape(&shape), 0.0, &law).unwrap();
    assert_eq!(ring.len(), 24);
    let chamfer: Vec<_> = ring.iter().filter(|s| s.side == 1).collect();
    assert_eq!(chamfer.len(), 1);
    assert_eq!(chamfer[0].lift, [5.0, 5.0]);
    assert_eq!(chamfer[0].proj, [3.0, 3.0]);
}

#[test]
fn the_law_refuses_a_clockwise_outline_and_a_straight_vertex() {
    let law = band_law(&kit());
    let mut cw = rect(0.0, 0.0, 10.0, 10.0);
    cw.reverse();
    assert!(eave_ring(EaveOutline::Plain(&cw), 0.0, &law).is_err());
    let straight = vec![v(0.0, 0.0), v(5.0, 0.0), v(10.0, 0.0), v(10.0, 10.0), v(0.0, 10.0)];
    assert!(eave_ring(EaveOutline::Plain(&straight), 0.0, &law).is_err());
}

#[test]
fn a_split_shares_its_cut_and_mitres_it_straight() {
    let law = band_law(&kit());
    let square = rect(0.0, 0.0, 100.0, 100.0);
    let ring = eave_ring(EaveOutline::Plain(&square), 0.0, &law).unwrap();
    let (a, b) = split(&ring[0], 0.25).unwrap();
    assert_eq!(a.inner[1], b.inner[0]);
    assert_eq!(a.bottom[1], b.bottom[0]);
    assert_eq!(a.mitre[1], ring[0].normal);
    assert_eq!(a.mitre[0], ring[0].mitre[0]);
    assert!(split(&ring[0], 1.0).is_err());
}
