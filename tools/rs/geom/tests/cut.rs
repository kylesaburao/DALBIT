//! cut_linear: kept and dropped pieces by hand for box and prism keep-outs, flush contact within the tolerance isn't a
//! cut, turned members, and the curved kinds cut conservatively (a ball the same prepared).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::cut::{CROSS_TOL_SHARE, cut_linear, cut_linear_prepared};
use geom::solid::{Ball, Block, CYLINDER_FACETS, Cylinder, Prism};
use geom::{Frame, GeomError, Prepared, RowAngles, Solid, Vec2, Vec3};

const EPS: f64 = 1e-9;
const TOL: f64 = 1e-3;
/// The cross-section's shrink at TOL (the cut module's tolerance rule).
const SHRINK: f64 = TOL * CROSS_TOL_SHARE;

/// A board along plan x from -5 to 5, 0.2 square.
fn board() -> Block {
    Block::new(Frame::IDENTITY, Vec3::new(10.0, 0.2, 0.2)).unwrap()
}

/// An axis-aligned box keep-out from `lo` to `hi`.
fn keep(lo: Vec3, hi: Vec3) -> Solid {
    Solid::Block(Block::new(Frame::IDENTITY.moved_to(lo.lerp(hi, 0.5)), hi - lo).unwrap())
}

fn spans(pieces: &[geom::cut::Piece]) -> Vec<(f64, f64)> {
    pieces.iter().map(|p| (p.from, p.to)).collect()
}

fn same(a: &[(f64, f64)], b: &[(f64, f64)]) -> bool {
    a.len() == b.len()
        && a.iter()
            .zip(b)
            .all(|(x, y)| (x.0 - y.0).abs() < EPS && (x.1 - y.1).abs() < EPS)
}

#[test]
fn a_box_keep_out_cuts_its_interval() {
    let k = keep(Vec3::new(1.0, -1.0, -1.0), Vec3::new(2.0, 1.0, 1.0));
    let cut = cut_linear(&board(), &[k], 0.1, TOL).unwrap();
    assert!(same(&spans(&cut.kept), &[(-5.0, 1.0), (2.0, 5.0)]), "{cut:?}");
    assert!(same(&cut.removed, &[(1.0, 2.0)]) && cut.dropped.is_empty());
    let first = cut.kept.first().unwrap().block;
    assert!(first.frame().position.distance(Vec3::new(-2.0, 0.0, 0.0)) < EPS);
    assert!((first.size() - Vec3::new(6.0, 0.2, 0.2)).length() < EPS);
}

#[test]
fn flush_contact_is_not_a_cut() {
    // On the board's top face (z = 0.1), and reaching 0.0005 into it: both within the shrink across (TOL / sqrt 2).
    for bottom in [0.1, 0.1 - 0.0005] {
        let k = keep(Vec3::new(-1.0, -1.0, bottom), Vec3::new(1.0, 1.0, 2.0));
        let cut = cut_linear(&board(), &[k], 0.1, TOL).unwrap();
        assert!(same(&spans(&cut.kept), &[(-5.0, 5.0)]), "{bottom}: {cut:?}");
    }
    // 0.002 into it: cut.
    let k = keep(Vec3::new(-1.0, -1.0, 0.098), Vec3::new(1.0, 1.0, 2.0));
    assert_eq!(cut_linear(&board(), &[k], 0.1, TOL).unwrap().kept.len(), 2);
}

#[test]
fn short_pieces_are_dropped_and_reported() {
    let ks = [
        keep(Vec3::new(4.5, -1.0, -1.0), Vec3::new(6.0, 1.0, 1.0)),
        keep(Vec3::new(-4.95, -1.0, -1.0), Vec3::new(-4.5, 1.0, 1.0)),
        keep(Vec3::new(-1.0, -1.0, -1.0), Vec3::new(0.0, 1.0, 1.0)),
        keep(Vec3::new(-0.5, -1.0, -1.0), Vec3::new(0.5, 1.0, 1.0)), // overlaps the last: merged
    ];
    let cut = cut_linear(&board(), &ks, 0.1, TOL).unwrap();
    assert!(same(&spans(&cut.kept), &[(-4.5, -1.0), (0.5, 4.5)]), "{cut:?}");
    assert!(same(&spans(&cut.dropped), &[(-5.0, -4.95)]));
    assert!(same(&cut.removed, &[(-4.95, -4.5), (-1.0, 0.5), (4.5, 5.0)]));
    assert!(matches!(
        cut_linear(&board(), &ks, -1.0, TOL),
        Err(GeomError::InvalidValue { .. })
    ));
}

#[test]
fn a_prism_keep_out_is_exact() {
    // The triangle (0, -1), (2, -1), (0, 1): its hypotenuse x + y = 1. The board's slice (y within +-0.1 less the
    // shrink) meets it for 0 <= t <= 1 + 0.1 - SHRINK.
    let tri = Prism::new(
        &[Vec2::new(0.0, -1.0), Vec2::new(2.0, -1.0), Vec2::new(0.0, 1.0)],
        -1.0,
        1.0,
    )
    .unwrap();
    let cut = cut_linear(&board(), &[Solid::Prism(tri)], 0.1, TOL).unwrap();
    assert!(same(&cut.removed, &[(0.0, 1.1 - SHRINK)]), "{cut:?}");
}

#[test]
fn a_turned_member() {
    // A board along plan +y (yaw 90) through the origin; a box keep-out over y from 2 to 3.
    let b = Block::new(
        Frame::from_row(
            Vec3::ZERO,
            RowAngles {
                yaw: 90.0,
                ..RowAngles::default()
            },
        ),
        Vec3::new(10.0, 0.2, 0.2),
    )
    .unwrap();
    let k = keep(Vec3::new(-1.0, 2.0, -1.0), Vec3::new(1.0, 3.0, 1.0));
    let cut = cut_linear(&b, &[k], 0.1, TOL).unwrap();
    assert!(same(&cut.removed, &[(2.0, 3.0)]), "{cut:?}");
    assert!(
        cut.kept
            .last()
            .unwrap()
            .block
            .frame()
            .position
            .distance(Vec3::new(0.0, 4.0, 0.0))
            < EPS
    );
    // Pitched 45 degrees in the x-z plane, against a slab z from 1 to 2: the slice at t spans z = (t +- r) / sqrt 2
    // (r its half-depth on w, 0.1 less the shrink, turned), so it meets the slab from t = sqrt 2 - r to
    // 2 sqrt 2 + r.
    let pitched = Block::new(
        Frame::from_row(
            Vec3::ZERO,
            RowAngles {
                pitch: 45.0,
                ..RowAngles::default()
            },
        ),
        Vec3::new(10.0, 0.2, 0.2),
    )
    .unwrap();
    let slab = keep(Vec3::new(-9.0, -9.0, 1.0), Vec3::new(9.0, 9.0, 2.0));
    let cut = cut_linear(&pitched, &[slab], 0.1, TOL).unwrap();
    let r = 0.1 - SHRINK;
    let s = 2f64.sqrt();
    assert!(same(&cut.removed, &[(s - r, 2.0 * s + r)]), "{cut:?}");
}

#[test]
fn curved_keep_outs_cut_conservatively() {
    // A plumb cylinder of radius 1 at the origin: the exact cut is (-1, 1) (the slice's line y = 0 meets the disc
    // for |t| <= 1); the circumscribed prism's holds it.
    let plumb = Frame::from_row(
        Vec3::ZERO,
        RowAngles {
            pitch: 90.0,
            ..RowAngles::default()
        },
    );
    let cyl = Solid::Cylinder(Cylinder::new(plumb, 2.0, 1.0).unwrap());
    let cut = cut_linear(&board(), &[cyl], 0.1, TOL).unwrap();
    let &[(lo, hi)] = cut.removed.as_slice() else {
        panic!("{cut:?}")
    };
    let over = 1.0 / (std::f64::consts::PI / CYLINDER_FACETS as f64).cos();
    assert!(
        lo <= -1.0 && hi >= 1.0 && lo >= -over - 0.1 && hi <= over + 0.1,
        "{lo} {hi}"
    );
    let ball = Solid::Ball(Ball::new(Vec3::new(3.0, 0.0, 0.0), 0.5).unwrap());
    let prepared = Prepared::new(&ball).unwrap();
    let cut = cut_linear(&board(), &[ball], 0.1, TOL).unwrap();
    assert!(
        same(&cut.removed, &[(2.5, 3.5)]),
        "a ball by its bounding cube: {cut:?}"
    );
    assert_eq!(cut_linear_prepared(&board(), &[&prepared], 0.1, TOL).unwrap(), cut);
}

#[test]
fn keep_outs_away_from_the_member_leave_it_whole() {
    let k = keep(Vec3::new(1.0, 5.0, -1.0), Vec3::new(2.0, 6.0, 1.0));
    let cut = cut_linear(&board(), &[k], 0.1, TOL).unwrap();
    assert!(same(&spans(&cut.kept), &[(-5.0, 5.0)]) && cut.removed.is_empty());
    let whole = keep(Vec3::new(-9.0, -1.0, -1.0), Vec3::new(9.0, 1.0, 1.0));
    let cut = cut_linear(&board(), &[whole], 0.1, TOL).unwrap();
    assert!(cut.kept.is_empty() && cut.dropped.is_empty());
}
