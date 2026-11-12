//! `seoul_roof_edge_slides_test.py`'s cases on made-up beams: positions along a bent axis, the radials' crossings, the
//! shoes' stretches, a housing slid clear and housings placed and centred.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::{Vec2, Vec3};
use seoul_roofshell::slides::{Shoes, centred, crossings, marks, place, shoe_spans, slide, windows};

const TOL: f64 = 1e-9;

fn axis() -> Vec<Vec3> {
    vec![
        Vec3::new(10.0, -5.0, 0.0),
        Vec3::new(10.0, 5.0, 0.0),
        Vec3::new(5.0, 10.0, 0.0),
    ]
}

#[test]
fn marks_and_crossings() {
    let at = marks(&axis());
    assert!((at[1] - 10.0).abs() < TOL && (at[2] - 10.0 - 5.0_f64.hypot(5.0)).abs() < TOL);
    let along = seoul_roofshell::slides::along(&axis(), &at, 0, Vec3::new(12.0, 1.0, 3.0)).unwrap();
    assert!((along - 6.0).abs() < TOL);
    let got = crossings(Vec2::ZERO, &axis(), &at, &[0.0, 90.0, 45.0, 180.0]);
    let want = [5.0, 10.0 + 5.0_f64.hypot(5.0) / 2.0];
    assert_eq!(got.len(), 2);
    assert!(got.iter().zip(want).all(|(g, w)| (g - w).abs() < TOL), "{got:?}");
}

#[test]
fn spans() {
    let shoes = Shoes {
        angles: Vec::new(),
        reach: 1.0,
        end_reach: 2.0,
    };
    assert_eq!(
        shoe_spans(&[30.0, 10.0, 20.0], &shoes, 0.5),
        vec![(7.5, 12.5), (18.5, 21.5), (27.5, 32.5)]
    );
    assert_eq!(
        shoe_spans(&[10.0, 12.0, 20.0], &shoes, 0.5),
        vec![(7.5, 13.5), (17.5, 22.5)]
    );
    assert_eq!(shoe_spans(&[10.0], &shoes, 0.5), vec![(7.5, 12.5)]);
    assert!(shoe_spans(&[], &shoes, 0.5).is_empty());
}

#[test]
fn slides() {
    assert_eq!(slide(5.0, 0.5, &[(0.0, 10.0)], &[(20.0, 22.0)]), Some(5.0));
    assert_eq!(slide(5.0, 0.5, &[(0.0, 10.0)], &[(4.0, 7.0)]), Some(3.5));
    assert_eq!(slide(6.0, 0.5, &[(0.0, 10.0)], &[(4.0, 7.0)]), Some(7.5));
    assert_eq!(
        slide(5.0, 0.5, &[(0.0, 10.0), (11.0, 20.0)], &[(0.0, 10.0)]),
        Some(11.5)
    );
    assert_eq!(slide(5.0, 0.5, &[(0.0, 10.0)], &[(-1.0, 11.0)]), None);
    assert_eq!(slide(5.0, 0.5, &[(0.0, 0.8)], &[]), None);
}

#[test]
fn places() {
    let spans = [(1, (0.0, 10.0)), (2, (11.0, 20.0))];
    assert_eq!(
        place(&[1, 2], &spans, &[], 0.5, 0.1).unwrap(),
        vec![Some((1, 0.0)), Some((2, 0.0))]
    );
    assert_eq!(
        place(&[1], &spans, &[(4.0, 7.0)], 0.5, 0.1).unwrap(),
        vec![Some((1, -1.5))]
    );
    assert_eq!(
        place(&[1], &spans, &[(0.0, 10.0)], 0.5, 0.1).unwrap(),
        vec![Some((2, -4.0))]
    );
    let got = place(&[1, 2], &[(1, (0.0, 10.0)), (2, (0.0, 10.0))], &[], 0.5, 0.1).unwrap();
    assert_eq!(got[0], Some((1, 0.0)));
    assert!(got[1].unwrap().1.abs() >= 1.1 - TOL);
    assert_eq!(
        place(&[1], &[(1, (0.0, 1.0))], &[], 0.5, 0.1).unwrap(),
        vec![Some((1, 0.0))]
    );
    assert_eq!(
        place(&[1], &[(1, (0.0, 1.0))], &[(0.0, 1.0)], 0.5, 0.1).unwrap(),
        vec![None]
    );
}

#[test]
fn windows_centred() {
    let gaps = [(-2.0, 3.0), (9.0, 12.0), (30.0, 40.0)];
    assert_eq!(windows(0.0, 35.0, &gaps), vec![(3.0, 9.0), (12.0, 30.0)]);
    assert_eq!(windows(0.0, 10.0, &[]), vec![(0.0, 10.0)]);
    let spans = [(1, (0.0, 7.5)), (2, (8.0, 20.0)), (3, (20.5, 35.0))];
    let got = centred(&windows(0.0, 35.0, &gaps), &spans, &gaps, 0.5).unwrap();
    assert_eq!(got, vec![Some((1, 2.25)), Some((3, -6.75))]);
    assert_eq!(
        centred(&[(3.0, 12.0)], &spans, &[], 0.5).unwrap(),
        vec![Some((1, 3.25))]
    );
    assert_eq!(centred(&[(7.6, 7.9)], &spans, &[], 0.5).unwrap(), vec![None]);
}
