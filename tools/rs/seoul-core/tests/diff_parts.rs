//! The diff report's adapter (`seoul_core::diff_parts`): a row becomes a `plandiff::Part` in the caller's element with
//! its shape mapped, its frame built from its centre and angles, and its finish key and flags kept. Run with
//! `cargo test -p seoul-core --test diff_parts`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::{Frame, Milli, RowAngles, Vec3};
use seoul_core::diff_parts::{part, shape, vec3};
use seoul_core::rows::{Finish, Flags, Part, Ref, Shape};

fn milli(v: [f64; 3]) -> [Milli; 3] {
    v.map(|x| Milli::from_f64(x).unwrap())
}

fn row(s: Shape) -> Part {
    Part {
        shape: s,
        centre: milli([10.0, -4.5, 2.25]),
        size: milli([4.0, 2.0, 1.0]),
        angles: milli([30.0, 0.0, 15.0]),
        finish: Finish::parse("P:Brass@-3").unwrap(),
        meta: 1,
        flags: Flags::parse("s").unwrap(),
        model: Ref::None,
    }
}

#[test]
fn every_shape_maps_to_its_solid_kind() {
    let pairs = [
        (Shape::Box, plandiff::Shape::Block),
        (Shape::Wedge, plandiff::Shape::Wedge),
        (Shape::Cyl, plandiff::Shape::Cylinder),
        (Shape::Ball, plandiff::Shape::Ball),
    ];
    for (s, want) in pairs {
        assert_eq!(shape(s), want);
        assert_eq!(part("e", &row(s)).shape, want);
    }
}

#[test]
fn a_row_keeps_its_frame_size_finish_and_flags_in_the_named_element() {
    let r = row(Shape::Box);
    let p = part("seoul.site.walk.GUST", &r);
    assert_eq!(p.element, "seoul.site.walk.GUST");
    assert_eq!(p.centre(), Vec3::new(10.0, -4.5, 2.25));
    assert_eq!(p.size, vec3(r.size));
    let angles = RowAngles {
        yaw: 30.0,
        pitch: 0.0,
        roll: 15.0,
    };
    assert_eq!(p.frame, Frame::from_row(Vec3::new(10.0, -4.5, 2.25), angles));
    assert_eq!((p.finish.as_str(), p.flags.as_str()), ("P:Brass@-3", "s"));
}
