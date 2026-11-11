//! The coplanar-face test on `studio/context/tests/seoul_stadium_test.py`'s `test_coplanar` and
//! `test_negative_sliver` cases, their outcomes ported as fixed values (offender pairs, 0-based here, and the areas
//! worked by hand): two boxes sharing a top plane offend, faces touching back to back don't, a plate set
//! `Kit.Detail.COPLANAR_SET` proud of a top doesn't and the same plate flush does, a wedge has five faces, and a
//! negative sliver is an error.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::solid::{Block, Polyhedron, Wedge};
use geom::{Frame, RowAngles, Vec3};
use planar::{Offender, PlanarError, coplanar, coplanar_overlap, sliver_area};

/// `Kit.Detail.COPLANAR_TOL` (`Kit.Detail.JOINT_TOL`, `SEAM_W / 10` with `SEAM_W` 0.1), studs.
const COPLANAR_TOL: f64 = 0.01;
/// `Kit.Detail.COPLANAR_SET`: twice `COPLANAR_TOL`.
const COPLANAR_SET: f64 = 2.0 * COPLANAR_TOL;
/// The hand-made boxes' size, studs (the Python's `UNIT`).
const UNIT: f64 = 4.0;
const EPS: f64 = 1e-9;

/// A box row `(cx, cy, cz, sx, sy, sz, yaw)` as a polyhedron (`seoul_rows`' frame, rows.md).
fn row_box(c: (f64, f64, f64), s: (f64, f64, f64), yaw: f64) -> Polyhedron {
    let angles = RowAngles {
        yaw,
        pitch: 0.0,
        roll: 0.0,
    };
    let frame = Frame::from_row(Vec3::new(c.0, c.1, c.2), angles);
    Block::new(frame, Vec3::new(s.0, s.1, s.2))
        .unwrap()
        .polyhedron()
        .unwrap()
}

fn cube(cx: f64, cz: f64, yaw: f64) -> Polyhedron {
    row_box((cx, 0.0, cz), (UNIT, UNIT, UNIT), yaw)
}

fn offenders(solids: &[Polyhedron]) -> Vec<Offender> {
    coplanar(solids, COPLANAR_TOL, sliver_area(COPLANAR_TOL)).unwrap()
}

#[test]
fn shared_top_plane_offends() {
    let found = offenders(&[cube(0.0, 0.0, 0.0), cube(UNIT / 2.0, 0.0, 90.0)]);
    assert_eq!(found.len(), 1);
    assert_eq!((found[0].i, found[0].j), (0, 1));
    assert!(
        (found[0].area - 8.0).abs() < EPS,
        "half of a 4 by 4 face: {}",
        found[0].area
    );
}

#[test]
fn back_to_back_faces_are_fine() {
    assert!(offenders(&[cube(0.0, 0.0, 0.0), cube(0.0, UNIT, 0.0)]).is_empty());
}

#[test]
fn a_set_off_plate_is_fine_and_a_flush_one_offends() {
    let slab = cube(0.0, 0.0, 0.0);
    let plate = |z: f64| row_box((0.0, 0.0, z), (UNIT / 2.0, UNIT / 2.0, UNIT / 4.0), 0.0);
    let set_off = plate(UNIT / 2.0 + COPLANAR_SET - UNIT / 8.0);
    assert!(offenders(&[slab.clone(), set_off]).is_empty());
    let flush = plate(UNIT / 2.0 - UNIT / 8.0);
    let found = offenders(&[slab.clone(), flush.clone()]);
    assert_eq!(found.len(), 1);
    assert!(
        (found[0].area - 4.0).abs() < EPS,
        "the plate's 2 by 2 top: {}",
        found[0].area
    );
    assert_eq!(
        coplanar_overlap(&slab, &flush, COPLANAR_TOL, sliver_area(COPLANAR_TOL)).unwrap(),
        Some(found[0].area)
    );
}

#[test]
fn a_wedge_has_five_faces() {
    let w = Wedge::new(Frame::IDENTITY, Vec3::new(UNIT, UNIT, UNIT)).unwrap();
    assert_eq!(w.polyhedron().unwrap().faces().len(), 5);
}

#[test]
fn a_negative_sliver_is_an_error() {
    let parts = [cube(0.0, 0.0, 0.0), cube(0.0, UNIT, 0.0)];
    assert!(matches!(
        coplanar(&parts, COPLANAR_TOL, -UNIT),
        Err(PlanarError::InvalidValue { .. })
    ));
    assert!(matches!(
        coplanar_overlap(&parts[0], &parts[1], COPLANAR_TOL, -UNIT),
        Err(PlanarError::InvalidValue { .. })
    ));
    assert!((sliver_area(COPLANAR_TOL) - COPLANAR_TOL * COPLANAR_TOL).abs() < EPS);
}

#[test]
fn pairs_are_sorted_and_far_solids_untested() {
    let solids = [
        cube(40.0, 0.0, 0.0),
        cube(0.0, 0.0, 0.0),
        cube(40.0 + UNIT / 2.0, 0.0, 0.0),
        cube(UNIT / 2.0, 0.0, 90.0),
    ];
    let found = offenders(&solids);
    let pairs: Vec<(usize, usize)> = found.iter().map(|o| (o.i, o.j)).collect();
    assert_eq!(pairs, vec![(0, 2), (1, 3)]);
}
