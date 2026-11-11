//! The row frame: rows.md's transform against values from a standalone transcription of `seoul_rows._plan_points`
//! (run under `python3 -I`, not this crate), hand-derived single-axis turns, the plan-space closed form, the inverse
//! angles' round trip (matrices compared, plumb cases included) and the member and axes constructors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::frame::{rotation_angles, row_rotation};
use geom::solid::{Block, Wedge};
use geom::{Frame, Mat3, RowAngles, Vec3};

const EPS: f64 = 1e-12;

fn close(a: Vec3, b: Vec3) -> bool {
    a.distance(b) < 1e-9
}

fn angles(yaw: f64, pitch: f64, roll: f64) -> RowAngles {
    RowAngles { yaw, pitch, roll }
}

/// The row (10, -4, 7.5), yaw 30, pitch 20, roll 50, size (6, 2, 1).
fn sample_frame() -> Frame {
    Frame::from_row(Vec3::new(10.0, -4.0, 7.5), angles(30.0, 20.0, 50.0))
}

/// `seoul_rows.corners` of a box row (10, -4, 7.5, 6, 2, 1, yaw 30, pitch 20, roll 50), from the Python transcription.
const PY_BOX: [[f64; 3]; 8] = [
    [6.913997351556166, -4.597201295384427, 6.891774493638421],
    [8.010586828516681, -5.448539463607881, 5.452081872852513],
    [7.106627083387076, -5.370538398749844, 7.495797267193475],
    [8.203216560347592, -6.221876566973297, 6.056104646407567],
    [11.796783439652408, -1.7781234330267028, 8.943895353592433],
    [12.893372916612924, -2.629461601250157, 7.504202732806525],
    [11.989413171483319, -2.5514605363921183, 9.547918127147486],
    [13.086002648443834, -3.4027987046155723, 8.10822550636158],
];

/// The same row as a wedge: its full-height face's four corners, then the bottom edge's two.
const PY_WEDGE: [[f64; 3]; 6] = [
    [8.010586828516681, -5.448539463607881, 5.452081872852513],
    [8.203216560347592, -6.221876566973297, 6.056104646407567],
    [12.893372916612924, -2.629461601250157, 7.504202732806525],
    [13.086002648443834, -3.4027987046155723, 8.10822550636158],
    [6.913997351556166, -4.597201295384427, 6.891774493638421],
    [11.796783439652408, -1.7781234330267028, 8.943895353592433],
];

fn same_points(ours: &[Vec3], theirs: &[[f64; 3]]) {
    assert_eq!(ours.len(), theirs.len());
    for p in theirs {
        let p = Vec3::new(p[0], p[1], p[2]);
        assert!(ours.iter().any(|q| close(*q, p)), "missing corner {p:?} in {ours:?}");
    }
}

#[test]
fn corners_match_the_python_transform() {
    let size = Vec3::new(6.0, 2.0, 1.0);
    same_points(&Block::new(sample_frame(), size).unwrap().corners(), &PY_BOX);
    let wedge = Wedge::new(sample_frame(), size).unwrap().corners();
    same_points(&wedge, &PY_WEDGE);
    // The full-height face is the first four, the bottom edge the last two, as seoul_rows.corners lists them.
    same_points(&wedge[..4], &PY_WEDGE[..4]);
}

#[test]
fn local_axes_match_the_python_transform() {
    // _plan_points of Roblox's local X, Y (up) and Z: plan-local u, w and -v.
    let [u, v, w] = sample_frame().axes();
    assert!(close(
        u,
        Vec3::new(0.8137976813493738, 0.46984631039295416, 0.3420201433256687)
    ));
    assert!(close(
        w,
        Vec3::new(0.19262973183091175, -0.7733371033654155, 0.6040227735550537)
    ));
    assert!(close(
        -v,
        Vec3::new(0.5482947384802577, -0.42566908411172705, -0.7198463103929542)
    ));
}

#[test]
fn single_turns_by_hand() {
    let turn = |a: RowAngles, local: Vec3| Frame::from_row(Vec3::ZERO, a).direction_to_world(local);
    // Yaw turns counter-clockwise from plan +x toward +y.
    assert!(close(turn(angles(90.0, 0.0, 0.0), Vec3::X), Vec3::Y));
    // Positive pitch lifts the +u end.
    assert!(close(turn(angles(0.0, 90.0, 0.0), Vec3::X), Vec3::Z));
    assert!(close(
        turn(angles(0.0, 30.0, 0.0), Vec3::X),
        Vec3::new(3f64.sqrt() / 2.0, 0.0, 0.5)
    ));
    // Positive roll tips +v up toward +w, and +w toward -v.
    assert!(close(turn(angles(0.0, 0.0, 90.0), Vec3::Y), Vec3::Z));
    assert!(close(turn(angles(0.0, 0.0, 90.0), Vec3::Z), -Vec3::Y));
    // Yaw 90 then pitch 90: u straight up, v still pointing plan -x (yaw's turn of +v).
    assert!(close(turn(angles(90.0, 90.0, 0.0), Vec3::X), Vec3::Z));
    assert!(close(turn(angles(90.0, 90.0, 0.0), Vec3::Y), -Vec3::X));
}

#[test]
fn equals_the_plan_space_closed_form() {
    // Rz(yaw) * Ry(-pitch) * Rx(roll), written out by hand in plan space.
    for (yaw, pitch, roll) in [(30.0, 20.0, 50.0), (-135.0, 75.0, -10.0), (200.0, -45.0, 170.0)] {
        let (y, p, r) = (f64::to_radians(yaw), f64::to_radians(pitch), f64::to_radians(roll));
        let rz = Mat3 {
            rows: [[y.cos(), -y.sin(), 0.0], [y.sin(), y.cos(), 0.0], [0.0, 0.0, 1.0]],
        };
        let ry = Mat3 {
            rows: [[p.cos(), 0.0, -p.sin()], [0.0, 1.0, 0.0], [p.sin(), 0.0, p.cos()]],
        };
        let rx = Mat3 {
            rows: [[1.0, 0.0, 0.0], [0.0, r.cos(), -r.sin()], [0.0, r.sin(), r.cos()]],
        };
        let m = row_rotation(angles(yaw, pitch, roll));
        assert!(m.max_difference(&(rz * ry * rx)) < EPS);
        assert!((m.determinant() - 1.0).abs() < EPS);
    }
}

#[test]
fn angles_round_trip() {
    let mut cases = Vec::new();
    for yaw in [-170.0, -90.0, 0.0, 30.0, 135.0, 180.0, 300.0] {
        for pitch in [-90.0, -60.0, -1.0, 0.0, 45.0, 89.9, 90.0] {
            for roll in [-120.0, 0.0, 15.0, 90.0, 179.0] {
                cases.push(angles(yaw, pitch, roll));
            }
        }
    }
    for a in cases {
        let m = row_rotation(a);
        let back = rotation_angles(&m);
        assert!(row_rotation(back).max_difference(&m) < 1e-9, "{a:?} -> {back:?}");
        assert!(back.pitch.abs() <= 90.0 && back.yaw.abs() <= 180.0 && back.roll.abs() <= 180.0);
        if a.pitch.abs() == 90.0 {
            assert_eq!(back.yaw, 0.0, "a plumb axis takes yaw 0");
        }
    }
}

#[test]
fn points_directions_and_inverse() {
    let f = sample_frame();
    let p = Vec3::new(1.5, -2.0, 0.25);
    assert!(close(f.point_to_local(f.point_to_world(p)), p));
    assert!(close(f.direction_to_local(f.direction_to_world(p)), p));
    assert!(close(f.point_to_world(Vec3::ZERO), f.position));
    let id = f.compose(&f.inverse());
    assert!(id.rotation.max_difference(&Mat3::IDENTITY) < EPS && id.position.length() < 1e-9);
    assert!(close(f.inverse().point_to_world(f.point_to_world(p)), p));
}

#[test]
fn member_frames_as_the_row_writer() {
    // a (1, 2, 3) to b (4, 6, 15): run 5, rise 12, length 13; yaw atan2(4, 3), pitch atan2(12, 5).
    let (a, b) = (Vec3::new(1.0, 2.0, 3.0), Vec3::new(4.0, 6.0, 15.0));
    let (f, length) = Frame::from_member(a, b).unwrap();
    assert_eq!(length, 13.0);
    let r = f.row_angles();
    assert!((r.yaw - 53.13010235415598).abs() < 1e-9 && (r.pitch - 67.38013505195957).abs() < 1e-9);
    assert!(r.roll.abs() < 1e-9);
    assert!(close(f.point_to_world(Vec3::new(6.5, 0.0, 0.0)), b));
    assert!(close(f.point_to_world(Vec3::new(-6.5, 0.0, 0.0)), a));
    // A plumb member: yaw 0, pitch 90.
    let (up, _) = Frame::from_member(Vec3::ZERO, Vec3::new(0.0, 0.0, 4.0)).unwrap();
    let r = up.row_angles();
    assert_eq!((r.yaw, r.pitch), (0.0, 90.0));
    assert!(Frame::from_member(a, a).is_err());
    let block = Block::member(a, b, 0.5, 0.25).unwrap();
    assert_eq!(block.size(), Vec3::new(13.0, 0.5, 0.25));
}

#[test]
fn axes_frames_square_the_hint() {
    let f = Frame::from_axes(Vec3::ZERO, Vec3::new(2.0, 0.0, 0.0), Vec3::new(1.0, 0.0, 1.0)).unwrap();
    let [u, v, w] = f.axes();
    assert!(close(u, Vec3::X) && close(w, Vec3::Z) && close(v, Vec3::Y));
    assert!(Frame::from_axes(Vec3::ZERO, Vec3::X, Vec3::X).is_err());
    assert!(Frame::from_axes(Vec3::ZERO, Vec3::ZERO, Vec3::Z).is_err());
}
