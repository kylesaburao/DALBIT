//! The deck's rules on hand-built cases (package P16): the pieces' exact decomposition (design row C2), the window's
//! closed form (C3), the run's evened lifts (C7), the cover's one-pass outline (C1) and its slot assertion (C8).
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

mod deck;

use geom::solid::Prism;
use geom::{Solid, Vec2, Vec3};
use keepout::{Clearance, KeepOut};
use seoul_roof::deck::bays::Bay;
use seoul_roof::deck::board::{BoardFrame, Joint};
use seoul_roof::deck::consts::{DeckRules, PASS_FAN};
use seoul_roof::deck::cover::{CoverPoint, Face2, outline, slot_clear};
use seoul_roof::deck::joints::even;
use seoul_roof::deck::pieces::{Piece, Pieces, pieces, trapezoid};
use seoul_roof::deck::window::window;
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{SLOT, class, row};

/// Float rounding over a sum of a few areas, relative.
const ROUNDING: f64 = 1e-12;

fn area(p: &Piece) -> f64 {
    match *p {
        Piece::Box { ls, lw, .. } => ls * lw,
        Piece::Wedge { corner, a, b } => 0.5 * (a - corner).length() * (b - corner).length(),
    }
}

fn polygon_area(pts: &[Vec2]) -> f64 {
    let n = pts.len();
    (0..n).map(|i| pts[i].cross(pts[(i + 1) % n])).sum::<f64>() / 2.0
}

fn wedges(ps: &Pieces) -> usize {
    ps.pieces.iter().filter(|p| matches!(p, Piece::Wedge { .. })).count()
}

fn right(p: &Piece) -> bool {
    match *p {
        Piece::Box { .. } => true,
        Piece::Wedge { corner, a, b } => {
            ((a - corner).dot(b - corner)).abs() <= ROUNDING * (a - corner).length() * (b - corner).length()
        }
    }
}

#[test]
fn a_trapezoid_with_no_box_is_at_most_four_right_wedges_of_its_area() {
    let rules = deck::rules();
    let mut out = Pieces::default();
    trapezoid(0.0, 1.0, (0.0, 3.0), (1.0, 4.0), rules.slice_min(), &mut out);
    let got: f64 = out.pieces.iter().map(area).sum();
    assert!(
        wedges(&out) <= 4 && out.pieces.len() == wedges(&out),
        "{:?}",
        out.pieces
    );
    assert!((got - 1.0).abs() <= ROUNDING, "{got}");
    assert!(out.pieces.iter().all(right));
}

#[test]
fn a_region_is_its_pieces_exactly() {
    let rules = deck::rules();
    for region in [
        vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(10.0, 0.5),
            Vec2::new(10.0, 2.0),
            Vec2::new(0.5, 1.5),
        ],
        vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(1.0, 3.0),
            Vec2::new(1.0, 4.0),
            Vec2::new(0.0, 1.0),
        ],
        vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(6.0, 0.0),
            Vec2::new(6.0, 1.0),
            Vec2::new(3.0, 1.0),
            Vec2::new(3.0, 2.0),
            Vec2::new(0.0, 2.0),
        ],
    ] {
        let ps = pieces(&region, &rules);
        let got: f64 = ps.pieces.iter().map(area).sum();
        let want = polygon_area(&region);
        assert!((got - want).abs() <= ROUNDING * want, "{got} {want} {:?}", ps.pieces);
        assert!(ps.pieces.iter().all(right));
        assert_eq!(ps.dropped, 0);
    }
}

/// A frame on the plan at the origin: s along x, w along y, h up.
fn flat() -> BoardFrame {
    BoardFrame {
        o: Vec3::ZERO,
        t: Vec3::X,
        b: Vec3::Y,
        n: Vec3::Z,
    }
}

fn bay(sides: [Face2; 2]) -> Bay {
    Bay {
        lobe: 0,
        pass: PASS_FAN,
        index: 0,
        mid: Vec2::ZERO,
        axis: Vec2::new(1.0, 0.0),
        sides,
        taper: 0.0,
        poly: Vec::new(),
    }
}

/// Whether the window's corners at both heights hold every bound (each side `SEAM_W / 2` in, each joint behind).
fn holds(win: (f64, f64, f64, f64), b: &Bay, ends: &[Option<Joint>; 2], hs: (f64, f64), rules: &DeckRules) -> bool {
    let fr = flat();
    let tol = 1e-9;
    let mut ok = true;
    for s in [win.0, win.1] {
        for w in [win.2, win.3] {
            for h in [hs.0, hs.1] {
                let x = fr.at(s, w, h);
                for f in &b.sides {
                    ok &= f.depth(x.plan()) >= rules.seam_w / 2.0 - tol;
                }
                if let Some(j) = &ends[0] {
                    ok &= j.m.dot(x - j.q) >= -tol;
                }
                if let Some(j) = &ends[1] {
                    ok &= j.m.dot(x - j.q) <= tol;
                }
            }
        }
    }
    ok
}

#[test]
fn the_window_is_the_closed_form_and_holds_every_bound() {
    let rules = deck::rules();
    let lean = |deg: f64| Vec2::new(deg.to_radians().cos(), deg.to_radians().sin());
    let sides = [
        Face2 {
            m: lean(93.0),
            q: Vec2::new(0.0, -1.0),
        },
        Face2 {
            m: lean(-95.0),
            q: Vec2::new(0.0, 1.0),
        },
    ];
    let b = bay(sides);
    let cov = vec![
        Vec2::new(-20.0, -5.0),
        Vec2::new(20.0, -5.0),
        Vec2::new(20.0, 5.0),
        Vec2::new(-20.0, 5.0),
    ];
    let m0 = Vec3::new(1.0, 0.1, 0.05).normalise().unwrap();
    let m1 = Vec3::new(1.0, -0.08, 0.03).normalise().unwrap();
    let ends = [
        Some(Joint {
            q: Vec3::new(-6.0, 0.0, 0.0),
            m: m0,
        }),
        Some(Joint {
            q: Vec3::new(7.0, 0.0, 0.0),
            m: m1,
        }),
    ];
    let hs = (0.0, 0.14);
    for even_sides in [false, true] {
        let w = window(&flat(), &b, &cov, &ends, hs, even_sides, &rules);
        println!("even {even_sides}: {w:?}");
        assert!(w.exact);
        assert!(holds((w.s0, w.s1, w.w0, w.w1), &b, &ends, hs, &rules));
        if even_sides {
            assert!((w.w0 + w.w1).abs() <= 1e-12);
        }
    }
}

#[test]
fn lifts_step_by_at_most_the_step() {
    let got = even(&[0.0, 0.5, 0.0, 0.0], 0.1);
    let want = [0.4, 0.5, 0.4, 0.3];
    for (g, w) in got.iter().zip(want) {
        assert!((g - w).abs() <= ROUNDING, "{got:?}");
    }
}

fn face(a: Vec2, b: Vec2) -> Face2 {
    let d = (b - a).normalise().unwrap();
    Face2 { m: d.perp(), q: a }
}

#[test]
fn a_face_running_backward_is_left_out_in_one_pass() {
    let (a, b, c, d) = (
        Vec2::new(0.0, 0.0),
        Vec2::new(10.0, 0.0),
        Vec2::new(10.0, 10.0),
        Vec2::new(0.0, 10.0),
    );
    // A short face 0.5 in across the bottom-right corner, whose neighbours' lines meet outside it: it runs backward.
    let cut = Face2 {
        m: Vec2::new(-1.0, 1.0).normalise().unwrap(),
        q: Vec2::new(10.0, 0.0) + Vec2::new(-1.0, 1.0).normalise().unwrap() * -0.5,
    };
    let got = outline(&[face(a, b), cut, face(b, c), face(c, d), face(d, a)]).unwrap();
    assert_eq!(got.len(), 4, "{got:?}");
    for (g, w) in got.iter().zip([a, b, c, d]) {
        assert!((g.p - w).length() <= 1e-12, "{got:?}");
    }
}

#[test]
fn a_slot_reaching_into_the_cover_fails_at_source() {
    let cover: Vec<CoverPoint> = [
        Vec2::new(0.0, 0.0),
        Vec2::new(10.0, 0.0),
        Vec2::new(10.0, 10.0),
        Vec2::new(0.0, 10.0),
    ]
    .into_iter()
    .map(|p| CoverPoint { p, face: None })
    .collect();
    let slot = |x: f64, z0: f64| {
        let poly = [
            Vec2::new(x, 2.0),
            Vec2::new(x + 3.0, 2.0),
            Vec2::new(x + 3.0, 4.0),
            Vec2::new(x, 4.0),
        ];
        KeepOut::inflated(
            ids::roof("slot", "GUST").unwrap(),
            class(SLOT).unwrap(),
            &Solid::Prism(Prism::new(&poly, z0, z0 + 5.0).unwrap()),
            Clearance::new(row(SLOT).unwrap().clearance, 0.0).unwrap(),
        )
        .unwrap()
    };
    assert!(slot_clear(&cover, &[slot(8.0, 0.0)], (1.0, 2.0)).is_err());
    assert!(slot_clear(&cover, &[slot(10.08, 0.0)], (1.0, 2.0)).is_ok());
    assert!(slot_clear(&cover, &[slot(8.0, 10.0)], (1.0, 2.0)).is_ok());
}
