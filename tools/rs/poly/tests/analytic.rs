//! Analytic cases for the polygon basics, point tests, convex operations, triangulation, convex parts, offsets and
//! the convex difference, with the fixtures and expected outcomes of `studio/context/tests/seoul_landscape_geom_test.py`
//! where it tests the same function.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec2;
use poly::PolyError;
use poly::convex::{
    clip_convex, clip_half, convex_ccw, convex_hull, edges, inside_convex, is_convex, overlap, plan_distance,
};
use poly::difference::{subtract_all, subtract_convex};
use poly::eps::{COLLINEAR_EPS, CONVEX_EPS, MITRE_LIMIT};
use poly::locate::{dist_poly_poly, in_poly, point_in_polygon, polygon_distance, polys_meet, segments_meet};
use poly::offset::{offset_chain, offset_convex, offset_simple};
use poly::polygon::{Orientation, area, ccw, centroid, orientation, rect_corners, regular_polygon, signed_area};
use poly::simple::{drop_collinear, is_simple};
use poly::triangulate::{convex_parts, merged, triangulate};

const EPS: f64 = 1e-9;
const LOOSE: f64 = 1e-6;

fn v(x: f64, y: f64) -> Vec2 {
    Vec2::new(x, y)
}

fn pts(list: &[(f64, f64)]) -> Vec<Vec2> {
    list.iter().map(|&(x, y)| v(x, y)).collect()
}

fn sq() -> Vec<Vec2> {
    pts(&[(0.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)])
}

fn square(x0: f64, y0: f64, s: f64) -> Vec<Vec2> {
    pts(&[(x0, y0), (x0 + s, y0), (x0 + s, y0 + s), (x0, y0 + s)])
}

/// The square 0..20 less the notch (20, 20), (10, 8), (0, 20): area 400 - 120.
fn notched() -> Vec<Vec2> {
    pts(&[(0.0, 0.0), (20.0, 0.0), (20.0, 20.0), (10.0, 8.0), (0.0, 20.0)])
}

fn near(a: Vec2, b: Vec2, tol: f64) -> bool {
    (a - b).length() <= tol
}

fn same_set(a: &[Vec2], b: &[Vec2]) -> bool {
    a.len() == b.len() && a.iter().all(|p| b.iter().any(|q| near(*p, *q, EPS)))
}

#[test]
fn areas_winding_and_centroids() {
    assert!((signed_area(&sq()) - 100.0).abs() < EPS);
    let cw: Vec<Vec2> = sq().into_iter().rev().collect();
    assert!((signed_area(&cw) + 100.0).abs() < EPS);
    assert_eq!(orientation(&cw), Orientation::Cw);
    assert_eq!(
        orientation(&pts(&[(0.0, 0.0), (1.0, 1.0), (2.0, 2.0)])),
        Orientation::Degenerate
    );
    assert_eq!(ccw(&cw), sq());
    assert!((area(&notched()) - 280.0).abs() < EPS);
    let right = pts(&[(0.0, 0.0), (3.0, 0.0), (0.0, 3.0)]);
    assert!(near(centroid(&[&right]).unwrap(), v(1.0, 1.0), EPS));
    // poly_centroid's pair: (400 * (10, 10) + 100 * (35, 5)) / 500
    let small = square(30.0, 0.0, 10.0);
    let big = square(0.0, 0.0, 20.0);
    assert!(near(centroid(&[&big, &small]).unwrap(), v(15.0, 9.0), EPS));
    assert!(matches!(
        centroid(&[&pts(&[(0.0, 0.0), (1.0, 0.0)])]),
        Err(PolyError::ZeroArea { .. })
    ));
    // plan-scale coordinates keep millimetre areas
    let far = square(4000.0, -3000.0, 0.001);
    assert!((area(&far) - 1e-6).abs() < 1e-12);
}

#[test]
fn shape_builders() {
    let hex = regular_polygon(v(1.0, 2.0), 2.0, 6, 0.0).unwrap();
    assert!(near(hex[0], v(3.0, 2.0), EPS) && near(hex[3], v(-1.0, 2.0), EPS));
    assert!(signed_area(&hex) > 0.0);
    assert!(matches!(
        regular_polygon(Vec2::ZERO, 1.0, 2, 0.0),
        Err(PolyError::TooFewPoints { .. })
    ));
    let r = rect_corners(v(5.0, 5.0), 4.0, 2.0, 90.0);
    let want = pts(&[(6.0, 3.0), (6.0, 7.0), (4.0, 7.0), (4.0, 3.0)]);
    assert!(r.iter().zip(&want).all(|(a, b)| near(*a, *b, LOOSE)));
}

#[test]
fn point_tests_and_distances() {
    let n = notched();
    assert!(!in_poly(v(10.0, 12.0), &n), "inside the hull, in the notch");
    assert!(in_poly(v(10.0, 4.0), &n));
    assert!(in_poly(v(20.0, 5.0), &n), "on the boundary counts for in_poly");
    assert!(in_poly(v(10.0, 0.0), &sq()) && !point_in_polygon(&sq(), v(10.0, 5.0)));
    assert!(point_in_polygon(&sq(), v(5.0, 5.0)) && !point_in_polygon(&sq(), v(15.0, 5.0)));
    assert!((polygon_distance(&sq(), v(5.0, 7.0)) + 3.0).abs() < EPS);
    assert!((polygon_distance(&sq(), v(13.0, 14.0)) - 5.0).abs() < EPS);
    assert!(segments_meet(v(0.0, 0.0), v(2.0, 2.0), v(0.0, 2.0), v(2.0, 0.0)));
    assert!(
        segments_meet(v(0.0, 0.0), v(2.0, 0.0), v(2.0, 0.0), v(3.0, 1.0)),
        "touching at an end"
    );
    assert!(!segments_meet(v(0.0, 0.0), v(1.0, 0.0), v(2.0, 0.0), v(3.0, 0.0)));
    assert!(polys_meet(&sq(), &square(10.0, 0.0, 5.0)));
    assert!((dist_poly_poly(&sq(), &square(13.0, 14.0, 5.0)) - 5.0).abs() < EPS);
    assert!((plan_distance(&sq(), &square(13.0, 14.0, 5.0)) - 5.0).abs() < EPS);
    assert!(plan_distance(&sq(), &square(5.0, 5.0, 2.0)) == 0.0);
}

#[test]
fn convex_checks_edges_and_overlap() {
    assert!(is_convex(&sq(), CONVEX_EPS) && !is_convex(&notched(), CONVEX_EPS));
    let cw: Vec<Vec2> = sq().into_iter().rev().collect();
    assert_eq!(convex_ccw(&cw).unwrap(), sq());
    assert!(matches!(convex_ccw(&notched()), Err(PolyError::NotConvex { .. })));
    assert!(matches!(convex_ccw(&sq()[..2]), Err(PolyError::TooFewPoints { .. })));
    assert!(matches!(
        convex_ccw(&[v(0.0, 0.0), v(1.0, 0.0), v(2.0, 0.0)]),
        Err(PolyError::ZeroArea { .. })
    ));
    assert!(matches!(
        convex_ccw(&[v(f64::NAN, 0.0), v(1.0, 0.0), v(2.0, 1.0)]),
        Err(PolyError::NonFinite { .. })
    ));
    let e = edges(&sq());
    assert_eq!(e.len(), 4);
    assert!(near(e[1].normal, v(1.0, 0.0), EPS) && (e[1].offset - 10.0).abs() < EPS);
    // seoul_landscape_geom_test's overlap cases
    assert!(!overlap(&sq(), &square(20.0, 0.0, 10.0), 0.0));
    assert!(overlap(&sq(), &square(5.0, 5.0, 10.0), 0.0));
    assert!(
        !overlap(&sq(), &square(10.0, 0.0, 10.0), 0.0),
        "edge to edge with grow 0"
    );
    assert!(overlap(&sq(), &square(10.0, 0.0, 10.0), 0.5));
    assert!(!overlap(&sq(), &square(12.0, 0.0, 10.0), 2.0) && overlap(&sq(), &square(12.0, 0.0, 10.0), 3.0));
    assert!(overlap(&sq(), &square(9.0, 0.0, 10.0), -0.5) && !overlap(&sq(), &square(9.0, 0.0, 10.0), -1.0));
    let dia = pts(&[(11.5, 9.5), (13.5, 11.5), (11.5, 13.5), (9.5, 11.5)]);
    assert!(!overlap(&sq(), &dia, 0.0) && overlap(&sq(), &dia, 1.0));
    assert!(inside_convex(&sq(), v(5.0, 5.0), 4.9) && !inside_convex(&sq(), v(5.0, 5.0), 5.1));
    assert!(inside_convex(&cw, v(10.5, 5.0), -0.5));
}

#[test]
fn clipping_and_hull() {
    let half = clip_half(&sq(), v(1.0, 0.0), 4.0);
    assert!((area(&half) - 40.0).abs() < EPS);
    assert!(clip_half(&sq(), v(1.0, 0.0), -1.0).is_empty());
    let both = clip_convex(&sq(), &square(5.0, 5.0, 10.0));
    assert!((area(&both) - 25.0).abs() < EPS && signed_area(&both) > 0.0);
    assert!(clip_convex(&sq(), &square(20.0, 0.0, 5.0)).len() < 3);
    // seoul_landscape_geom_test's convex_hull cases
    let mut with_inner = sq();
    with_inner.extend(pts(&[(5.0, 5.0), (5.0, 0.0)]));
    let hull = convex_hull(&with_inner).unwrap();
    assert!(same_set(&hull, &sq()) && signed_area(&hull) > 0.0);
    assert!(same_set(&convex_hull(&notched()).unwrap(), &square(0.0, 0.0, 20.0)));
    let line = convex_hull(&pts(&[(0.0, 0.0), (1.0, 1.0), (2.0, 2.0), (3.0, 3.0)])).unwrap();
    assert!(same_set(&line, &pts(&[(0.0, 0.0), (3.0, 3.0)])));
    assert_eq!(
        convex_hull(&pts(&[(1.0, 1.0), (1.0, 1.0)])).unwrap(),
        pts(&[(1.0, 1.0)])
    );
    assert!(convex_hull(&[]).unwrap().is_empty());
}

#[test]
fn simplicity_and_straight_runs() {
    let bowtie = pts(&[(0.0, 0.0), (10.0, 10.0), (10.0, 0.0), (0.0, 10.0)]);
    assert!(!is_simple(&bowtie) && is_simple(&notched()) && !is_simple(&sq()[..2]));
    let mids = pts(&[(0.0, 0.0), (5.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]);
    assert_eq!(drop_collinear(&mids, COLLINEAR_EPS), sq());
    assert!(
        matches!(triangulate(&bowtie), Err(PolyError::ZeroArea { .. })),
        "its two lobes cancel"
    );
    let crossed = pts(&[(0.0, 0.0), (10.0, 6.0), (10.0, 0.0), (0.0, 10.0)]);
    assert!(matches!(triangulate(&crossed), Err(PolyError::NotSimple { .. })));
    assert!(matches!(
        triangulate(&pts(&[(0.0, 0.0), (1.0, 0.0)])),
        Err(PolyError::TooFewPoints { .. })
    ));
}

/// Pieces of `poly`: each counter-clockwise, their areas summing to its, no new corners.
fn check_pieces(pieces: &[Vec<Vec2>], poly: &[Vec2], convex: bool) {
    assert!(pieces.iter().all(|t| signed_area(t) > EPS));
    if convex {
        assert!(pieces.iter().all(|t| is_convex(t, EPS)));
    }
    let total: f64 = pieces.iter().map(|t| area(t)).sum();
    assert!((total - area(poly)).abs() <= LOOSE, "{total} vs {}", area(poly));
    assert!(pieces.iter().flatten().all(|q| poly.iter().any(|p| near(*p, *q, EPS))));
}

#[test]
fn triangulation_and_convex_parts() {
    let tri = pts(&[(0.0, 0.0), (10.0, 0.0), (5.0, 10.0)]);
    assert_eq!(triangulate(&tri).unwrap(), vec![[tri[0], tri[1], tri[2]]]);
    let tris: Vec<Vec<Vec2>> = triangulate(&notched()).unwrap().iter().map(|t| t.to_vec()).collect();
    assert_eq!(tris.len(), 3);
    check_pieces(&tris, &notched(), true);
    let first = triangulate(&notched()).unwrap();
    assert_eq!(first, triangulate(&notched()).unwrap(), "deterministic");
    let cw: Vec<Vec2> = sq().into_iter().rev().collect();
    assert_eq!(convex_parts(&cw).unwrap(), vec![sq()]);
    let parts = convex_parts(&notched()).unwrap();
    assert_eq!(
        parts.len(),
        3,
        "no single diagonal splits the notch into two convex pieces"
    );
    check_pieces(&parts, &notched(), true);
    let a = pts(&[(0.0, 0.0), (10.0, 0.0), (10.0, 10.0)]);
    let b = pts(&[(0.0, 0.0), (10.0, 10.0), (0.0, 10.0)]);
    let m = merged(&a, &b).unwrap();
    assert!(same_set(&m, &sq()) && (area(&m) - 100.0).abs() < EPS);
    assert!(merged(&a, &pts(&[(20.0, 0.0), (30.0, 0.0), (30.0, 10.0)])).is_none());
    assert!(
        merged(&a, &pts(&[(0.0, 0.0), (10.0, 0.0), (5.0, -5.0)])).is_none(),
        "a side run the same way"
    );
}

#[test]
fn offsets() {
    let grown = offset_convex(&sq(), 1.0, MITRE_LIMIT).unwrap();
    assert!(same_set(&grown, &square(-1.0, -1.0, 12.0)));
    let shrunk = offset_convex(&sq(), -2.0, MITRE_LIMIT).unwrap();
    assert!(same_set(&shrunk, &square(2.0, 2.0, 6.0)));
    assert!(matches!(
        offset_convex(&sq(), -6.0, MITRE_LIMIT),
        Err(PolyError::Collapsed { .. })
    ));
    // a 2-degree sliver's mitre is about 57 times the offset: over a limit of 10, under the default
    let sliver = pts(&[(0.0, 0.0), (100.0, 0.0), (100.0, 100.0 * 2f64.to_radians().tan())]);
    assert!(matches!(
        offset_convex(&sliver, 0.1, 10.0),
        Err(PolyError::MitreLimit { vertex: 0, .. })
    ));
    assert!(offset_convex(&sliver, 0.1, MITRE_LIMIT).is_ok());
    // a straight-run corner moves along the shared normal
    let mids = pts(&[(0.0, 0.0), (5.0, 0.0), (10.0, 0.0), (10.0, 10.0), (0.0, 10.0)]);
    assert!(near(
        offset_convex(&mids, 1.0, MITRE_LIMIT).unwrap()[1],
        v(5.0, -1.0),
        EPS
    ));
    // an L: every side moved out 1, the reflex corner (10, 10) to (11, 11)
    let l = pts(&[
        (0.0, 0.0),
        (20.0, 0.0),
        (20.0, 10.0),
        (10.0, 10.0),
        (10.0, 20.0),
        (0.0, 20.0),
    ]);
    let out = offset_simple(&l, 1.0, MITRE_LIMIT).unwrap();
    assert!(near(out[3], v(11.0, 11.0), EPS) && near(out[0], v(-1.0, -1.0), EPS));
    assert!(
        (area(&out) - (area(&l) + 80.0 + 4.0)).abs() < EPS,
        "area + perimeter d + the corners' d^2"
    );
    assert!(matches!(
        offset_simple(&l, -6.0, MITRE_LIMIT),
        Err(PolyError::Collapsed { .. })
    ));
    let chain = offset_chain(&pts(&[(0.0, 0.0), (10.0, 0.0), (10.0, 10.0)]), 1.0).unwrap();
    assert!(near(chain[0], v(0.0, 1.0), EPS) && near(chain[1], v(9.0, 1.0), EPS) && near(chain[2], v(9.0, 10.0), EPS));
    assert!(matches!(
        offset_chain(&[v(0.0, 0.0), v(0.0, 0.0)], 1.0),
        Err(PolyError::Collapsed { side: 0, .. })
    ));
}

#[test]
fn convex_difference() {
    let hole = square(3.0, 3.0, 4.0);
    let pieces = subtract_convex(&sq(), &hole);
    assert_eq!(pieces.len(), 4);
    assert!((pieces.iter().map(|p| area(p)).sum::<f64>() - 84.0).abs() < EPS);
    assert!(pieces.iter().all(|p| is_convex(p, EPS) && signed_area(p) > 0.0));
    assert_eq!(
        subtract_convex(&sq(), &square(20.0, 0.0, 5.0)),
        vec![sq()],
        "apart: untouched"
    );
    assert_eq!(
        subtract_convex(&sq(), &square(10.0, 0.0, 5.0)),
        vec![sq()],
        "touching: untouched"
    );
    // a cutter whose first side's line crosses the subject while the cutter lies apart splits nothing
    let beside = pts(&[(12.0, -5.0), (20.0, -5.0), (20.0, 15.0)]);
    assert_eq!(subtract_convex(&sq(), &beside), vec![sq()]);
    assert!(subtract_convex(&sq(), &square(-1.0, -1.0, 12.0)).is_empty(), "covered");
    let two = subtract_all(&sq(), &[&square(-1.0, -1.0, 4.0), &square(8.0, 8.0, 4.0)]);
    assert!((two.iter().map(|p| area(p)).sum::<f64>() - (100.0 - 9.0 - 4.0)).abs() < EPS);
}
