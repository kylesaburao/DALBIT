//! NEEDLE's fin law: the width piecewise constant per course, the reach's zero, and the outline either side of each.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::Vec2;
use seoul_core::facts::stone::{Proud, ProudKind, ProudLaw};
use seoul_towerkit::law::outlines;
use seoul_towerkit::needle::{
    COURSES, FIN_THICK, course_at, fin_normal, fin_outline, fin_reach, fin_tip, taper_at, width_at,
};
use support::near;

/// The outline's tip distance from the centre along the fin's normal (the middle of its outer edge).
fn tip_distance(o: &[Vec2], centre: Vec2) -> f64 {
    let mid = Vec2::new((o[1].x + o[2].x) / 2.0, (o[1].y + o[2].y) / 2.0);
    (mid - centre).length()
}

#[test]
fn width_is_constant_per_course_and_steps_at_each_boundary() {
    for (i, c) in COURSES.iter().enumerate() {
        let mid = (c.0 + c.1) / 2.0;
        assert_eq!(course_at(c.0), i);
        assert_eq!(width_at(c.0), taper_at(mid));
        assert_eq!(width_at(c.1 - 1e-9), taper_at(mid));
    }
    // A boundary belongs to the course above; a gap to the course over it; above the top, the top course.
    assert_eq!(course_at(144.0), 1);
    assert_eq!(width_at(730.0), width_at(750.0));
    assert_eq!(course_at(3500.0), COURSES.len() - 1);
    assert!(width_at(143.999) > width_at(144.0));
}

#[test]
fn the_tip_follows_the_fin_line_and_holds_the_face_past_its_zero() {
    let centre = Vec2::new(10.0, -20.0);
    let k = 3;
    // Where the reach is positive the tip is the fin's line; continuous across a course boundary.
    for z in [0.0, 143.5, 144.0, 1399.5] {
        assert!(fin_reach(k, z).unwrap() > 0.0);
        let o = fin_outline(centre, 0.0, k, z).unwrap();
        assert!(near(tip_distance(&o, centre), fin_tip(k, z).unwrap()), "z {z}");
    }
    // Past the reach's zero (1399.67 in course 9) the tip stands on the course's face: max(0, reach).
    for z in [1399.9, 1400.0, 1469.9] {
        assert!(fin_reach(k, z).unwrap() < 0.0);
        let o = fin_outline(centre, 0.0, k, z).unwrap();
        assert!(near(tip_distance(&o, centre), width_at(z) / 2.0), "z {z}");
    }
    // The gap over course 9 belongs to course 10, narrower than the fin's line there: the fin starts again past it.
    let at = fin_outline(centre, 0.0, k, 1470.0).unwrap();
    assert!(fin_reach(k, 1470.0).unwrap() > 0.0);
    assert!(near(tip_distance(&at, centre), fin_tip(k, 1470.0).unwrap()));
    assert!(tip_distance(&at, centre) < width_at(1469.9) / 2.0);
    // FIN_THICK across.
    assert!(near((at[0] - at[3]).length(), FIN_THICK));
}

#[test]
fn the_fins_turn_clockwise_from_the_drum_side() {
    let n0 = fin_normal(0, 0.0);
    assert!(near(n0.x, -1.0) && near(n0.y, 0.0));
    let n1 = fin_normal(1, 0.0);
    assert!(near(n1.x, 0.0) && near(n1.y, 1.0));
    assert!(fin_outline(Vec2::ZERO, 0.0, 4, 0.0).is_err());
}

#[test]
fn the_law_evaluates_per_height_and_fixed_ignores_z() {
    let fin = Proud {
        kind: ProudKind::Fin,
        z0: 67.0,
        z1: 2600.0,
        law: ProudLaw::NeedleFin {
            centre: Vec2::new(1.0, 2.0),
            bearing: 30.0,
            k: 0,
        },
    };
    for z in [80.0, 143.9, 144.0, 170.0] {
        assert_eq!(
            outlines(&fin, z).unwrap(),
            vec![fin_outline(Vec2::new(1.0, 2.0), 30.0, 0, z).unwrap()]
        );
    }
    let collar = support::fixed(ProudKind::Collar, 0.0, 67.0, vec![support::rect(0.0, 0.0, 5.0, 5.0)]);
    assert_eq!(outlines(&collar, 0.0).unwrap(), outlines(&collar, 66.9).unwrap());
    assert_eq!(outlines(&collar, 0.0).unwrap(), outlines(&collar, 500.0).unwrap());
}
