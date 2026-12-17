//! cut_panel by hand (a box keep-out through a board, one missing its slab, one flush on its face, a cylinder's
//! conservative stand-in, small pieces dropped and reported) and at arbitrary turns, checked independently of its
//! footprint: for turned panels against turned block and prism keep-outs from a fixed seed, a thin column through the
//! panel's shrunk slab at a sample inside a kept piece is apart from every keep-out (GJK distance above 0), and one at a
//! panel sample in no piece meets one (distance 0). The kept, dropped and removed areas add up to the panel's.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::gjk::distance;
use geom::solid::{Block, Cylinder, Prism};
use geom::{Frame, RowAngles, Solid, Vec2, Vec3};
use planar::{Panel, PlanarError, cut_panel, footprint};
use poly::PolyError;
use poly::convex::clip_convex;
use poly::polygon::area;

const EPS: f64 = 1e-9;
const TOL: f64 = 1e-3;
const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
const SEED: u64 = 6_202;
const CASES: usize = 40;
const SAMPLES: usize = 30;
/// The test column's width, and how far a sample must stand from a piece's or footprint's side to be classed.
const THIN: f64 = 1e-5;
const MARGIN: f64 = 1e-3;
/// Where the cases stand: far out, as plan coordinates do.
const ORIGIN: Vec3 = Vec3::new(2_731.5, -1_804.25, 612.0);

fn v(x: f64, y: f64) -> Vec2 {
    Vec2::new(x, y)
}

fn board(frame: Frame) -> Panel {
    Panel::new(frame, &[v(-5.0, -0.5), v(5.0, -0.5), v(5.0, 0.5), v(-5.0, 0.5)], 0.2).unwrap()
}

fn block_at(p: Vec3, size: Vec3) -> Solid {
    Solid::Block(Block::new(Frame::IDENTITY.moved_to(p), size).unwrap())
}

#[test]
fn box_through_a_board() {
    let panel = board(Frame::IDENTITY.moved_to(ORIGIN));
    let k = block_at(ORIGIN + Vec3::new(1.0, 0.0, 0.0), Vec3::new(2.0, 3.0, 3.0));
    let cut = cut_panel(&panel, std::slice::from_ref(&k), 0.0, TOL).unwrap();
    let areas: Vec<f64> = cut.kept.iter().map(|p| p.area).collect();
    assert_eq!(areas.len(), 2);
    assert!(
        (areas[0] - 3.0).abs() < EPS && (areas[1] - 5.0).abs() < EPS,
        "{areas:?}"
    );
    assert!(cut.dropped.is_empty());
    assert_eq!(cut.footprints.len(), 1);
    assert_eq!(cut.footprints[0].keepout, 0);
    let small = cut_panel(&panel, &[k], 4.0, TOL).unwrap();
    assert_eq!(small.kept.len(), 1);
    assert_eq!(small.dropped.len(), 1, "the 3-square piece is dropped and reported");
    assert!((small.dropped[0].area - 3.0).abs() < EPS);
    let solid = panel.piece_solid(&small.kept[0].polygon).unwrap();
    let b = solid.aabb().unwrap();
    assert!((b.size().x - 5.0).abs() < EPS && (b.size().z - 0.2).abs() < EPS);
}

#[test]
fn missing_flush_and_shallow_keep_outs() {
    let panel = board(Frame::IDENTITY.moved_to(ORIGIN));
    let above = block_at(ORIGIN + Vec3::new(0.0, 0.0, 1.0), Vec3::new(2.0, 3.0, 1.0));
    let cut = cut_panel(&panel, &[above], 0.0, TOL).unwrap();
    assert!(cut.footprints.is_empty() && cut.kept.len() == 1 && (cut.kept[0].area - 10.0).abs() < EPS);
    // its bottom face on the board's top face: within the tolerance, no cut
    let flush = block_at(ORIGIN + Vec3::new(0.0, 0.0, 0.6), Vec3::new(2.0, 3.0, 1.0));
    assert!(cut_panel(&panel, &[flush], 0.0, TOL).unwrap().footprints.is_empty());
    // 0.05 into the board: cut
    let shallow = block_at(ORIGIN + Vec3::new(0.0, 0.0, 0.55), Vec3::new(2.0, 3.0, 1.0));
    let cut = cut_panel(&panel, &[shallow], 0.0, TOL).unwrap();
    assert_eq!(cut.kept.len(), 2);
    assert!((cut.kept.iter().map(|p| p.area).sum::<f64>() - 8.0).abs() < EPS);
    // far away in plan: its box misses the panel's
    let far = block_at(ORIGIN + Vec3::new(40.0, 0.0, 0.0), Vec3::new(2.0, 3.0, 3.0));
    assert!(cut_panel(&panel, &[far], 0.0, TOL).unwrap().footprints.is_empty());
}

#[test]
fn cylinder_cut_is_conservative() {
    let panel = Panel::new(
        Frame::IDENTITY.moved_to(ORIGIN),
        &[v(-5.0, -5.0), v(5.0, -5.0), v(5.0, 5.0), v(-5.0, 5.0)],
        0.2,
    )
    .unwrap();
    // an upright cylinder of radius 1 (its axis, local u, turned to plan z)
    let up = Frame::from_axes(ORIGIN, Vec3::Z, Vec3::X).unwrap();
    let k = Solid::Cylinder(Cylinder::new(up, 4.0, 1.0).unwrap());
    let f = footprint(&panel, &k, TOL).unwrap().unwrap();
    for i in 0..64 {
        let a = std::f64::consts::TAU * f64::from(i) / 64.0;
        let p = v(a.cos(), a.sin());
        assert!(poly::locate::in_poly(p, &f), "the circle lies in its footprint");
    }
    let cut = cut_panel(&panel, &[k], 0.0, TOL).unwrap();
    let kept: f64 = cut.kept.iter().map(|p| p.area).sum();
    assert!(kept < 100.0 - std::f64::consts::PI && (kept + area(&f) - 100.0).abs() < EPS);
}

#[test]
fn bad_input_is_an_error() {
    let panel = board(Frame::IDENTITY);
    assert!(matches!(
        cut_panel(&panel, &[], -1.0, TOL),
        Err(PlanarError::InvalidValue { .. })
    ));
    assert!(matches!(
        cut_panel(&panel, &[], 0.0, f64::NAN),
        Err(PlanarError::InvalidValue { .. })
    ));
    let notch = [v(0.0, 0.0), v(4.0, 0.0), v(2.0, 1.0), v(4.0, 4.0), v(0.0, 4.0)];
    assert!(matches!(
        Panel::new(Frame::IDENTITY, &notch, 0.2),
        Err(PlanarError::Poly(PolyError::NotConvex { .. }))
    ));
    assert!(matches!(
        Panel::new(Frame::IDENTITY, &notch[..3], 0.0),
        Err(PlanarError::InvalidValue { .. })
    ));
}

struct Lcg(u64);

impl Lcg {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(LCG_MUL).wrapping_add(LCG_ADD);
        (self.0 >> 11) as f64 / (1u64 << 53) as f64
    }

    fn range(&mut self, lo: f64, hi: f64) -> f64 {
        lo + (hi - lo) * self.next()
    }

    fn angles(&mut self) -> RowAngles {
        RowAngles {
            yaw: self.range(-180.0, 180.0),
            pitch: self.range(-90.0, 90.0),
            roll: self.range(-180.0, 180.0),
        }
    }
}

/// The least distance from `p` to the polygon's sides.
fn side_distance(poly: &[Vec2], p: Vec2) -> f64 {
    (0..poly.len())
        .map(|k| {
            let (a, b) = (poly[k], poly[(k + 1) % poly.len()]);
            let e = b - a;
            let t = ((p - a).dot(e) / e.dot(e)).clamp(0.0, 1.0);
            (p - (a + e * t)).length()
        })
        .fold(f64::INFINITY, f64::min)
}

fn inside(poly: &[Vec2], p: Vec2) -> bool {
    (0..poly.len()).all(|k| (poly[(k + 1) % poly.len()] - poly[k]).cross(p - poly[k]) > 0.0)
}

#[test]
fn turned_panels_against_turned_blocks_and_prisms() {
    let mut rng = Lcg(SEED);
    let (mut kept_checked, mut removed_checked) = (0, 0);
    for case in 0..CASES {
        let frame = Frame::from_row(ORIGIN, rng.angles());
        let (hx, hy) = (rng.range(1.0, 4.0), rng.range(0.3, 2.0));
        let panel = Panel::new(
            frame,
            &[v(-hx, -hy), v(hx, -hy), v(hx, hy), v(-hx, hy)],
            rng.range(0.05, 0.5),
        )
        .unwrap();
        let at = frame.point_to_world(Vec3::new(rng.range(-hx, hx), rng.range(-hy, hy), rng.range(-0.3, 0.3)));
        let size = Vec3::new(rng.range(0.3, 2.0), rng.range(0.3, 2.0), rng.range(0.3, 2.0));
        let k = if case % 2 == 0 {
            Solid::Block(Block::new(Frame::from_row(at, rng.angles()), size).unwrap())
        } else {
            let hex: Vec<Vec2> = (0..6)
                .map(|i| {
                    let a = std::f64::consts::TAU * f64::from(i) / 6.0 + 0.3;
                    at.plan() + Vec2::new(a.cos(), a.sin()) * size.x
                })
                .collect();
            Solid::Prism(Prism::new(&hex, at.z - size.z, at.z + size.z).unwrap())
        };
        let cut = cut_panel(&panel, std::slice::from_ref(&k), 0.0, TOL).unwrap();
        let removed = cut.footprints.first().map_or(0.0, |f| {
            let both = clip_convex(panel.polygon(), &f.polygon);
            if both.len() >= 3 { area(&both) } else { 0.0 }
        });
        let total: f64 = cut.kept.iter().chain(&cut.dropped).map(|p| p.area).sum();
        assert!((total + removed - area(panel.polygon())).abs() < 1e-9, "areas add up");
        let half = 0.5 * panel.thickness() - TOL;
        for _ in 0..SAMPLES {
            let p = v(rng.range(-hx, hx), rng.range(-hy, hy));
            let near_side = cut.kept.iter().any(|q| side_distance(&q.polygon, p) < MARGIN)
                || cut.footprints.iter().any(|f| side_distance(&f.polygon, p) < MARGIN);
            if near_side {
                continue;
            }
            let centre = frame.point_to_world(Vec3::new(p.x, p.y, 0.0));
            let column = Solid::Block(Block::new(frame.moved_to(centre), Vec3::new(THIN, THIN, 2.0 * half)).unwrap());
            let d = distance(&column, &k).unwrap();
            if cut.kept.iter().any(|q| inside(&q.polygon, p)) {
                assert!(d > 0.0, "a kept sample's column is clear of the keep-out ({d})");
                kept_checked += 1;
            } else {
                assert!(d == 0.0, "a removed sample's column meets the keep-out ({d})");
                removed_checked += 1;
            }
        }
    }
    assert!(
        kept_checked >= CASES * SAMPLES / 2 && removed_checked >= 2 * CASES,
        "{kept_checked} kept, {removed_checked} removed samples"
    );
}

#[test]
fn contact_at_tolerance_keeps_the_face_but_crossings_cut() {
    let panel = Panel::new(Frame::IDENTITY, &[v(-2., -2.), v(2., -2.), v(2., 2.), v(-2., 2.)], 2.).unwrap();
    // Binary fractions make exact contact independent of decimal rounding.
    for (depth, tol, expected) in [
        (0., 0., 16.),
        (0.0625, 0.125, 16.),
        (0.125, 0.125, 16.),
        (0.25, 0.125, 12.),
        (1., 1., 16.),
        (1.5, 1., 12.),
    ] {
        for side in [-1., 1.] {
            let block = block_at(Vec3::new(0., 0., side * (1.5 - depth)), Vec3::new(2., 2., 1.));
            let cut = cut_panel(&panel, &[block], 0., tol).unwrap();
            let area: f64 = cut.kept.iter().map(|p| p.area).sum();
            assert!((area - expected).abs() < EPS, "depth {depth}, tolerance {tol}: {area}");
        }
    }
}
