//! The lowering's families on synthetic pieces: each piece's faces are covered by its parts' faces within 0.01 stud
//! (points sampled on every face, each within 0.01 of the parts' surface and never deeper inside a part), no part is
//! thinner than the study's thinnest or longer than Roblox allows, and each rule's part count. The parts are read as
//! they ship: written by `seoul_core`'s row writer (on the lattice) and placed by its `corners`.
//!
//! Run: `cargo test -p seoul-facades --test lower_cover` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use seoul_core::ElementId as RowsElement;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::geometry::corners;
use seoul_core::rows::{ElementWriter, Part, Ref};
use seoul_facades::lower::limits::{MAX_PART, MIN_THICKNESS};
use seoul_facades::lower::prism::{PrismCall, prism, quad};
use seoul_facades::lower::ring::segment;
use seoul_facades::lower::{Family, Lowering, PartRow, Placement};
use seoul_facades::names::{Builder, Helper, Mat};
use seoul_facades::study::rooms::faces::GlassTex;
use seoul_facades::study::{GlassFaces, GlassSide, PieceTag};

/// The coverage bound (the plan's section 5).
const COVER: f64 = 0.01;
/// Samples per face side.
const SAMPLES: usize = 9;

fn tag() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 1,
        call: 0,
    }
}

/// A turned and moved tower, so every check runs through the frame rule.
fn place() -> Placement {
    Placement {
        tower: TowerKey::Gust,
        centre: [1460.116, 231.491],
        yaw_deg: 29.072,
    }
}

/// The parts as they ship.
fn ship(l: &Lowering) -> Vec<Part> {
    let finish = FinishKey::parse("P:Hood").unwrap();
    let mut w = ElementWriter::new(RowsElement::of("towers", "test", "cover").unwrap());
    for (_, s) in &l.parts {
        let row = PartRow::of(s, &finish, tag()).unwrap();
        row.write(&mut w, 0, "", Ref::None).unwrap();
    }
    w.finish().parts
}

/// The outward planes (unit normal, offset) of a convex point set: every plane through three of its points with all
/// the others behind it.
fn planes(pts: &[Vec3]) -> Vec<(Vec3, f64)> {
    let mut out: Vec<(Vec3, f64)> = Vec::new();
    let n = pts.len();
    for i in 0..n {
        for j in i + 1..n {
            for k in j + 1..n {
                let Ok(nrm) = (pts[j] - pts[i]).cross(pts[k] - pts[i]).normalise() else {
                    continue;
                };
                let d = nrm.dot(pts[i]);
                let side: Vec<f64> = pts.iter().map(|p| nrm.dot(*p) - d).collect();
                let (lo, hi) = side.iter().fold((0.0f64, 0.0f64), |(a, b), s| (a.min(*s), b.max(*s)));
                let (nrm, d) = if hi <= 1e-6 {
                    (nrm, d)
                } else if lo >= -1e-6 {
                    (-nrm, -d)
                } else {
                    continue;
                };
                if !out
                    .iter()
                    .any(|(m, e)| (*m - nrm).length() < 1e-9 && (e - d).abs() < 1e-6)
                {
                    out.push((nrm, d));
                }
            }
        }
    }
    out
}

/// The signed distance of a point to the union of convex parts (negative inside; the planes' bound outside).
fn distance(parts: &[Vec<(Vec3, f64)>], p: Vec3) -> f64 {
    parts
        .iter()
        .map(|pl| pl.iter().map(|(n, d)| n.dot(p) - d).fold(f64::NEG_INFINITY, f64::max))
        .fold(f64::INFINITY, f64::min)
}

/// The largest miss of points sampled on each face from the parts' surface, a face sampled as the study draws it: the
/// triangles (p0, p1, p2) and (p0, p2, p3).
fn miss(parts: &[Part], faces: &[[Vec3; 4]]) -> f64 {
    let solids: Vec<Vec<(Vec3, f64)>> = parts.iter().map(|p| planes(&corners(p))).collect();
    let mut worst = 0.0f64;
    for f in faces {
        for [a, b, c] in [[f[0], f[1], f[2]], [f[0], f[2], f[3]]] {
            for i in 0..SAMPLES {
                for j in 0..SAMPLES - i {
                    let (s, t) = (i as f64 / (SAMPLES - 1) as f64, j as f64 / (SAMPLES - 1) as f64);
                    let p = a + (b - a) * s + (c - a) * t;
                    worst = worst.max(distance(&solids, p).abs());
                }
            }
        }
    }
    worst
}

/// Every part within the limits.
fn sizes_ok(parts: &[Part]) {
    for p in parts {
        for s in p.size_f64() {
            assert!((MIN_THICKNESS..=MAX_PART).contains(&s), "a part {s} thick");
        }
    }
}

fn pt(p: [f64; 3]) -> Vec3 {
    place().point(p)
}

/// A prism's side faces and caps, as the study draws them.
fn prism_faces(pb: &[[f64; 2]], pt_: &[[f64; 2]], y0: f64, y1: f64, caps: bool) -> Vec<[Vec3; 4]> {
    let n = pb.len();
    let mut out: Vec<[Vec3; 4]> = (0..n)
        .map(|i| {
            let j = (i + 1) % n;
            [
                pt([pb[i][0], y0, pb[i][1]]),
                pt([pb[j][0], y0, pb[j][1]]),
                pt([pt_[j][0], y1, pt_[j][1]]),
                pt([pt_[i][0], y1, pt_[i][1]]),
            ]
        })
        .collect();
    if caps {
        for i in 1..n - 1 {
            let tri = |p: &[[f64; 2]], y: f64, a: usize, b: usize| {
                let (x, y2) = (pt([p[a][0], y, p[a][1]]), pt([p[b][0], y, p[b][1]]));
                [pt([p[0][0], y, p[0][1]]), x, y2, y2]
            };
            out.push(tri(pt_, y1, i, i + 1));
            out.push(tri(pb, y0, i + 1, i));
        }
    }
    out
}

/// The study's `chamferRect(w, d, share, 0)`.
fn chamfer_rect(w: f64, d: f64, share: f64) -> Vec<[f64; 2]> {
    let (c, hw, hd) = (share * w.min(d), w / 2.0, d / 2.0);
    vec![
        [hw, hd - c],
        [hw, -hd + c],
        [hw - c, -hd],
        [-hw + c, -hd],
        [-hw, -hd + c],
        [-hw, hd - c],
        [-hw + c, hd],
        [hw - c, hd],
    ]
}

fn solid_prism(pb: &[[f64; 2]], pt_: &[[f64; 2]], y0: f64, y1: f64) -> Lowering {
    let call = PrismCall {
        mat: Mat::Stone,
        pb,
        pt: pt_,
        y0,
        y1,
        glass: None,
        openings: &[],
        tag: tag(),
    };
    prism(&call, &place()).unwrap()
}

#[test]
fn a_chamfered_prism_is_seven_parts_and_covers_its_faces() {
    let poly = chamfer_rect(565.0, 395.0, 0.15);
    let l = solid_prism(&poly, &poly, 130.0, 142.0);
    assert_eq!((l.family, l.parts.len()), (Family::Solid8, 7));
    let parts = ship(&l);
    sizes_ok(&parts);
    assert!(miss(&parts, &prism_faces(&poly, &poly, 130.0, 142.0, true)) <= COVER);
}

#[test]
fn a_clipped_six_corner_prism_covers_its_faces() {
    // chamferRect(540, 375, 0.15) clipped at x = 162.5, keeping x > 162.5 (SKY GATE's leg).
    let poly = vec![
        [270.0, 131.25],
        [270.0, -131.25],
        [213.75, -187.5],
        [162.5, -187.5],
        [162.5, 187.5],
        [213.75, 187.5],
    ];
    let l = solid_prism(&poly, &poly, 1700.0, 1710.0);
    assert_eq!(l.family, Family::Solid6);
    assert_eq!(
        l.parts.len(),
        4,
        "a box over the cut end and a box with two wedges at the chamfered end"
    );
    let parts = ship(&l);
    sizes_ok(&parts);
    assert!(miss(&parts, &prism_faces(&poly, &poly, 1700.0, 1710.0, true)) <= COVER);
}

#[test]
fn a_tapered_fin_course_is_a_box_and_a_wedge() {
    // NEEDLE's fin course on a face along +x: d from -12 out to dB at y0 and dT at yt, u from u0 to u1.
    let (u0, u1, d_b, d_t, y0, yt) = (40.0, 160.0, 60.0, 35.0, 900.0, 1010.0);
    let pb = [[u0, -12.0], [u0, d_b], [u1, d_b], [u1, -12.0]];
    let pt_ = [[u0, -12.0], [u0, d_t], [u1, d_t], [u1, -12.0]];
    let l = solid_prism(&pb, &pt_, y0, yt);
    assert_eq!((l.family, l.parts.len()), (Family::Tapered, 2));
    let parts = ship(&l);
    sizes_ok(&parts);
    assert!(miss(&parts, &prism_faces(&pb, &pt_, y0, yt, true)) <= COVER);
}

#[test]
fn the_pavilion_roof_is_a_shell_whose_side_faces_are_covered() {
    let ro = chamfer_rect(13.5, 13.5, 0.14);
    let apex: Vec<[f64; 2]> = ro.iter().map(|p| [p[0] * 0.06, p[1] * 0.06]).collect();
    let l = solid_prism(&ro, &apex, 40.9, 45.2);
    assert_eq!(l.family, Family::Pyramid);
    let parts = ship(&l);
    sizes_ok(&parts);
    let sides = prism_faces(&ro, &apex, 40.9, 45.2, false);
    let m = miss(&parts, &sides);
    eprintln!(
        "pyramid: {} parts, side miss {m}, top cap overshoot {}",
        parts.len(),
        l.gap.overshoot
    );
    assert!(m <= COVER);
}

#[test]
fn a_glass_prism_is_one_panel_per_face_in_its_texture() {
    let poly = chamfer_rect(300.0, 300.0, 0.2929);
    let faces = GlassFaces {
        sides: (0..poly.len())
            .map(|i| GlassSide {
                tex: GlassTex::ALL[i % GlassTex::ALL.len()],
                uo: 0.0,
                us: 1.0,
                vo: 0.0,
                run: 0.0,
            })
            .collect(),
    };
    let call = PrismCall {
        mat: Mat::Glass,
        pb: &poly,
        pt: &poly,
        y0: 200.0,
        y1: 310.0,
        glass: Some(&faces),
        openings: &[],
        tag: tag(),
    };
    let l = prism(&call, &place()).unwrap();
    assert_eq!((l.family, l.parts.len()), (Family::Glass, poly.len()));
    let mats: Vec<Mat> = l.parts.iter().map(|(m, _)| *m).collect();
    assert_eq!(&mats[..3], &[Mat::Glass0, Mat::Glass1, Mat::Glass2]);
    let parts = ship(&l);
    sizes_ok(&parts);
    assert!(miss(&parts, &prism_faces(&poly, &poly, 200.0, 310.0, false)) <= COVER);
}

#[test]
fn a_fin_flank_quad_is_a_panel_of_two_parts_and_a_flat_quad_is_nothing() {
    let p = [
        [30.0, 900.0, 18.0],
        [30.0, 900.0, 40.0],
        [30.0, 1010.0, 26.0],
        [30.0, 1010.0, 18.0],
    ];
    let l = quad(Mat::GlassBox, &p, &place(), &[], tag()).unwrap();
    assert_eq!((l.family, l.parts.len()), (Family::Quad, 2));
    let parts = ship(&l);
    sizes_ok(&parts);
    assert!(miss(&parts, &[p.map(pt)]) <= COVER);
    let flat = [
        [30.0, 900.0, 18.0],
        [30.0, 900.0, 40.0],
        [30.0, 1010.0, 18.0],
        [30.0, 1010.0, 18.0],
    ];
    let collinear = [flat[0], flat[1], [30.0, 900.0, 60.0], flat[0]];
    assert_eq!(
        quad(Mat::GlassBox, &collinear, &place(), &[], tag()).unwrap().family,
        Family::ZeroArea
    );
    assert!(
        quad(Mat::GlassBox, &collinear, &place(), &[], tag())
            .unwrap()
            .parts
            .is_empty()
    );
}

/// A segment's four side faces, as the study's `ring` draws them.
fn ring_faces(c: &[[f64; 3]; 8]) -> Vec<[Vec3; 4]> {
    (0..4)
        .map(|q| [pt(c[q]), pt(c[4 + q]), pt(c[4 + (q + 1) % 4]), pt(c[(q + 1) % 4])])
        .collect()
}

/// A segment along +x at `y`, the section `prof` (out, dy) at s0 and s1 (no mitre: the edge's normal is +z).
fn straight(prof: [[f64; 2]; 4], s0: f64, s1: f64, y: f64) -> [[f64; 3]; 8] {
    let mut c = [[0.0; 3]; 8];
    for (k, s) in [s0, s1].into_iter().enumerate() {
        for q in 0..4 {
            c[4 * k + q] = [s, y + prof[q][1], prof[q][0]];
        }
    }
    c
}

/// The study's `eaveProf(p, t, lift, extra, inn)` at `f`.
fn eave(p: f64, t: f64, lift: f64, extra: f64, inn: f64, f: f64) -> [[f64; 2]; 4] {
    let o = p + extra * f;
    [
        [-inn, lift * f * 0.5],
        [o, t * 0.45 + lift * f],
        [o, t + lift * f],
        [-inn, t + lift * f * 0.5],
    ]
}

fn check_ring(c: &[[f64; 3]; 8], lifted: bool, family: Family, parts: usize) {
    let l = segment(Mat::Giwa, c, lifted, tag(), &place()).unwrap();
    assert_eq!((l.family, l.parts.len()), (family, parts), "{:?}", l.parts);
    assert!(!l.gap.is_approximate(), "{:?}", l.gap);
    let shipped = ship(&l);
    sizes_ok(&shipped);
    assert!(miss(&shipped, &ring_faces(c)) <= COVER);
}

#[test]
fn a_flat_eave_segment_is_a_box_and_a_wedge() {
    check_ring(
        &straight(eave(22.0, 30.0, 25.0, 25.0, 19.0, 0.0), 20.0, 40.0, 1500.0),
        false,
        Family::RingFlat,
        2,
    );
}

#[test]
fn a_lifted_eave_segment_is_a_box_and_two_wedges() {
    check_ring(
        &straight(eave(22.0, 30.0, 25.0, 25.0, 19.0, 0.5), 20.0, 40.0, 1500.0),
        true,
        Family::RingLifted,
        3,
    );
}

#[test]
fn a_lifted_eave_whose_slopes_cross_is_still_covered() {
    // NEEDLE's band eave at f = 1: the outer bottom rises above the inner top, so no box fits between the slopes;
    // the section is two triangles, each split at its altitude.
    check_ring(
        &straight(eave(60.0, 30.0, 40.0, 25.0, 19.0, 1.0), 20.0, 40.0, 1500.0),
        true,
        Family::RingLifted,
        4,
    );
}

#[test]
fn a_lip_segment_is_a_box_and_a_wedge_and_a_rail_one_box() {
    // lipProf(22, 30, 25, 25) at f = 0, railProf(17, 30, 25, 25) at f = 0.
    let lip = [[19.0, 30.0], [22.7, 29.0], [22.7, 32.6], [19.0, 32.6]];
    check_ring(&straight(lip, 0.0, 60.0, 900.0), false, Family::RingFlat, 2);
    let rail = [[16.3, 30.0], [17.0, 30.0], [17.0, 35.0], [16.3, 35.0]];
    check_ring(&straight(rail, 0.0, 60.0, 900.0), false, Family::RingRect, 1);
}

#[test]
fn a_mitred_rail_end_is_cut_in_plan() {
    // The rail at a vertex where the outline turns 45 degrees: row j on the mitre, row j + 1 square to the edge.
    let rail = [[16.3, 30.0], [17.0, 30.0], [17.0, 35.0], [16.3, 35.0]];
    let k = (std::f64::consts::FRAC_PI_8).tan();
    let mut c = straight(rail, 0.0, 40.0, 900.0);
    for q in 0..4 {
        // The mitre (n_prev + n) / (1 + n_prev . n) moves a point at offset o along the edge by -o tan(22.5).
        c[q][0] = -rail[q][0] * k;
    }
    let l = segment(Mat::Rail, &c, false, tag(), &place()).unwrap();
    assert_eq!(l.family, Family::RingRect);
    assert!(!l.gap.is_approximate());
    let shipped = ship(&l);
    sizes_ok(&shipped);
    assert!(miss(&shipped, &ring_faces(&c)) <= COVER);
    eprintln!("mitred rail end: {} parts", shipped.len());
}

#[test]
fn a_lofted_eave_segment_is_plates_on_its_faces() {
    // A band eave's first segment after a chamfer: f from 1 to (1 - 1/6)^2 over the first lift step (120 / 6).
    let f1 = (1.0f64 - 1.0 / 6.0).powi(2);
    let mut c = straight(eave(22.0, 30.0, 25.0, 25.0, 19.0, 1.0), 20.0, 40.0, 1500.0);
    let row1 = straight(eave(22.0, 30.0, 25.0, 25.0, 19.0, f1), 20.0, 40.0, 1500.0);
    c[4..].copy_from_slice(&row1[4..]);
    let l = segment(Mat::Giwa, &c, true, tag(), &place()).unwrap();
    assert_eq!(l.family, Family::RingPlates);
    let shipped = ship(&l);
    sizes_ok(&shipped);
    assert!(miss(&shipped, &ring_faces(&c)) <= COVER);
}

#[test]
fn a_mitred_eave_end_is_plates_on_its_faces() {
    // A chamfer edge's first segment: row j on the mitre at f = 1, row j + 1 square to the edge at f = 1.35.
    let k = (std::f64::consts::FRAC_PI_8).tan();
    let row0 = eave(22.0, 30.0, 25.0, 25.0, 19.0, 1.0);
    let mut c = straight(row0, 0.0, 20.0, 1500.0);
    let row1 = straight(eave(22.0, 30.0, 25.0, 25.0, 19.0, 1.35), 0.0, 20.0, 1500.0);
    c[4..].copy_from_slice(&row1[4..]);
    for q in 0..4 {
        c[q][0] = -row0[q][0] * k;
    }
    let l = segment(Mat::Giwa, &c, true, tag(), &place()).unwrap();
    assert_eq!(l.family, Family::RingPlates);
    let shipped = ship(&l);
    sizes_ok(&shipped);
    assert!(miss(&shipped, &ring_faces(&c)) <= COVER);
}

#[test]
fn a_lofted_lip_takes_one_solid_and_reports_its_gap() {
    // The band lip over the same lift step as the lofted eave: its profile only moves, so it takes the one-solid route.
    let f1 = (1.0f64 - 1.0 / 6.0).powi(2);
    let mut c = straight(lip(22.0, 30.0, 25.0, 25.0, 1.0), 20.0, 40.0, 1500.0);
    let row1 = straight(lip(22.0, 30.0, 25.0, 25.0, f1), 20.0, 40.0, 1500.0);
    c[4..].copy_from_slice(&row1[4..]);
    let l = segment(Mat::Line, &c, true, tag(), &place()).unwrap();
    assert_eq!(l.family, Family::RingOneSolid);
    // Seen along the tilted line through the rows' centres, the section cuts into at most the lifted trapezoid's three.
    assert!(l.parts.len() <= 3, "{} parts", l.parts.len());
    assert!(l.gap.is_approximate());
    sizes_ok(&ship(&l));
}

/// A ring profile: the section's four (out, dy) points at lift `f`.
type Profile = dyn Fn(f64) -> [[f64; 2]; 4];

/// The study's `ring` sweep (html line 197) as segments: `(corners, lifted)` per segment.
fn sweep(poly: &[[f64; 2]], chamfered: &[bool], y: f64, prof: &Profile, lift_len: f64) -> Vec<([[f64; 3]; 8], bool)> {
    let n = poly.len();
    let edge = |i: usize| {
        let (a, b) = (poly[i], poly[(i + 1) % n]);
        let l = (b[0] - a[0]).hypot(b[1] - a[1]);
        let e = [(b[0] - a[0]) / l, (b[1] - a[1]) / l];
        (a, b, e, [-e[1], e[0]], l)
    };
    let mit = |n1: [f64; 2], n2: [f64; 2]| {
        let k = 1.0 + n1[0] * n2[0] + n1[1] * n2[1];
        [(n1[0] + n2[0]) / k, (n1[1] + n2[1]) / k]
    };
    let g = |t: f64| if t < 1.0 { (1.0 - t) * (1.0 - t) } else { 0.0 };
    let mut out = Vec::new();
    for i in 0..n {
        let (a, b, e, nn, l) = edge(i);
        let (prev, next) = (edge((i + n - 1) % n), edge((i + 1) % n));
        let (sl, el) = (chamfered[(i + n - 1) % n], chamfered[(i + 1) % n]);
        let mut rows: Vec<(f64, f64)> = Vec::new();
        if chamfered[i] {
            rows.extend([(0.0, 1.0), (l / 2.0, 1.35), (l, 1.0)]);
        } else {
            let mut ss = vec![0.0, l];
            for k in 1..=6 {
                let s = lift_len * f64::from(k) / 6.0;
                if lift_len > 0.0 && s < l / 2.0 - 1.0 {
                    ss.extend([s, l - s]);
                }
            }
            ss.sort_by(f64::total_cmp);
            for s in ss {
                let f = if lift_len > 0.0 {
                    (if sl { g(s / lift_len) } else { 0.0 }).max(if el { g((l - s) / lift_len) } else { 0.0 })
                } else {
                    0.0
                };
                rows.push((s, f));
            }
        }
        let (m0, m1) = (mit(prev.3, nn), mit(nn, next.3));
        let pts: Vec<([[f64; 3]; 4], f64)> = rows
            .iter()
            .map(|&(s, f)| {
                let mut r = [[0.0; 3]; 4];
                for (q, pp) in prof(f).iter().enumerate() {
                    let o = pp[0];
                    r[q] = if s == 0.0 {
                        [a[0] + m0[0] * o, y + pp[1], a[1] + m0[1] * o]
                    } else if s == l {
                        [b[0] + m1[0] * o, y + pp[1], b[1] + m1[1] * o]
                    } else {
                        [a[0] + e[0] * s + nn[0] * o, y + pp[1], a[1] + e[1] * s + nn[1] * o]
                    };
                }
                (r, f)
            })
            .collect();
        for w in pts.windows(2) {
            let mut c = [[0.0; 3]; 8];
            c[..4].copy_from_slice(&w[0].0);
            c[4..].copy_from_slice(&w[1].0);
            out.push((c, w[0].1 > 0.0 || w[1].1 > 0.0));
        }
    }
    out
}

#[test]
fn a_band_on_a_chamfered_outline_lowers_every_segment() {
    // band(T, chamferRect(565, 395, 0.15), y, 22, 30, 25, 25, 120, 19): SKY GATE's lower band.
    let poly = chamfer_rect(565.0, 395.0, 0.15);
    let chamfered: Vec<bool> = (0..poly.len()).map(|i| i % 2 == 1).collect();
    let (p, t, lift, extra) = (22.0, 30.0, 25.0, 25.0);
    let eave_prof = move |f: f64| eave(p, t, lift, extra, 19.0, f);
    let lip_prof = move |f: f64| {
        let (o, y) = (p + extra * f, t + lift * f);
        [[o - 3.0, y], [o + 0.7, y - 1.0], [o + 0.7, y + 2.6], [o - 3.0, y + 2.6]]
    };
    let rail_prof = move |f: f64| {
        let (o, y) = (p - 5.0 + extra * f, t + lift * f * 0.9);
        [[o - 0.7, y], [o, y], [o, y + 5.0], [o - 0.7, y + 5.0]]
    };
    let rings: [(Mat, &Profile); 3] = [(Mat::Giwa, &eave_prof), (Mat::Line, &lip_prof), (Mat::Rail, &rail_prof)];
    for (mat, prof) in rings {
        let mut tally: std::collections::BTreeMap<Family, (usize, usize, usize, f64, f64)> = Default::default();
        for (c, lifted) in sweep(&poly, &chamfered, 970.0, prof, 120.0) {
            let l = segment(mat, &c, lifted, tag(), &place()).unwrap();
            sizes_ok(&ship(&l));
            let e = tally.entry(l.family).or_default();
            e.0 += 1;
            e.1 += l.parts.len();
            e.2 += usize::from(l.gap.is_approximate());
            e.3 = e.3.max(l.gap.section);
            e.4 = e.4.max(l.gap.overshoot);
        }
        for (family, (n, parts, approx, gap, over)) in tally {
            eprintln!(
                "{mat}: {family}: {n} segments, {parts} parts, {approx} approximate, section gap {gap:.3}, overshoot {over:.3}"
            );
        }
    }
}

/// The study's `lipProf(p, t, lift, extra)` at `f`.
fn lip(p: f64, t: f64, lift: f64, extra: f64, f: f64) -> [[f64; 2]; 4] {
    let (o, y) = (p + extra * f, t + lift * f);
    [[o - 3.0, y], [o + 0.7, y - 1.0], [o + 0.7, y + 2.6], [o - 3.0, y + 2.6]]
}

/// The study's `railProf(o0, t, lift, extra)` at `f`.
fn rail(o0: f64, t: f64, lift: f64, extra: f64, f: f64) -> [[f64; 2]; 4] {
    let (o, y) = (o0 + extra * f, t + lift * f * 0.9);
    [[o - 0.7, y], [o, y], [o, y + 5.0], [o - 0.7, y + 5.0]]
}

/// The study's `chamferRect(w, d, share, rot)` with `offset(poly, d)` for 45-degree chamfers (each side moved out by
/// `out`).
fn outline(w: f64, d: f64, share: f64, rot_deg: f64, out: f64) -> Vec<[f64; 2]> {
    // An outward offset moves a 45-degree chamfer's legs by out (2 - sqrt 2).
    let c = share * w.min(d) + out * (2.0 - std::f64::consts::SQRT_2);
    let (hw, hd) = (w / 2.0 + out, d / 2.0 + out);
    let (s, cs) = rot_deg.to_radians().sin_cos();
    [
        [hw, hd - c],
        [hw, -hd + c],
        [hw - c, -hd],
        [-hw + c, -hd],
        [-hw, -hd + c],
        [-hw, hd - c],
        [-hw + c, hd],
        [hw - c, hd],
    ]
    .iter()
    .map(|q| [q[0] * cs - q[1] * s, q[0] * s + q[1] * cs])
    .collect()
}

/// The parts the solid rules give a segment (the plan's section 5): a rectangle section one, a flat trapezoid two, a
/// lifted one three.
fn solid_cost(f: Family) -> usize {
    match f {
        Family::RingRect => 1,
        Family::RingFlat => 2,
        _ => 3,
    }
}

/// One ring call: its name, outline, profile, lift length and how many times the tower draws it.
type RingCall = (String, Vec<[f64; 2]>, Box<Profile>, f64, usize);

/// A band's three rings (`band`, html line 236).
fn band_calls(name: &str, poly: &[[f64; 2]], b: [f64; 6], times: usize) -> Vec<RingCall> {
    let [p, t, lift, extra, len, inn] = b;
    vec![
        (
            format!("{name} band eave"),
            poly.to_vec(),
            Box::new(move |f| eave(p, t, lift, extra, inn, f)),
            len,
            times,
        ),
        (
            format!("{name} band lip"),
            poly.to_vec(),
            Box::new(move |f| lip(p, t, lift, extra, f)),
            len,
            times,
        ),
        (
            format!("{name} band rail"),
            poly.to_vec(),
            Box::new(move |f| rail(p - 5.0, t, lift, extra, f)),
            len,
            times,
        ),
    ]
}

/// The collar's rings (`collar`, html line 305) on the outline offset 25.
fn collar_calls(name: &str, poly: Vec<[f64; 2]>) -> Vec<RingCall> {
    vec![
        (
            format!("{name} collar eave"),
            poly.clone(),
            Box::new(|f| eave(10.0, 20.0, 15.0, 10.0, 30.0, f)),
            80.0,
            1,
        ),
        (
            format!("{name} collar lip"),
            poly.clone(),
            Box::new(|f| lip(10.0, 20.0, 15.0, 10.0, f)),
            80.0,
            1,
        ),
        (
            format!("{name} collar oak"),
            poly,
            Box::new(|_| [[0.0, 0.0], [1.2, 0.0], [1.2, 15.0], [0.0, 15.0]]),
            0.0,
            1,
        ),
    ]
}

/// Every ring each tower draws (the builders' ring and band calls with their loop counts).
fn inventory() -> Vec<(&'static str, Vec<RingCall>)> {
    // GUST's blocks (w, d, rot, rec) and tiers per block (`stack` of each block's span at tf floors).
    let blocks = [
        (560.0, 430.0, 0.0, 18.0, 3),
        (530.0, 410.0, 30.0, 15.0, 4),
        (495.0, 385.0, 60.0, 12.0, 5),
        (445.0, 340.0, 90.0, 10.0, 7),
    ];
    let mut gust: Vec<RingCall> = Vec::new();
    for (k, (w, d, rot, rec, tiers)) in blocks.into_iter().enumerate() {
        let poly = outline(w, d, 0.15, rot, 0.0);
        let inn = rec + 1.0;
        gust.push((
            format!("gust {k} tier eave"),
            poly.clone(),
            Box::new(move |f| eave(14.0, 10.0, 10.0, 8.0, inn, f)),
            80.0,
            tiers,
        ));
        gust.push((
            format!("gust {k} tier line"),
            poly.clone(),
            Box::new(|f| {
                let (o, y) = (14.0 + 8.0 * f, 10.0 * f + 4.5 - 2.4);
                [[o - 2.0, y], [o + 0.5, y], [o + 0.5, y + 2.2], [o - 2.0, y + 2.2]]
            }),
            80.0,
            tiers,
        ));
        gust.extend(band_calls(
            &format!("gust {k}"),
            &poly,
            [22.0, 30.0, 25.0, 25.0, 120.0, inn],
            1,
        ));
    }
    let r3 = outline(495.0, 385.0, 0.15, 60.0, 0.0);
    gust.push((
        "gust junction eave".into(),
        r3.clone(),
        Box::new(|f| eave(14.0, 10.0, 12.0, 10.0, 2.0, f)),
        80.0,
        1,
    ));
    gust.push((
        "gust junction lip".into(),
        r3,
        Box::new(|f| lip(14.0, 10.0, 12.0, 10.0, f)),
        80.0,
        1,
    ));
    gust.extend(collar_calls("gust", outline(560.0, 430.0, 0.15, 0.0, 25.0)));

    // NEEDLE's pagoda roofs (k = 4, 9, 14: side, share, rec) and its crown tiers.
    let mut needle: Vec<RingCall> = Vec::new();
    for (side, share, rec) in [(526.0, 0.1786, 18.0), (496.0, 0.2143, 14.0), (466.0, 0.25, 11.0)] {
        let poly = outline(side, side, share, 0.0, 0.0);
        needle.push((
            format!("needle {side} spandrel"),
            poly.clone(),
            Box::new(move |_| [[-rec, 0.0], [-2.0, 0.0], [-2.0, 13.0], [-rec, 13.0]]),
            0.0,
            1,
        ));
        needle.extend(band_calls(
            &format!("needle {side}"),
            &poly,
            [60.0, 30.0, 40.0, 25.0, 150.0, rec + 1.0],
            1,
        ));
    }
    for side in [470.0, 400.0, 320.0] {
        needle.extend(band_calls(
            &format!("needle crown {side}"),
            &outline(side, side, 0.2929, 0.0, 0.0),
            [40.0, 20.0, 30.0, 20.0, 100.0, 2.0],
            1,
        ));
    }
    needle.extend(collar_calls("needle", outline(550.0, 550.0, 0.15, 0.0, 25.0)));

    // SKY GATE's two banded segments, the lintel band, the collar and the pavilion.
    let mut gate: Vec<RingCall> = Vec::new();
    let a = outline(565.0, 395.0, 0.15, 0.0, 0.0);
    let bp = outline(540.0, 375.0, 0.15, 0.0, 0.0);
    gate.extend(band_calls("gate a", &a, [22.0, 30.0, 25.0, 25.0, 120.0, 19.0], 1));
    gate.extend(band_calls("gate b", &bp, [22.0, 30.0, 25.0, 25.0, 120.0, 15.0], 1));
    gate.extend(band_calls("gate lintel", &bp, [22.0, 30.0, 25.0, 25.0, 120.0, 2.0], 1));
    gate.extend(collar_calls("gate", outline(565.0, 395.0, 0.15, 0.0, 25.0)));
    let ro = outline(13.5, 13.5, 0.14, 0.0, 0.0);
    gate.push((
        "gate pavilion eave".into(),
        ro.clone(),
        Box::new(|f| eave(2.6, 0.9, 1.5, 1.2, 1.0, f)),
        5.0,
        1,
    ));
    gate.push((
        "gate pavilion line".into(),
        ro,
        Box::new(|f| {
            let (o, y) = (2.6 + 1.2 * f, 0.9 + 1.5 * f);
            [[o - 0.5, y], [o + 0.15, y], [o + 0.15, y + 0.3], [o - 0.5, y + 0.3]]
        }),
        5.0,
        1,
    ));
    vec![("GUST", gust), ("NEEDLE", needle), ("SKY GATE", gate)]
}

/// Every ring each tower draws, swept and lowered: per ring its segments, the parts the solid rules would give and
/// the parts lowered, the plated segments, the errors, the largest plate fit, the sampled miss of the study's faces
/// from all the ring's parts and how far any part's corner stands outside every study segment; then per tower the
/// totals times each ring's count. A measurement for the report, run by hand:
/// `cargo test --release -p seoul-facades --test lower_cover -- --ignored --nocapture`.
#[test]
#[ignore]
fn measure_every_ring_the_study_draws() {
    let finish = FinishKey::parse("P:Hood").unwrap();
    for (tower, calls) in inventory() {
        let (mut tower_solid, mut tower_parts, mut tower_segments) = (0, 0, 0);
        for (name, poly, prof, lift_len, times) in calls {
            let chamfered: Vec<bool> = (0..poly.len()).map(|i| i % 2 == 1).collect();
            let segs = sweep(&poly, &chamfered, 970.0, &*prof, lift_len);
            let (mut parts, mut solid, mut plated, mut fit) = (Vec::new(), 0, 0, 0.0f64);
            let mut errors: std::collections::BTreeMap<String, usize> = Default::default();
            for (c, lifted) in &segs {
                solid += solid_cost(seoul_facades::lower::ring::section_family(c, *lifted, &place()).unwrap());
                match segment(Mat::Giwa, c, *lifted, tag(), &place()) {
                    Ok(l) => {
                        plated += usize::from(l.family == Family::RingPlates);
                        fit = fit.max(l.gap.section);
                        for (_, s) in &l.parts {
                            match PartRow::of(s, &finish, tag()) {
                                Ok(row) => {
                                    let mut w = ElementWriter::new(RowsElement::of("towers", "test", "m").unwrap());
                                    row.write(&mut w, 0, "", Ref::None).unwrap();
                                    parts.extend(w.finish().parts);
                                }
                                Err(e) => {
                                    let kind = format!("{e:?}").split(' ').next().unwrap_or_default().to_owned();
                                    *errors.entry(kind).or_default() += 1;
                                }
                            }
                        }
                    }
                    Err(e) => *errors.entry(format!("{e:?}")).or_default() += 1,
                }
            }
            let study: Vec<Vec<(Vec3, f64)>> = segs.iter().map(|(c, _)| planes(&c.map(pt))).collect();
            let poke = parts
                .iter()
                .flat_map(corners)
                .map(|p| distance(&study, p).max(0.0))
                .fold(0.0f64, f64::max);
            let faces: Vec<[Vec3; 4]> = segs.iter().flat_map(|(c, _)| ring_faces(c)).collect();
            let m = miss(&parts, &faces);
            eprintln!(
                "{tower} | {name} x{times} | {} segments | solid {solid} | parts {} | plated {plated} | errors {errors:?} | fit {fit:.3} | miss {m:.3} | poke {poke:.3}",
                segs.len(),
                parts.len()
            );
            tower_solid += solid * times;
            tower_parts += parts.len() * times;
            tower_segments += segs.len() * times;
        }
        eprintln!("{tower} TOTAL | {tower_segments} segments | solid rule {tower_solid} | lowered {tower_parts}");
    }
}
