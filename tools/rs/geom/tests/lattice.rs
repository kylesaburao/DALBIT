//! The output lattice: rounding, conversion back, the shortest-decimal text and the range errors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::lattice::{LATTICE_MAX, MILLI, snap, snap_frame};
use geom::{Frame, GeomError, LatticeFrame, LatticeVec3, Milli, RowAngles, Vec3};

fn text(v: f64) -> String {
    Milli::from_f64(v).unwrap().to_string()
}

#[test]
fn rounds_to_thousandths() {
    assert_eq!(MILLI, 1000);
    assert_eq!(Milli::from_f64(12.5).unwrap(), Milli(12_500));
    assert_eq!(Milli::from_f64(0.0012).unwrap(), Milli(1));
    assert_eq!(Milli::from_f64(-3.0004).unwrap(), Milli(-3_000));
    assert_eq!(Milli::from_f64(1.23456).unwrap(), Milli(1_235));
}

#[test]
fn ties_round_as_python_rounds_the_binary_value() {
    // python3 -I -c 'print(round(0.0025, 3), round(-0.0025, 3), round(1.0005, 3), round(-1.0005, 3),
    //   round(0.0625, 3), round(-0.0625, 3), round(0.1875, 3))'
    // 0.0025's double lies just above the tie: 0.003.
    assert_eq!(Milli::from_f64(0.0025).unwrap(), Milli(3));
    assert_eq!(Milli::from_f64(-0.0025).unwrap(), Milli(-3));
    // 1.0005's double lies just below the tie (1.0005 * 1000 is 1000.5 in f64, but the value written is 1.0).
    assert_eq!(Milli::from_f64(1.0005).unwrap(), Milli(1_000));
    assert_eq!(Milli::from_f64(-1.0005).unwrap(), Milli(-1_000));
    // 0.0625 and 0.1875 are exact ties: half to even.
    assert_eq!(Milli::from_f64(0.0625).unwrap(), Milli(62));
    assert_eq!(Milli::from_f64(-0.0625).unwrap(), Milli(-62));
    assert_eq!(Milli::from_f64(0.1875).unwrap(), Milli(188));
}

#[test]
fn reads_back_as_the_parsed_decimal() {
    assert_eq!(Milli(12_345).to_f64(), 12.345);
    assert_eq!(Milli(-1).to_f64(), -0.001);
    assert_eq!(Milli(7).to_f64(), "0.007".parse::<f64>().unwrap());
    assert_eq!(snap(0.1 + 0.2).unwrap(), 0.3);
}

#[test]
fn display_is_the_shortest_decimal() {
    assert_eq!(text(12.5), "12.5");
    assert_eq!(text(0.001), "0.001");
    assert_eq!(text(-3.0), "-3");
    assert_eq!(text(0.0), "0");
    assert_eq!(text(-0.0), "0");
    assert_eq!(text(-0.0004), "0", "a value rounding to zero is never -0");
    assert_eq!(Milli(-500).to_string(), "-0.5");
    assert_eq!(Milli(1_020).to_string(), "1.02");
    assert_eq!(Milli(-12_345_678).to_string(), "-12345.678");
}

#[test]
fn range_and_finiteness_errors() {
    assert!(matches!(Milli::from_f64(f64::NAN), Err(GeomError::NonFinite { .. })));
    assert!(matches!(
        Milli::from_f64(f64::INFINITY),
        Err(GeomError::NonFinite { .. })
    ));
    assert!(matches!(Milli::from_f64(1e20), Err(GeomError::LatticeRange { .. })));
    for count in [LATTICE_MAX, -LATTICE_MAX, LATTICE_MAX - 1, 123_456_789_012_345] {
        assert_eq!(
            Milli::from_f64(Milli(count).to_f64()).unwrap(),
            Milli(count),
            "{count} round trip"
        );
    }
}

#[test]
fn vectors_and_frames_on_the_lattice() {
    let v = LatticeVec3::from_vec3(Vec3::new(1.00049, -2.0, 5.4316)).unwrap();
    assert_eq!(
        v,
        LatticeVec3 {
            x: Milli(1_000),
            y: Milli(-2_000),
            z: Milli(5_432)
        }
    );
    assert_eq!(v.to_vec3(), Vec3::new(1.0, -2.0, 5.432));
    let angles = RowAngles {
        yaw: 30.00041,
        pitch: -12.5,
        roll: 0.0,
    };
    let frame = Frame::from_row(Vec3::new(10.0004, 0.0, -5.0), angles);
    let on = LatticeFrame::from_frame(&frame).unwrap();
    assert_eq!((on.yaw, on.pitch, on.roll), (Milli(30_000), Milli(-12_500), Milli(0)));
    assert_eq!(on.position.x, Milli(10_000));
    let snapped = snap_frame(&frame).unwrap();
    assert_eq!(snapped, on.to_frame());
    assert_eq!(snapped.position, Vec3::new(10.0, 0.0, -5.0));
}
