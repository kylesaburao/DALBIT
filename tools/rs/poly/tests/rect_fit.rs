//! The turned-rect cuts and spans with `studio/context/tests/seoul_landscape_geom_test.py`'s fixtures and expected
//! outcomes, ported as fixed values: clip, clip_all, carve, carve_all, cut_round, removed_part, halves, clip_fit,
//! fit_all and free_spans.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec2;
use poly::eps::MIN_PIECE;
use poly::fit::{carve_all, clip_all, clip_fit, cut_round, fit_all};
use poly::rect::{carve, clip, removed_part};
use poly::spans::free_spans;
use poly::{Clipped, Rect};

const EPS: f64 = 1e-9;
const LOOSE: f64 = 1e-6;

fn r(cx: f64, cy: f64, hu: f64, hv: f64, yaw: f64) -> Rect {
    Rect::new(Vec2::new(cx, cy), hu, hv, yaw)
}

fn pts(list: &[(f64, f64)]) -> Vec<Vec2> {
    list.iter().map(|&(x, y)| Vec2::new(x, y)).collect()
}

fn same(a: &Rect, b: &Rect, tol: f64) -> bool {
    (a.centre - b.centre).length() <= tol
        && (a.hu - b.hu).abs() <= tol
        && (a.hv - b.hv).abs() <= tol
        && (a.yaw - b.yaw).abs() <= tol
}

fn same_rects(a: &[Rect], b: &[Rect], tol: f64) -> bool {
    a.len() == b.len() && a.iter().all(|p| b.iter().any(|q| same(p, q, tol)))
}

fn cut(c: Clipped) -> Rect {
    match c {
        Clipped::Cut(q) => q,
        other => panic!("expected a cut, got {other:?}"),
    }
}

/// x -10..10, y -1..1.
const R_STRIP: Rect = Rect::new(Vec2::ZERO, 10.0, 1.0, 0.0);
/// x -10..10, y -5..5.
const R_WIDE: Rect = Rect::new(Vec2::ZERO, 10.0, 5.0, 0.0);

fn block_e() -> Vec<Vec2> {
    pts(&[(5.0, -5.0), (15.0, -5.0), (15.0, 5.0), (5.0, 5.0)])
}

fn block_w() -> Vec<Vec2> {
    pts(&[(-15.0, -5.0), (-5.0, -5.0), (-5.0, 5.0), (-15.0, 5.0)])
}

/// Hypotenuse y = x - 5: inside where x - y >= 5.
fn slant() -> Vec<Vec2> {
    pts(&[(0.0, -5.0), (10.0, -5.0), (10.0, 5.0)])
}

fn hole() -> Vec<Vec2> {
    pts(&[(-2.0, -1.0), (2.0, -1.0), (2.0, 1.0), (-2.0, 1.0)])
}

fn big() -> Vec<Vec2> {
    pts(&[(-20.0, -5.0), (20.0, -5.0), (20.0, 5.0), (-20.0, 5.0)])
}

#[test]
fn clip_cases() {
    assert!(same(
        &cut(clip(&R_STRIP, &block_e(), 0.0, MIN_PIECE)),
        &r(-2.5, 0.0, 7.5, 1.0, 0.0),
        EPS
    ));
    assert!(same(
        &cut(clip(&R_STRIP, &block_e(), 1.0, MIN_PIECE)),
        &r(-3.0, 0.0, 7.0, 1.0, 0.0),
        EPS
    ));
    let cw: Vec<Vec2> = block_e().into_iter().rev().collect();
    assert!(same(
        &cut(clip(&R_STRIP, &cw, 0.0, MIN_PIECE)),
        &r(-2.5, 0.0, 7.5, 1.0, 0.0),
        EPS
    ));
    let apart = pts(&[(20.0, 0.0), (30.0, 0.0), (30.0, 5.0)]);
    assert_eq!(clip(&R_STRIP, &apart, 0.0, MIN_PIECE), Clipped::Untouched);
    let touching = pts(&[(10.0, -5.0), (20.0, -5.0), (20.0, 5.0), (10.0, 5.0)]);
    assert_eq!(clip(&R_STRIP, &touching, 0.0, MIN_PIECE), Clipped::Untouched);
    assert_eq!(clip(&R_STRIP, &big(), 0.0, MIN_PIECE), Clipped::Gone);
    let edge = -10.0 + MIN_PIECE / 2.0;
    let remnant = pts(&[(edge, -5.0), (20.0, -5.0), (20.0, 5.0), (edge, 5.0)]);
    assert_eq!(clip(&R_STRIP, &remnant, 0.0, MIN_PIECE), Clipped::Gone);
    let mid = pts(&[(2.0, -5.0), (4.0, -5.0), (4.0, 5.0), (2.0, 5.0)]);
    assert!(
        same(
            &cut(clip(&R_STRIP, &mid, 0.0, MIN_PIECE)),
            &r(-4.0, 0.0, 6.0, 1.0, 0.0),
            EPS
        ),
        "the larger side"
    );
    assert!(same(
        &cut(clip(&R_STRIP, &slant(), 0.0, MIN_PIECE)),
        &r(-3.0, 0.0, 7.0, 1.0, 0.0),
        EPS
    ));
    let north = pts(&[(-5.0, 5.0), (5.0, 5.0), (5.0, 15.0), (-5.0, 15.0)]);
    let q = cut(clip(&r(0.0, 0.0, 10.0, 1.0, 90.0), &north, 0.0, MIN_PIECE));
    assert!(
        same(&q, &r(0.0, -2.5, 7.5, 1.0, 90.0), LOOSE),
        "yaw 90 cut along its own axis {q:?}"
    );
    let across = pts(&[(-5.0, 0.5), (5.0, 0.5), (5.0, 5.0), (-5.0, 5.0)]);
    let q = cut(clip(&r(0.0, 0.0, 1.0, 10.0, 0.0), &across, 0.0, MIN_PIECE));
    assert!(same(&q, &r(0.0, -4.75, 1.0, 5.25, 0.0), EPS), "cut along v {q:?}");
}

#[test]
fn clip_all_cases() {
    let (e, w, b) = (block_e(), block_w(), big());
    let q = clip_all(&R_STRIP, &[&e, &w], 0.0, MIN_PIECE).unwrap();
    assert!(same(&q, &r(0.0, 0.0, 5.0, 1.0, 0.0), EPS));
    assert!(clip_all(&R_STRIP, &[&b, &e], 0.0, MIN_PIECE).is_none());
    assert_eq!(clip_all(&R_STRIP, &[], 0.0, MIN_PIECE), Some(R_STRIP));
}

#[test]
fn carve_cases() {
    let out = carve(&R_WIDE, &hole(), 0.0, MIN_PIECE);
    let want = [
        r(0.0, -3.0, 10.0, 2.0, 0.0),
        r(0.0, 3.0, 10.0, 2.0, 0.0),
        r(-6.0, 0.0, 4.0, 1.0, 0.0),
        r(6.0, 0.0, 4.0, 1.0, 0.0),
    ];
    assert!(same_rects(&out, &want, EPS));
    assert!((out.iter().map(|q| 4.0 * q.hu * q.hv).sum::<f64>() - 192.0).abs() <= EPS);
    let grown = [
        r(0.0, -3.5, 10.0, 1.5, 0.0),
        r(0.0, 3.5, 10.0, 1.5, 0.0),
        r(-6.5, 0.0, 3.5, 2.0, 0.0),
        r(6.5, 0.0, 3.5, 2.0, 0.0),
    ];
    assert!(same_rects(&carve(&R_WIDE, &hole(), 1.0, MIN_PIECE), &grown, EPS));
    assert_eq!(
        carve(&R_WIDE, &pts(&[(20.0, 0.0), (30.0, 0.0), (30.0, 5.0)]), 0.0, MIN_PIECE),
        vec![R_WIDE]
    );
    let cover = pts(&[(-20.0, -9.0), (20.0, -9.0), (20.0, 9.0), (-20.0, 9.0)]);
    assert!(carve(&R_WIDE, &cover, 0.0, MIN_PIECE).is_empty());
    let deep = pts(&[(-2.0, -4.5), (2.0, -4.5), (2.0, 1.0), (-2.0, 1.0)]);
    let want = [
        r(0.0, 3.0, 10.0, 2.0, 0.0),
        r(-6.0, -2.0, 4.0, 3.0, 0.0),
        r(6.0, -2.0, 4.0, 3.0, 0.0),
    ];
    assert!(
        same_rects(&carve(&R_WIDE, &deep, 0.0, MIN_PIECE), &want, EPS),
        "no thin strip kept"
    );
    let east = pts(&[(5.0, -1.0), (15.0, -1.0), (15.0, 1.0), (5.0, 1.0)]);
    let want = [
        r(0.0, -3.0, 10.0, 2.0, 0.0),
        r(0.0, 3.0, 10.0, 2.0, 0.0),
        r(-2.5, 0.0, 7.5, 1.0, 0.0),
    ];
    assert!(
        same_rects(&carve(&R_WIDE, &east, 0.0, MIN_PIECE), &want, EPS),
        "clamped to r"
    );
    let small = pts(&[(-1.0, -2.0), (1.0, -2.0), (1.0, 2.0), (-1.0, 2.0)]);
    let want = [
        r(3.0, 0.0, 10.0, 2.0, 90.0),
        r(-3.0, 0.0, 10.0, 2.0, 90.0),
        r(0.0, -6.0, 4.0, 1.0, 90.0),
        r(0.0, 6.0, 4.0, 1.0, 90.0),
    ];
    assert!(same_rects(
        &carve(&r(0.0, 0.0, 10.0, 5.0, 90.0), &small, 0.0, MIN_PIECE),
        &want,
        LOOSE
    ));
}

#[test]
fn carve_all_and_cut_round_cases() {
    let (h, top) = (hole(), pts(&[(-20.0, 1.0), (20.0, 1.0), (20.0, 10.0), (-20.0, 10.0)]));
    let want = [
        r(0.0, -3.0, 10.0, 2.0, 0.0),
        r(-6.0, 0.0, 4.0, 1.0, 0.0),
        r(6.0, 0.0, 4.0, 1.0, 0.0),
    ];
    assert!(same_rects(
        &carve_all(&[R_WIDE], &[&h, &top], 0.0, MIN_PIECE),
        &want,
        EPS
    ));
    assert_eq!(carve_all(&[R_WIDE], &[], 0.0, MIN_PIECE), vec![R_WIDE]);
    assert!(carve_all(&[], &[&h], 0.0, MIN_PIECE).is_empty());
    let dia = pts(&[(0.0, -10.0), (10.0, 0.0), (0.0, 10.0), (-10.0, 0.0)]);
    let one = |q: Vec<Rect>, want: Rect| q.len() == 1 && same(&q[0], &want, EPS);
    assert!(one(
        cut_round(&[r(10.0, 0.0, 4.0, 1.0, 0.0)], &[&dia], 0.0, MIN_PIECE),
        r(12.5, 0.0, 1.5, 1.0, 0.0)
    ));
    assert!(one(
        cut_round(&[r(10.0, 0.0, 11.0, 1.0, 0.0)], &[&dia], 0.0, MIN_PIECE),
        r(15.5, 0.0, 5.5, 1.0, 0.0)
    ));
    let want = [
        r(0.0, -3.0, 20.0, 2.0, 0.0),
        r(0.0, 3.0, 20.0, 2.0, 0.0),
        r(-11.0, 0.0, 9.0, 1.0, 0.0),
        r(11.0, 0.0, 9.0, 1.0, 0.0),
    ];
    assert!(same_rects(
        &cut_round(&[r(0.0, 0.0, 20.0, 5.0, 0.0)], &[&h], 0.0, MIN_PIECE),
        &want,
        EPS
    ));
    assert!(cut_round(&[r(0.0, 0.0, 0.5, 0.5, 0.0)], &[&h], 0.0, MIN_PIECE).is_empty());
    let tip = pts(&[(0.0, -5.0), (5.0, 0.0), (0.0, 5.0), (-5.0, 0.0)]);
    assert!(one(
        cut_round(&[r(10.0, 0.0, 5.0, 1.0, 0.0)], &[&tip], 0.0, MIN_PIECE),
        r(10.0, 0.0, 5.0, 1.0, 0.0)
    ));
    assert!(one(
        cut_round(&[r(10.0, 0.0, 10.0, 1.0, 0.0)], &[&dia], 0.0, MIN_PIECE),
        r(15.5, 0.0, 4.5, 1.0, 0.0)
    ));
    assert_eq!(cut_round(&[R_STRIP], &[], 0.0, MIN_PIECE), vec![R_STRIP]);
}

#[test]
fn removed_part_and_halves() {
    let corners = |q: Rect| q.corners().to_vec();
    assert_eq!(removed_part(&R_STRIP, None), corners(R_STRIP));
    let near_all = |a: Vec<Vec2>, b: &[(f64, f64)]| {
        a.len() == b.len() && a.iter().zip(b).all(|(p, q)| (*p - Vec2::new(q.0, q.1)).length() <= EPS)
    };
    let west = r(-2.5, 0.0, 7.5, 1.0, 0.0);
    assert!(near_all(
        removed_part(&R_STRIP, Some(&west)),
        &[(5.0, -1.0), (10.0, -1.0), (10.0, 1.0), (5.0, 1.0)]
    ));
    let east = r(2.5, 0.0, 7.5, 1.0, 0.0);
    assert!(near_all(
        removed_part(&R_STRIP, Some(&east)),
        &[(-10.0, -1.0), (-5.0, -1.0), (-5.0, 1.0), (-10.0, 1.0)]
    ));
    let tall = r(0.0, 0.0, 1.0, 10.0, 0.0);
    let kept = r(0.0, -2.5, 1.0, 7.5, 0.0);
    assert!(near_all(
        removed_part(&tall, Some(&kept)),
        &[(-1.0, 5.0), (1.0, 5.0), (1.0, 10.0), (-1.0, 10.0)]
    ));
    assert!(removed_part(&R_STRIP, Some(&R_STRIP)).is_empty());
    let h = r(0.0, 0.0, 4.0, 1.0, 0.0).halves();
    assert!(same(&h[0], &r(-2.0, 0.0, 2.0, 1.0, 0.0), EPS) && same(&h[1], &r(2.0, 0.0, 2.0, 1.0, 0.0), EPS));
    let h = r(0.0, 0.0, 1.0, 4.0, 0.0).halves();
    assert!(same(&h[0], &r(0.0, -2.0, 1.0, 2.0, 0.0), EPS) && same(&h[1], &r(0.0, 2.0, 1.0, 2.0, 0.0), EPS));
    let h = r(0.0, 0.0, 4.0, 1.0, 90.0).halves();
    assert!(same(&h[0], &r(0.0, -2.0, 2.0, 1.0, 90.0), LOOSE) && same(&h[1], &r(0.0, 2.0, 2.0, 1.0, 90.0), LOOSE));
}

/// Whether the yaw-0 rect keeps clear of [`slant`]: every corner on x - y <= 5, or wholly beside it.
fn clear_of_slant(q: &Rect) -> bool {
    let (x0, y0, x1, y1) = (
        q.centre.x - q.hu,
        q.centre.y - q.hv,
        q.centre.x + q.hu,
        q.centre.y + q.hv,
    );
    (x1 - y0).max(x1 - y1).max(x0 - y0).max(x0 - y1) <= 5.0 + EPS || x0 >= 10.0 - EPS || y1 <= -5.0 + EPS
}

/// The sample points of the strip more than tol (plus half a step) off the slant's face that no rect covers.
fn open_points(rects: &[Rect], tol: f64) -> usize {
    let step = 0.1;
    (0..200)
        .flat_map(|i| (0..20).map(move |j| Vec2::new(-9.95 + step * f64::from(i), -0.95 + step * f64::from(j))))
        .filter(|p| (5.0 - (p.x - p.y)) / 2f64.sqrt() > tol + step)
        .filter(|p| {
            !rects
                .iter()
                .any(|q| (p.x - q.centre.x).abs() <= q.hu && (p.y - q.centre.y).abs() <= q.hv)
        })
        .count()
}

#[test]
fn clip_fit_and_fit_all_cases() {
    let far = pts(&[(20.0, 0.0), (30.0, 0.0), (30.0, 5.0)]);
    assert_eq!(clip_fit(&R_STRIP, &[&far], 0.0, 0.5, MIN_PIECE), vec![R_STRIP]);
    let (e, w, s) = (block_e(), block_w(), slant());
    let one = clip_fit(&R_STRIP, &[&e], 0.0, 0.5, MIN_PIECE);
    assert!(one.len() == 1 && same(&one[0], &r(-2.5, 0.0, 7.5, 1.0, 0.0), EPS));
    let within = clip_fit(&R_STRIP, &[&s], 0.0, 2.0, MIN_PIECE);
    assert!(
        within.len() == 1 && same(&within[0], &r(-3.0, 0.0, 7.0, 1.0, 0.0), EPS),
        "slant within tol"
    );
    let halved = clip_fit(&R_STRIP, &[&s], 0.0, 1.0, MIN_PIECE);
    assert!(halved.len() > 1 && halved.iter().all(clear_of_slant));
    assert!(
        halved
            .iter()
            .all(|q| q.centre.x - q.hu >= -10.0 - EPS && q.centre.x + q.hu <= 10.0 + EPS)
    );
    assert_eq!(
        open_points(&halved, 1.0),
        0,
        "nothing more than tol off the face is left open"
    );
    assert_eq!(clip_fit(&R_STRIP, &[], 0.0, 0.5, MIN_PIECE).len(), 1);
    let apart = r(0.0, 20.0, 10.0, 1.0, 0.0);
    assert!(fit_all(&[], &[&e], 0.0, 0.5, MIN_PIECE).is_empty());
    assert_eq!(
        fit_all(&[R_STRIP, apart], &[], 0.0, 0.5, MIN_PIECE),
        vec![R_STRIP, apart]
    );
    let out = fit_all(&[R_STRIP, apart], &[&e, &w], 0.0, 0.5, MIN_PIECE);
    assert!(out.len() == 2 && same(&out[0], &r(0.0, 0.0, 5.0, 1.0, 0.0), EPS) && out[1] == apart);
    let grown = fit_all(&[R_STRIP], &[&e], 1.0, 1.5, MIN_PIECE);
    assert!(grown.len() == 1 && same(&grown[0], &r(-3.0, 0.0, 7.0, 1.0, 0.0), EPS));
    let inside = r(10.0, 0.0, 1.0, 1.0, 0.0);
    assert_eq!(fit_all(&[inside, apart], &[&e], 0.0, 0.5, MIN_PIECE), vec![apart]);
    let mut each = halved.clone();
    each.push(apart);
    assert_eq!(
        fit_all(&[R_STRIP, apart], &[&s], 0.0, 1.0, MIN_PIECE),
        each,
        "clip_fit's pieces, flattened"
    );
}

#[test]
fn free_spans_cases() {
    assert_eq!(
        free_spans(0.0, 10.0, &[(2.0, 3.0)], MIN_PIECE),
        vec![(0.0, 2.0), (3.0, 10.0)]
    );
    assert_eq!(
        free_spans(0.0, 10.0, &[(0.5, 3.0)], MIN_PIECE),
        vec![(3.0, 10.0)],
        "a span under min_piece"
    );
    assert_eq!(
        free_spans(0.0, 10.0, &[(10.0, 12.0)], MIN_PIECE),
        vec![(0.0, 10.0)],
        "a cut meeting the end"
    );
    assert!(free_spans(0.0, 10.0, &[(-1.0, 11.0)], MIN_PIECE).is_empty());
}
