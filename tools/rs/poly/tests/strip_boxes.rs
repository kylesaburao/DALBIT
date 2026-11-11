//! The strip fill on `studio/context/tests/seoul_stadium_geom_test.py`'s regions (the stadium annulus with its twelve
//! holes, the thin ring, the rising hole of `strip_fill_parts`), checked against grid sampling by the test's own point
//! tests; the trapezoids' pieces; and the axis-aligned box algebra.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec2;
use poly::boxes::{outline, subtract, subtract_max, union_rects};
use poly::pieces::{Piece, pieces_area, trapezoid_pieces};
use poly::polygon::{area, rect_corners, regular_polygon, signed_area};
use poly::strip::strip_fill_parts;
use poly::{Box2, PolyError, Trapezoid};

const STADIUM_OUTER_R: f64 = 249.0;
const STADIUM_INNER_R: f64 = 27.5;
const STADIUM_SIDES: usize = 120;
const THIN_SIDES: usize = 48;
const THIN_OUTER_R: f64 = 30.0;
const THIN_INNER_R: f64 = 29.0;
const THIN_RISE: f64 = 0.005;
const MIN_STRIP: f64 = 0.02;
const REL_AREA_TOL: f64 = 1e-6;
const EPS: f64 = 1e-9;
/// The sampling grids' steps, studs: the stadium's (a coarser grid over its 500-stud square) and the thin ring's; and
/// their offset (off every round number, so no sample lies on a side).
const STADIUM_STEP: f64 = 2.5;
const RING_STEP: f64 = 0.25;
const OFFSET: (f64, f64) = (0.371_3, 0.613_7);

fn v(x: f64, y: f64) -> Vec2 {
    Vec2::new(x, y)
}

fn rect(cx: f64, cy: f64, w: f64, h: f64, yaw: f64) -> Vec<Vec2> {
    rect_corners(v(cx, cy), w, h, yaw).to_vec()
}

fn trap_area(t: &Trapezoid) -> f64 {
    0.5 * ((t.xr0 - t.xl0) + (t.xr1 - t.xl1)) * (t.y1 - t.y0)
}

/// Strictly inside the convex polygon, by its sides' cross products (the test's own point test).
fn in_convex(poly: &[Vec2], p: Vec2) -> bool {
    let s = signed_area(poly).signum();
    (0..poly.len()).all(|k| {
        let (a, b) = (poly[k], poly[(k + 1) % poly.len()]);
        s * (b - a).cross(p - a) > 0.0
    })
}

fn in_trapezoid(t: &Trapezoid, p: Vec2) -> bool {
    if !(t.y0 < p.y && p.y < t.y1) {
        return false;
    }
    let f = (p.y - t.y0) / (t.y1 - t.y0);
    let (l, r) = (t.xl0 + f * (t.xl1 - t.xl0), t.xr0 + f * (t.xr1 - t.xr0));
    l < p.x && p.x < r
}

/// Samples the box `-reach..reach` each way: per sample, in the region (in outer, outside inner and every hole) must
/// match being in exactly one trapezoid, and none may be in two. Returns the region's sampled area.
fn sample(
    outer: &[Vec2],
    inner: Option<&[Vec2]>,
    holes: &[Vec<Vec2>],
    traps: &[Trapezoid],
    reach: f64,
    step: f64,
) -> f64 {
    let n = (2.0 * reach / step) as i32;
    let mut inside = 0usize;
    for j in 0..n {
        let y = -reach + OFFSET.1 + step * f64::from(j);
        let row: Vec<&Trapezoid> = traps.iter().filter(|t| t.y0 < y && y < t.y1).collect();
        for i in 0..n {
            let p = v(-reach + OFFSET.0 + step * f64::from(i), y);
            let want = in_convex(outer, p)
                && !inner.is_some_and(|q| in_convex(q, p))
                && !holes.iter().any(|h| in_convex(h, p));
            let count = row.iter().filter(|t| in_trapezoid(t, p)).count();
            assert!(count <= 1, "two trapezoids hold {p:?}");
            assert_eq!(want, count == 1, "region and fill disagree at {p:?}");
            inside += usize::from(want);
        }
    }
    inside as f64 * step * step
}

fn close(a: f64, b: f64, rel: f64) -> bool {
    (a - b).abs() <= rel * a.abs().max(b.abs()).max(1.0)
}

#[test]
fn stadium_annulus_with_holes() {
    let outer = regular_polygon(Vec2::ZERO, STADIUM_OUTER_R, STADIUM_SIDES, 0.0).unwrap();
    let half_step = 360.0 / STADIUM_SIDES as f64 / 2.0;
    let inner = regular_polygon(Vec2::ZERO, STADIUM_INNER_R, STADIUM_SIDES, -half_step).unwrap();
    let flush_x = STADIUM_INNER_R * half_step.to_radians().cos();
    let a36 = 36f64.to_radians();
    let holes = vec![
        rect(flush_x + 10.0, 0.0, 20.0, 4.0, 0.0),
        rect(flush_x + 30.0, 0.0, 20.0, 30.0, 0.0),
        rect(150.0 * a36.cos(), 150.0 * a36.sin(), 30.0, 60.0, 36.0),
        rect(-120.0, -40.0, 18.0, 50.0, -4.0),
        rect(-60.0, 170.0, 25.0, 40.0, 60.0),
        regular_polygon(v(0.0, -180.0), 20.0, 6, 15.0).unwrap(),
        rect(-STADIUM_INNER_R, 8.0, 12.0, 9.0, 36.0),
        rect(0.0, STADIUM_OUTER_R, 30.0, 14.0, -4.0),
        rect(-200.0, -60.0, 30.0, 20.0, 66.0),
        rect(-185.0, -60.0, 30.0, 20.0, 0.0),
        rect(0.0, 0.0, 12.0, 4.0, 0.0),
        rect(400.0, 0.0, 10.0, 10.0, 0.0),
    ];
    let hole_refs: Vec<&[Vec2]> = holes.iter().map(Vec::as_slice).collect();
    let fill = strip_fill_parts(&outer, Some(&inner), &hole_refs, 0.0).unwrap();
    assert!(fill.dropped.is_empty());
    let total: f64 = fill.kept.iter().map(trap_area).sum();
    let pieces: Vec<Piece> = fill.kept.iter().flat_map(trapezoid_pieces).collect();
    assert!(
        close(pieces_area(&pieces), total, REL_AREA_TOL),
        "the pieces tile the trapezoids"
    );
    let sampled = sample(
        &outer,
        Some(&inner),
        &holes,
        &fill.kept,
        STADIUM_OUTER_R + 1.0,
        STADIUM_STEP,
    );
    assert!(close(sampled, total, 1e-2), "sampled {sampled} vs {total}");
}

#[test]
fn thin_ring_leans_and_errors() {
    let outer = regular_polygon(Vec2::ZERO, THIN_OUTER_R, THIN_SIDES, 0.0).unwrap();
    let inner = regular_polygon(Vec2::ZERO, THIN_INNER_R, THIN_SIDES, 0.0).unwrap();
    let fill = strip_fill_parts(&outer, Some(&inner), &[], 0.0).unwrap();
    let want = area(&outer) - area(&inner);
    assert!(close(fill.kept.iter().map(trap_area).sum(), want, REL_AREA_TOL));
    assert!(
        fill.kept.iter().any(|t| t.xl0.max(t.xl1) > t.xr0.min(t.xr1) + 1e-7),
        "some spans lean past their width"
    );
    let pieces: Vec<Piece> = fill.kept.iter().flat_map(trapezoid_pieces).collect();
    assert!(close(pieces_area(&pieces), want, REL_AREA_TOL));
    sample(&outer, Some(&inner), &[], &fill.kept, THIN_OUTER_R + 1.0, RING_STEP);
    let bent = [v(0.0, 0.0), v(10.0, 0.0), v(5.0, 2.0), v(10.0, 10.0), v(0.0, 10.0)];
    assert!(matches!(
        strip_fill_parts(&bent, None, &[], 0.0),
        Err(PolyError::NotConvex { .. })
    ));
    assert!(matches!(
        strip_fill_parts(&inner, Some(&outer), &[], 0.0),
        Err(PolyError::Outside { .. })
    ));
    assert!(matches!(
        strip_fill_parts(&outer, None, &[], -1.0),
        Err(PolyError::InvalidValue { .. })
    ));
}

#[test]
fn low_strips_are_dropped_not_lost() {
    let square = rect(0.0, 0.0, 20.0, 20.0, 0.0);
    let hole = [v(-6.0, 2.0), v(6.0, 2.0 + THIN_RISE), v(6.0, 8.0), v(-6.0, 8.0)];
    let fill = strip_fill_parts(&square, None, &[&hole], MIN_STRIP).unwrap();
    let total: f64 = fill.kept.iter().chain(&fill.dropped).map(trap_area).sum();
    assert!(close(total, 400.0 - area(&hole), REL_AREA_TOL));
    assert!(!fill.dropped.is_empty() && fill.dropped.iter().all(|t| t.y1 - t.y0 < MIN_STRIP));
    assert!(fill.kept.iter().all(|t| t.y1 - t.y0 >= MIN_STRIP));
    let all = strip_fill_parts(&square, None, &[&hole], 0.0).unwrap();
    assert!(all.dropped.is_empty() && all.kept.len() == fill.kept.len() + fill.dropped.len());
    let t = fill.dropped[0];
    assert!(close(area(&t.polygon()), trap_area(&t), REL_AREA_TOL) && signed_area(&t.polygon()) > 0.0);
}

fn trap(y0: f64, y1: f64, xl0: f64, xr0: f64, xl1: f64, xr1: f64) -> Trapezoid {
    Trapezoid {
        y0,
        y1,
        xl0,
        xr0,
        xl1,
        xr1,
    }
}

#[test]
fn trapezoid_pieces_cases() {
    assert_eq!(trapezoid_pieces(&trap(0.0, 1.0, 0.0, 4.0, 0.0, 4.0)).len(), 1);
    let one_side = trapezoid_pieces(&trap(0.0, 2.0, 0.0, 4.0, 1.0, 4.0));
    assert!(matches!(one_side[..], [Piece::Box { .. }, Piece::Tri { .. }]));
    for t in [
        trap(0.0, 2.0, 0.0, 4.0, 1.0, 3.0),
        trap(0.0, 2.0, 1.0, 3.0, 0.0, 4.0),
        trap(0.0, 3.0, 0.0, 0.0, -2.0, 2.0),
    ] {
        let pieces = trapezoid_pieces(&t);
        assert!(close(pieces_area(&pieces), trap_area(&t), REL_AREA_TOL));
        for p in pieces {
            if let Piece::Tri { corner, end_a, end_b } = p {
                assert!(corner.y == end_a.y && corner.x == end_b.x, "legs along x then y: {p:?}");
            }
        }
    }
    for t in [
        trap(0.0, 1.0, 0.0, 1.0, 5.0, 6.0),
        trap(0.0, 1.0, 0.0, 0.0, 1.0, 2.0),
        trap(0.0, 1.0, 5.0, 7.0, 0.0, 1.0),
        trap(0.0, 2.0, 0.0, 1.0, 3.0, 3.0),
    ] {
        let pieces = trapezoid_pieces(&t);
        assert!(
            close(pieces_area(&pieces), trap_area(&t), REL_AREA_TOL),
            "oblique pieces tile {t:?}"
        );
        for p in pieces {
            let Piece::Tri { corner, end_a, end_b } = p else {
                panic!("an oblique piece is a triangle: {p:?}");
            };
            assert!(
                (end_a - corner).dot(end_b - corner).abs() < 1e-6,
                "a right angle at the corner"
            );
        }
    }
}

#[test]
fn box_algebra() {
    let r = Box2::new(0.0, 0.0, 10.0, 10.0);
    let cut = Box2::new(3.0, 3.0, 7.0, 7.0);
    let pieces = subtract(&r, &[cut]);
    assert_eq!(pieces.len(), 4);
    assert!((pieces.iter().map(Box2::area).sum::<f64>() - 84.0).abs() < EPS);
    assert!(pieces.iter().all(|p| !p.overlaps(&cut, 0.0)));
    assert_eq!(subtract(&r, &[Box2::new(20.0, 0.0, 30.0, 5.0)]), vec![r]);
    let side = subtract_max(&r, &[Box2::new(8.0, 4.0, 12.0, 6.0)]);
    assert_eq!(
        side,
        vec![
            Box2::new(0.0, 0.0, 8.0, 10.0),
            Box2::new(0.0, 0.0, 10.0, 4.0),
            Box2::new(0.0, 6.0, 10.0, 10.0)
        ]
    );
    let l = [Box2::new(0.0, 0.0, 20.0, 10.0), Box2::new(0.0, 5.0, 10.0, 20.0)];
    let union = union_rects(&l, &[]);
    assert!((union.iter().map(Box2::area).sum::<f64>() - 300.0).abs() < EPS);
    let holed = union_rects(&l, &[Box2::new(2.0, 2.0, 4.0, 4.0)]);
    assert!((holed.iter().map(Box2::area).sum::<f64>() - 296.0).abs() < EPS);
    let loops = outline(&l);
    assert_eq!(loops.len(), 1);
    assert_eq!(loops[0].len(), 6, "the L's six corners");
    assert!((signed_area(&loops[0]) - 300.0).abs() < EPS, "counter-clockwise");
    let two = outline(&[Box2::new(0.0, 0.0, 1.0, 1.0), Box2::new(5.0, 0.0, 6.0, 1.0)]);
    assert_eq!(two.len(), 2);
}
