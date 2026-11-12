//! The joint module's corner, turn and pad geometry on hand-built bars: a right-angle corner, a shallow mitre, a
//! parallel pair, the snap's threshold, the `BACK_SHARE` branch and each pad way.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::Vec3;
use seoul_roof::joint::corner::{caps, corner, pokes, snaps};
use seoul_roof::joint::mitre::{back, closers, first_way, pad, pad_ways, thick, wedge};
use seoul_roof::joint::turn::{TurnPiece, backs, reach_backs, straight};
use seoul_roof::joint::{BACK_SHARE, Bar, Fill, JointError, PAD_WAYS};
use support::{UP, dir, near, piece, rib, rules};

/// The design's parity tolerance (`docs/detail-notes/62/rust-roof.md` section 9: values within 1e-9).
const PARITY: f64 = 1e-9;
/// A piece's length in these tests.
const LEN: f64 = 10.0;

fn origin() -> Vec3 {
    Vec3::ZERO
}

/// A flat turn piece along `t`: width across `t x up`, depth up.
fn flat(t: Vec3) -> TurnPiece {
    TurnPiece {
        t,
        axes: [t.cross(UP), UP],
    }
}

#[test]
fn right_angle_corner() {
    let (sec, r) = (rib(), rules());
    let m = piece(Vec3::new(-LEN, 0.0, 0.0), origin(), sec);
    let n = piece(origin(), Vec3::new(0.0, LEN, 0.0), sec);
    assert!(!snaps(&m, &n, r.tol));
    let g = corner(&m, &n, r.tol, r.section).unwrap().unwrap();
    let hw = sec.w / 2.0;
    assert!(near(g.p, origin(), PARITY));
    assert!(near(g.o, Vec3::new(hw, -hw, 0.0), PARITY));
    assert!(near(g.i, Vec3::new(-hw, hw, 0.0), PARITY));
    assert!(near(g.u, Vec3::new(1.0, 0.0, 0.0), PARITY));
    assert!(near(g.i_m, Vec3::new(0.0, 1.0, 0.0), PARITY));
    assert!(near(g.normal, UP, PARITY));
    assert!((g.hw_m - hw).abs() <= PARITY);
    for e in g.ends {
        assert!((e.short + hw).abs() <= PARITY, "each end runs W/2 past I's line");
    }
    assert_eq!(g.points().len(), 2);
    assert!((g.gap(&[]).unwrap() - hw).abs() <= PARITY, "O stands W/2 off both");
    let (p_m, p_n, sine) = pokes(&g).unwrap();
    assert!((p_m + hw).abs() <= PARITY && (p_n + hw).abs() <= PARITY);
    assert!((sine - 1.0).abs() <= PARITY);
    assert_eq!(caps(&m, &n, r.tol, r.section).unwrap(), (0.0, 0.0));
    let (b1, b2) = backs(&flat(g.u), LEN, &flat(Vec3::new(0.0, 1.0, 0.0)), LEN, sec).unwrap();
    assert!((b1 - hw).abs() <= PARITY && (b2 - hw).abs() <= PARITY);
    let t = thick(&g).unwrap();
    assert!((t - sec.h).abs() <= PARITY);
    assert!(
        matches!(wedge(&g, t), Err(JointError::ZeroDivisor(_))),
        "M's outer line runs parallel to N's end plane, where the Python divides by zero"
    );
}

#[test]
fn shallow_mitre() {
    let (sec, r) = (rib(), rules());
    let turn = 20.0_f64;
    let d = dir(turn);
    let half = sec.w / 2.0;
    let b = half * (turn.to_radians() / 2.0).tan();
    let (back1, back2) = backs(&flat(dir(0.0)), LEN, &flat(d), LEN, sec).unwrap();
    assert!(
        (back1 - b).abs() <= PARITY && (back2 - b).abs() <= PARITY,
        "a flat mitre's back is W/2 tan(turn/2)"
    );
    let m = piece(Vec3::new(-LEN, 0.0, 0.0), Vec3::new(-b, 0.0, 0.0), sec);
    let n = piece(d * b, d * LEN, sec);
    let g = corner(&m, &n, r.tol, r.section).unwrap().unwrap();
    assert!(((g.i - g.p).dot(g.i_m) - g.hw_m).abs() <= PARITY, "I on M's inner face");
    let n_off = (g.i - g.p) - d * (g.i - g.p).dot(d);
    assert!((n_off.length() - half).abs() <= PARITY, "I on N's inner face");
    for e in g.ends {
        assert!(e.short.abs() <= PARITY, "each end plane passes through I");
    }
    let out = closers(&m, &n, &r, None, &[], first_way).unwrap();
    let w = out.first().expect("the mitre wedge");
    let g2 = corner(&n, &m, r.tol, r.section).unwrap().unwrap();
    assert!(
        near(w.ey, g.i_m, PARITY) || near(w.ey, g2.i_m, PARITY),
        "the wedge spans the end standing back"
    );
    assert!(
        (w.size[2] - sec.w).abs() <= PARITY,
        "the wedge reaches across the whole end"
    );
    assert!(
        (w.size[0] - sec.h).abs() <= PARITY,
        "the wedge is the rib's depth thick"
    );
    let fill = (b + half * turn.to_radians().sin()) / turn.to_radians().cos() + b;
    assert!(
        (w.size[1] - fill).abs() <= PARITY,
        "the wedge runs M's outer line to N's end plane"
    );
    let laid: Vec<Fill> = out.iter().map(|s| Fill::wedge(s.bar())).collect();
    assert!(g.gap(&laid).unwrap() <= r.tol, "the mitred turn closes under the gate");
    assert!((back(&g) - b).abs() <= PARITY);
}

#[test]
fn parallel_pair() {
    let (sec, r) = (rib(), rules());
    let m = piece(Vec3::new(-LEN, 0.0, 0.0), origin(), sec);
    let n = piece(origin(), Vec3::new(LEN, 0.0, 0.0), sec);
    assert!(snaps(&m, &n, r.tol));
    assert!(corner(&m, &n, r.tol, r.section).unwrap().is_none());
    assert_eq!(caps(&m, &n, r.tol, r.section).unwrap(), (0.0, 0.0));
    let x = flat(dir(0.0));
    assert!(reach_backs(&x, &x, sec).unwrap().is_none());
    assert_eq!(backs(&x, LEN, &x, LEN, sec).unwrap(), (0.0, 0.0));
    assert!(straight(&x, &x, sec, r.tol));
    assert!(closers(&m, &n, &r, None, &[], first_way).unwrap().is_empty());
}

#[test]
fn snap_threshold() {
    let (sec, r) = (rib(), rules());
    // The gate snaps where (W/2) sin <= tol (1 + cos), that is tan(turn/2) <= tol / (W/2).
    let at = 2.0 * (r.tol / (sec.w / 2.0)).atan();
    let share = 1.0 + PARITY.sqrt();
    for (turn, snapped) in [(at / share, true), (at * share, false)] {
        let m = piece(Vec3::new(-LEN, 0.0, 0.0), origin(), sec);
        let n = piece(origin(), dir(turn.to_degrees()) * LEN, sec);
        assert_eq!(snaps(&m, &n, r.tol), snapped, "turn {turn}");
        assert_eq!(
            straight(&flat(dir(0.0)), &flat(dir(turn.to_degrees())), sec, r.tol),
            snapped
        );
        assert_eq!(corner(&m, &n, r.tol, r.section).unwrap().is_none(), snapped);
    }
}

#[test]
fn back_share_takes_the_mean() {
    let sec = rib();
    let roll = 30.0_f64.to_radians();
    let t2 = dir(20.0);
    let across = t2.cross(UP);
    let rolled = TurnPiece {
        t: t2,
        axes: [
            across * roll.cos() + UP * roll.sin(),
            UP * roll.cos() - across * roll.sin(),
        ],
    };
    let (b1, b2) = reach_backs(&flat(dir(0.0)), &rolled, sec).unwrap().unwrap();
    assert!((b1 - b2).abs() > PARITY, "a rolled piece reaches further across");
    let long = backs(&flat(dir(0.0)), LEN, &rolled, LEN, sec).unwrap();
    assert_eq!(long, (b1, b2));
    let short = b1.max(b2) / BACK_SHARE * (1.0 - PARITY.sqrt());
    let (s1, s2) = backs(&flat(dir(0.0)), short, &rolled, short, sec).unwrap();
    assert_eq!(s1, s2);
    assert!((s1 - (b1 + b2) / 2.0).abs() <= PARITY);
}

/// A bar along x at the origin, its top at H/2.
fn plank() -> Bar {
    let sec = rib();
    piece(Vec3::new(-LEN / 2.0, 0.0, 0.0), Vec3::new(LEN / 2.0, 0.0, 0.0), sec)
}

#[test]
fn each_pad_way() {
    let (sec, r) = (rib(), rules());
    let b = plank();
    let rise = sec.w / 4.0;
    let p = Vec3::new(1.0, sec.w / 8.0, sec.h / 2.0 + rise);
    let ways = pad_ways(&b, p, r.pad_size, r.tol).unwrap();
    assert_eq!(ways.len(), PAD_WAYS);
    let x = Vec3::new(1.0, 0.0, 0.0);
    let z_axis = b.axes[2];
    let runs = [x, x * -1.0, z_axis, z_axis * -1.0];
    for (way, (s, run)) in ways.iter().zip(runs).enumerate() {
        assert_eq!(Some(*s), pad(&b, p, r.pad_size, r.tol, way).unwrap());
        assert!(near(s.ey, UP, PARITY), "way {way} stands up off the top");
        assert!(near(s.ex, run.cross(UP), PARITY));
        assert_eq!(s.size[..2], [r.pad_size, r.pad_size]);
        assert!((s.size[2] - rise).abs() <= PARITY, "way {way} reaches the point");
        let c = p + UP * (-rise / 2.0) + run * (r.pad_size / 2.0);
        assert!(near(s.c, c, PARITY), "way {way}'s centre");
        assert!(s.bar().dist_to(p, true).unwrap() <= PARITY, "way {way} holds the point");
        assert!(
            (s.c.z - s.size[2] / 2.0 - sec.h / 2.0).abs() <= PARITY,
            "way {way} stands on the top"
        );
    }
    let inside = Vec3::new(1.0, 0.0, sec.h / 2.0 + r.tol / 2.0);
    assert!(pad_ways(&b, inside, r.pad_size, r.tol).unwrap().is_empty());
    assert!(matches!(
        pad(&b, p, r.pad_size, r.tol, PAD_WAYS),
        Err(JointError::BadWay(_))
    ));
}

#[test]
fn pad_wedge_solid_matches_the_gate() {
    let (sec, r) = (rib(), rules());
    let b = plank();
    let p = Vec3::new(1.0, 0.0, sec.h / 2.0 + sec.w / 4.0);
    let s = pad(&b, p, r.pad_size, r.tol, 0).unwrap().unwrap();
    let geom::Solid::Wedge(w) = s.wedge_solid().unwrap() else {
        panic!("a pad is a wedge");
    };
    for c in w.corners() {
        assert!(
            s.bar().dist_to(c, true).unwrap() <= PARITY,
            "every corner lies on the gate's wedge"
        );
    }
    let past = s.c + s.ey * (s.size[2] / 2.0) - s.ex.cross(s.ey) * (s.size[1] / 2.0);
    assert!(
        s.bar().dist_to(past, true).unwrap() > PARITY,
        "the slope's far top edge is off the wedge"
    );
}
