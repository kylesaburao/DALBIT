//! Random convex and simple polygons at plan scale (thousands of studs out), from a fixed seed, against brute-force grid
//! sampling with the test's own crossing-number point test: areas agree within the sampling's boundary band, points
//! agree with `in_poly`, and clipping, the convex difference, triangulation, convex parts and offsets cover exactly
//! the samples they should, each sample in at most one piece.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec2;
use poly::convex::{clip_convex, convex_hull, is_convex};
use poly::difference::subtract_convex;
use poly::eps::MITRE_LIMIT;
use poly::locate::in_poly;
use poly::offset::offset_convex;
use poly::polygon::{area, signed_area};
use poly::triangulate::{convex_parts, triangulate};

const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
const SEED: u64 = 6_201;
const CASES: usize = 40;
/// Where the polygons stand: far out, as plan coordinates do.
const ORIGIN: Vec2 = Vec2::new(3_517.25, -2_208.5);
/// The polygons' reach about their centre, studs.
const SIZE: f64 = 20.0;
/// Samples per side of the grid over the polygons' box.
const GRID: usize = 120;
/// An offset grid's start, as a share of a step (off every round number).
const JITTER: f64 = 0.371_3;
/// Corners of the random polygons.
const CORNERS: usize = 14;
/// The relative slack on a sum of piece areas.
const AREA_REL: f64 = 1e-9;

struct Lcg(u64);

impl Lcg {
    fn next(&mut self) -> f64 {
        self.0 = self.0.wrapping_mul(LCG_MUL).wrapping_add(LCG_ADD);
        (self.0 >> 11) as f64 / (1u64 << 53) as f64
    }

    fn range(&mut self, lo: f64, hi: f64) -> f64 {
        lo + (hi - lo) * self.next()
    }

    fn convex(&mut self) -> Vec<Vec2> {
        let pts: Vec<Vec2> = (0..CORNERS)
            .map(|_| ORIGIN + Vec2::new(self.range(-SIZE, SIZE), self.range(-SIZE, SIZE)))
            .collect();
        convex_hull(&pts).unwrap()
    }

    /// A star-shaped simple polygon: sorted bearings, random radii.
    fn simple(&mut self) -> Vec<Vec2> {
        let mut angles: Vec<f64> = (0..CORNERS).map(|_| self.range(0.0, std::f64::consts::TAU)).collect();
        angles.sort_by(f64::total_cmp);
        angles
            .iter()
            .map(|a| ORIGIN + Vec2::new(a.cos(), a.sin()) * self.range(0.2 * SIZE, SIZE))
            .collect()
    }
}

/// The test's own point test: the crossing count along +x (the boundary falls either way).
fn inside(poly: &[Vec2], p: Vec2) -> bool {
    let mut c = false;
    for k in 0..poly.len() {
        let (a, b) = (poly[k], poly[(k + 1) % poly.len()]);
        if (a.y > p.y) != (b.y > p.y) && p.x < a.x + (p.y - a.y) * (b.x - a.x) / (b.y - a.y) {
            c = !c;
        }
    }
    c
}

/// The grid's samples over the box `ORIGIN +- reach`, and the area each stands for.
fn grid(reach: f64) -> (Vec<Vec2>, f64) {
    let step = 2.0 * reach / GRID as f64;
    let pts = (0..GRID)
        .flat_map(|i| {
            (0..GRID).map(move |j| {
                ORIGIN + Vec2::new(-reach + step * (i as f64 + JITTER), -reach + step * (j as f64 + JITTER))
            })
        })
        .collect();
    (pts, step * step)
}

fn perimeter(poly: &[Vec2]) -> f64 {
    (0..poly.len())
        .map(|k| (poly[(k + 1) % poly.len()] - poly[k]).length())
        .sum()
}

/// Asserts the samples in exactly one piece are those `want` says, none in two, and the pieces' areas sum to `total`.
fn check_cover(pieces: &[Vec<Vec2>], samples: &[Vec2], want: impl Fn(Vec2) -> bool, total: f64) {
    for p in samples {
        let count = pieces.iter().filter(|q| inside(q, *p)).count();
        assert!(count <= 1, "{p:?} in {count} pieces");
        assert_eq!(count == 1, want(*p), "cover disagrees at {p:?}");
    }
    let sum: f64 = pieces.iter().map(|q| area(q)).sum();
    assert!((sum - total).abs() <= AREA_REL * total.max(1.0), "{sum} vs {total}");
}

#[test]
fn areas_and_points_agree_with_sampling() {
    let mut rng = Lcg(SEED);
    let (samples, cell) = grid(SIZE);
    let step = cell.sqrt();
    for _ in 0..CASES {
        for poly in [rng.convex(), rng.simple()] {
            let mut count = 0usize;
            for p in &samples {
                let own = inside(&poly, *p);
                assert_eq!(in_poly(*p, &poly), own, "in_poly at {p:?}");
                count += usize::from(own);
            }
            let sampled = count as f64 * cell;
            assert!(
                (sampled - area(&poly)).abs() <= perimeter(&poly) * step,
                "{sampled} vs {}",
                area(&poly)
            );
        }
    }
}

#[test]
fn clip_and_difference_cover_their_samples() {
    let mut rng = Lcg(SEED + 1);
    let (samples, _) = grid(SIZE);
    for _ in 0..CASES {
        let (a, b) = (rng.convex(), rng.convex());
        let both = clip_convex(&a, &b);
        let shared = if both.len() >= 3 { area(&both) } else { 0.0 };
        if both.len() >= 3 {
            check_cover(&[both], &samples, |p| inside(&a, p) && inside(&b, p), shared);
        }
        let pieces = subtract_convex(&a, &b);
        assert!(pieces.iter().all(|q| is_convex(q, 1e-9) && signed_area(q) > 0.0));
        check_cover(
            &pieces,
            &samples,
            |p| inside(&a, p) && !inside(&b, p),
            area(&a) - shared,
        );
    }
}

#[test]
fn triangles_and_convex_parts_tile_simple_polygons() {
    let mut rng = Lcg(SEED + 2);
    let (samples, _) = grid(SIZE);
    for _ in 0..CASES {
        let poly = rng.simple();
        let tris: Vec<Vec<Vec2>> = triangulate(&poly).unwrap().iter().map(|t| t.to_vec()).collect();
        assert_eq!(
            tris,
            triangulate(&poly)
                .unwrap()
                .iter()
                .map(|t| t.to_vec())
                .collect::<Vec<_>>()
        );
        check_cover(&tris, &samples, |p| inside(&poly, p), area(&poly));
        let parts = convex_parts(&poly).unwrap();
        assert!(parts.len() <= tris.len());
        assert!(parts.iter().all(|q| is_convex(q, 1e-9)));
        check_cover(&parts, &samples, |p| inside(&poly, p), area(&poly));
    }
}

/// The distance from `p` to the segment `a`-`b` (the test's own).
fn seg_dist(p: Vec2, a: Vec2, b: Vec2) -> f64 {
    let e = b - a;
    let t = ((p - a).dot(e) / e.dot(e)).clamp(0.0, 1.0);
    (p - (a + e * t)).length()
}

#[test]
fn convex_offsets_hold_the_grown_polygon() {
    let mut rng = Lcg(SEED + 3);
    let d = 1.5;
    let (samples, _) = grid(SIZE + 2.0 * d);
    let mut checked = 0;
    for _ in 0..CASES {
        let poly = rng.convex();
        let Ok(out) = offset_convex(&poly, d, MITRE_LIMIT) else {
            continue;
        };
        checked += 1;
        let n = poly.len();
        for k in 0..n {
            let (a, b) = (poly[k], poly[(k + 1) % n]);
            let normal = Vec2::new(b.y - a.y, a.x - b.x) * (1.0 / (b - a).length());
            for q in [out[k], out[(k + 1) % n]] {
                assert!(((q - a).dot(normal) - d).abs() < 1e-9, "each side moved out by d");
            }
        }
        for p in &samples {
            let reach = (0..n)
                .map(|k| seg_dist(*p, poly[k], poly[(k + 1) % n]))
                .fold(f64::INFINITY, f64::min);
            if inside(&poly, *p) || reach < d - 1e-9 {
                assert!(inside(&out, *p), "the grown polygon holds everything within d");
            }
        }
    }
    assert!(
        checked > CASES / 2,
        "most random hulls offset within the mitre limit ({checked})"
    );
}
