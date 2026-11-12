//! P15's stop gate (decision 4, the named case): SKY GATE's seat-line corner, the head joint of 0.608 at
//! (1528.05, -418.09) on course 85, laid in Rust from the rib parts oracle's Shell on the Python's domain (the
//! lobe's bounds off the tower edges radially, `_off_towers`, and off the spines), three ways: no seam (the Python's
//! lay; it reproduces the joint), split at the beak bridge's start and end rays (decision 4), and split at the beak
//! vertex's own ray (shown alongside). Each prints the head joints' openings (the Python's measure, `_joints`; the
//! hairline limit is twice COVER_JOINT_TOL) nearest the point and the course's widest, and across each seam the step
//! between the two plates' mid-planes at its crossings and the parts' least gap and deepest overlap (gjk). Also lists
//! each tower's inward steps (reflex vertices of its edge chain) beside the Shell's beak bridges, and measures the
//! square-end joint rule at the named joint.
//! cargo test -p seoul-roof --test skin_gate -- --nocapture
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::print_stdout)]

mod support;

use geom::gjk::{Proximity, proximity};
use geom::pymath::{dist, py_remainder};
use geom::{Vec2, Vec3};
use kit::Kit;
use seoul_core::consts::RoofDims;
use seoul_core::consts::kit_refs::KitDetail;
use seoul_core::decode::read_section;
use seoul_core::facts::shell::{BridgeKind, CreaseKind, Seat, ShellData, ShellParams};
use seoul_roof::lattice::lines::lobe_bounds;
use seoul_roof::names::rows::course_id;
use seoul_roof::skin::chain::{Spec, chain, joints, reaches, refine};
use seoul_roof::skin::consts::{CAP_W, EPS, SkinRules};
use seoul_roof::skin::courses::{Course, courses, off_spines, pencils};
use seoul_roof::skin::crown::crown;
use seoul_roof::skin::laying::{Lay, LayOut, lay_strip};
use seoul_roof::skin::part::StripId;
use seoul_roof::skin::plate::{Plate, Xz, framed};
use seoul_roof::skin::seam::{Seam, seam_of, seams};
use seoul_roof::skin::stretch::{cuts, end_pieces, stretches};
use seoul_roofshell::turn::TURN;
use seoul_roofshell::{Sector, ShellEval, build_shell};
use serde_json::Value;

/// The named joint (rust-roof.md section 1).
const JOINT: Vec2 = Vec2::new(1528.05, -418.09);
/// The skin checks' COVER_JOINT_TOL (`seoul_roof_skin_checks.py:31`): a head joint's widest opening is a hairline at
/// most twice it.
const COVER_JOINT_TOL: f64 = 0.05;
/// The accepted head joint there (rust-roof.md row F7), to three places.
const ACCEPTED_JOINT: f64 = 0.608;
/// Half the last place of [`ACCEPTED_JOINT`].
const ACCEPTED_ROUND: f64 = 5e-4;

fn shell() -> ShellData {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/ribparts.json");
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    let root: Vec2 = serde_json::from_value(dump["root"].clone()).unwrap();
    let params: ShellParams = serde_json::from_value(dump["params"].clone()).unwrap();
    let seats: Vec<Seat> = serde_json::from_value(dump["seats"].clone()).unwrap();
    build_shell(root, seats, params).unwrap()
}

fn rules() -> SkinRules {
    let d = KitDetail::load(&Kit::load(&support::repo()).unwrap()).unwrap();
    SkinRules {
        coplanar_set: d.coplanar_set.value,
        coplanar_tol: d.coplanar_tol.value,
        joint_tol: d.joint_tol.value,
        joint_aspect: d.joint_aspect.value,
    }
}

/// The Python's domain: `_off_towers` (tower-edge points moved tower_set toward the root, except within twice CAP_W
/// of a spine foot) and the spine set-back.
fn python_poly(s: &ShellData, k: usize, r: &SkinRules) -> Vec<Vec2> {
    let feet: Vec<Vec2> = (0..s.seats.len()).map(|i| s.spine_foot(i).unwrap()).collect();
    let bounds = lobe_bounds(s, k, RoofDims::EDGE_SAMPLES as usize).unwrap();
    let poly: Vec<Vec2> = bounds
        .iter()
        .map(|b| {
            let p = b.a;
            let rr = dist(p, s.root);
            let tower = matches!(s.sector(s.bearing(p)).unwrap(), Sector::Tower { .. });
            if rr > EPS && tower && feet.iter().all(|f| dist(p, *f) > 2.0 * CAP_W) {
                let k = r.tower_set() / rr;
                p + (s.root - p) * k
            } else {
                p
            }
        })
        .collect();
    off_spines(s, k, &poly, r).unwrap()
}

/// The vertical step between two plates' mid-planes over a plan point.
fn level(pl: &Plate, q: Vec2) -> f64 {
    pl.o.z - (pl.y.x * (q.x - pl.o.x) + pl.y.y * (q.y - pl.o.y)) / pl.y.z
}

fn report(name: &str, out: &LayOut, seam_list: &[Seam]) -> (usize, f64) {
    let mut gaps = out.gaps.clone();
    gaps.sort_by(|a, b| dist(a.at, JOINT).total_cmp(&dist(b.at, JOINT)));
    let widest = out.gaps.iter().map(|g| g.opening).fold(f64::NEG_INFINITY, f64::max);
    println!(
        "{name}: {} parts, {} head joints, widest {widest:.4}",
        out.parts.len(),
        out.gaps.len()
    );
    for g in gaps.iter().take(3) {
        println!(
            "  joint at ({:.2}, {:.2}), {:.2} from the point: opening {:.4}",
            g.at.x,
            g.at.y,
            dist(g.at, JOINT),
            g.opening
        );
    }
    for sp in &out.splits {
        let s = seam_list[sp.seam];
        let step = match sp.plates {
            [Some(a), Some(b)] => sp
                .at
                .iter()
                .map(|q| (level(&a.pl, *q) - level(&b.pl, *q)).abs())
                .fold(0.0, f64::max),
            _ => f64::NAN,
        };
        let (mut gap, mut over) = (f64::INFINITY, 0.0_f64);
        for i in sp.before.clone() {
            for j in sp.after.clone() {
                let (a, b) = (out.parts[i].solid().unwrap(), out.parts[j].solid().unwrap());
                match proximity(&a, &b).unwrap() {
                    Proximity::Apart(x) => gap = gap.min(x.distance),
                    Proximity::Overlapping(p) => {
                        gap = 0.0;
                        over = over.max(p.depth);
                    }
                }
            }
        }
        println!(
            "  seam (crease {}) crossing ({:.2}, {:.2})-({:.2}, {:.2}): mid-plane step {step:.4}, least gap {gap:.4}, \
             deepest overlap {over:.4}, parts {} | {}",
            s.crease,
            sp.at[0].x,
            sp.at[0].y,
            sp.at[1].x,
            sp.at[1].y,
            sp.before.len(),
            sp.after.len()
        );
    }
    for d in &out.dropped {
        println!("  dropped: {d}");
    }
    (out.parts.len(), gaps.first().map_or(f64::NAN, |g| g.opening))
}

#[test]
fn course_85_head_joint() {
    let s = shell();
    let r = rules();
    let cr = crown(&s, &r).unwrap();
    // Inward steps: each tower edge chain's reflex vertices (the outline turning clockwise as it runs
    // counter-clockwise round the root), by turn.
    for (t, e) in s.edges.iter().enumerate() {
        let mut steps: Vec<(f64, usize, Vec2)> = Vec::new();
        for (v, w) in e.chain.windows(3).enumerate() {
            let a = (w[1] - w[0]).y.atan2((w[1] - w[0]).x);
            let b = (w[2] - w[1]).y.atan2((w[2] - w[1]).x);
            let deg = py_remainder(b - a, TURN).to_degrees();
            if deg < 0.0 {
                steps.push((deg, v + 1, w[1]));
            }
        }
        println!("tower {t}: {} reflex vertices of {}", steps.len(), e.chain.len());
        // Runs of consecutive reflex vertices, with their whole turn: an inward step is a run turning by more than a
        // float's noise.
        let mut runs: Vec<(usize, usize, f64, Vec2, Vec2)> = Vec::new();
        for &(deg, v, p) in &steps {
            match runs.last_mut() {
                Some(r) if r.1 + 1 == v => {
                    r.1 = v;
                    r.2 += deg;
                    r.4 = p;
                }
                _ => runs.push((v, v, deg, p, p)),
            }
        }
        runs.sort_by(|a, b| a.2.total_cmp(&b.2));
        for (v0, v1, deg, p, q) in runs.iter().take(6) {
            println!(
                "  vertices {v0}..{v1}: ({:.2}, {:.2}) to ({:.2}, {:.2}), turn {deg:.4} deg",
                p.x, p.y, q.x, q.y
            );
        }
    }
    for b in &s.bridges {
        if let BridgeKind::Beak { tower, vertex } = b.kind {
            println!(
                "beak bridge: tower {tower} vertex {vertex}, bearings {:.6} to {:.6}",
                b.start,
                b.start + b.width
            );
        }
    }
    let k = 1;
    let mut count = 0u32;
    let mut lobe_courses: Vec<Course> = Vec::new();
    for lobe in 0..=k {
        let poly = python_poly(&s, lobe, &r);
        let pens = pencils(&s, lobe, &poly).unwrap();
        let got = courses(lobe, pens, &r, count).unwrap();
        count += u32::try_from(got.len()).unwrap();
        if lobe == k {
            lobe_courses = got;
        }
    }
    let poly = python_poly(&s, k, &r);
    let (cpen, _) = pencils(&s, k, &poly).unwrap();
    let off = cpen.sign * py_remainder((JOINT.y - cpen.focus.y).atan2(JOINT.x - cpen.focus.x) - cpen.a0, TURN);
    #[allow(clippy::cast_possible_truncation)]
    let i = (off / cpen.step).floor() as i64;
    let course = lobe_courses.iter().find(|c| c.strip.tag.course == Some(i)).unwrap();
    println!(
        "lobe {k} course {i}, strip {:?}, lift {}",
        course.strip.tag.strip, course.strip.lift
    );
    let beak = seams(&s);
    let vertex: Vec<Seam> = s
        .creases
        .iter()
        .enumerate()
        .filter_map(|(n, c)| match c.kind {
            CreaseKind::ChainVertex { tower, vertex }
                if beak.iter().any(|b| b.tower == tower)
                    && s.bridges.iter().any(|x| x.kind == BridgeKind::Beak { tower, vertex }) =>
            {
                seam_of(n, tower, c)
            }
            _ => None,
        })
        .collect();
    let hairline = 2.0 * COVER_JOINT_TOL;
    println!("hairline limit {hairline}");
    let mut python = (0, f64::NAN);
    for (name, list) in [
        ("no seam", Vec::new()),
        ("beak bridge rays", beak.clone()),
        ("beak vertex ray", vertex),
    ] {
        let lay = Lay {
            shell: &s,
            rules: r,
            joints: &course.joints,
            pick: true,
            crown: &cr,
            seams: &list,
        };
        let mut out = LayOut::default();
        lay_strip(&lay, &mut out, &course.strip, &poly).unwrap();
        let got = report(name, &out, &list);
        if list.is_empty() {
            python = got;
        }
    }
    // The page's rows of this course (its sourceId), with the one nearest the joint.
    let StripId::Course(n) = course.strip.tag.strip else {
        panic!("a course")
    };
    let id = course_id(n);
    let page = read_section(&support::repo().join("studio/context"), "Roof").unwrap();
    let metas: Vec<u32> = (0..page.rows.meta.len())
        .filter(|&m| page.rows.meta[m].source_id == id)
        .map(|m| u32::try_from(m + 1).unwrap())
        .collect();
    let parts: Vec<_> = page.rows.parts.iter().filter(|p| metas.contains(&p.meta)).collect();
    let near = parts
        .iter()
        .map(|p| {
            let c = p.centre_f64();
            dist(Vec2::new(c[0], c[1]), JOINT)
        })
        .fold(f64::INFINITY, f64::min);
    println!(
        "page {id}: {} parts, the nearest centre {near:.2} from the point",
        parts.len()
    );
    // The Python's lay reproduced: the page's part count, and the accepted 0.608 joint at the named point (to its
    // three places).
    assert_eq!(python.0, parts.len());
    assert!((python.1 - ACCEPTED_JOINT).abs() < ACCEPTED_ROUND, "{}", python.1);
}

/// The square-end joint rule (P15's plan item 5): at the joint nearest the named point, the earlier plate's end lies
/// square on the joint point and the later plate's start corners all lie on or past that plane by JOINT_HAIR; the
/// joint's opening at its farther corners is the Python's measure (`_reaches`). Laid on the joint's own stretch,
/// which no seam crosses (the gate above), so the bridge split gives the same figure. It also prints the opening's two
/// terms and the two plates refitted on one across axis (the fold `_folds` makes, which the gate's aspect rule skips
/// here).
#[test]
fn course_85_square_end_rule() {
    let s = shell();
    let r = rules();
    let cr = crown(&s, &r).unwrap();
    let k = 1;
    let poly = python_poly(&s, k, &r);
    let pens = pencils(&s, k, &poly).unwrap();
    let (cpen, _) = pens;
    let off = cpen.sign * py_remainder((JOINT.y - cpen.focus.y).atan2(JOINT.x - cpen.focus.x) - cpen.a0, TURN);
    #[allow(clippy::cast_possible_truncation)]
    let i = (off / cpen.step).floor() as i64;
    let all = courses(k, pens, &r, 0).unwrap();
    let course = all.iter().find(|c| c.strip.tag.course == Some(i)).unwrap();
    let strip = &course.strip;
    let t = strip.t_of(JOINT).unwrap();
    let (_, _, ends) = stretches(strip, &poly)
        .unwrap()
        .into_iter()
        .find(|st| st.0 <= t && t <= st.1)
        .unwrap();
    let ends = ends.unwrap();
    let t0 = strip.t_of(ends[0][0]).unwrap().max(strip.t_of(ends[1][0]).unwrap());
    let t1 = strip.t_of(ends[0][1]).unwrap().min(strip.t_of(ends[1][1]).unwrap());
    let lay = Lay {
        shell: &s,
        rules: r,
        joints: &course.joints,
        pick: false,
        crown: &cr,
        seams: &[],
    };
    let mut out = LayOut::default();
    let cut = cuts(t0, t1, lay.joints, r.piece_max(), end_pieces(strip, t0, t1).unwrap());
    let refined = refine(&lay, strip, &cut).unwrap();
    let specs = chain(&lay, &mut out, strip, &ends, &refined, t0).unwrap();
    let python = joints(&lay, &mut out, &specs);
    let th = RoofDims::SHINGLE_T;
    let mut best: Option<(f64, f64, f64)> = None;
    for n in 0..specs.len().saturating_sub(1) {
        let (a, mut b) = (specs[n], specs[n + 1]);
        let joint = a.pl.at(Xz::new(a.x1, 0.0));
        let along = b.pl.x.dot(a.pl.x);
        let mut shift = f64::NEG_INFINITY;
        for zs in [-1.0, 1.0] {
            for ys in [-th / 2.0, th / 2.0] {
                let c = b.pl.at(Xz::new(b.x0, zs * b.hz)) + b.pl.y * ys;
                shift = shift.max((r.joint_hair() - (c - joint).dot(a.pl.x)) / along);
            }
        }
        b.x0 += shift;
        let square = -reaches(&a, &b, th).into_iter().fold(f64::INFINITY, f64::min);
        let opened = -reaches(&python[n], &python[n + 1], th)
            .into_iter()
            .fold(f64::INFINITY, f64::min);
        let d = dist(joint.plan(), JOINT);
        if best.is_none_or(|x| d < x.0) {
            best = Some((d, opened, square));
        }
    }
    let (d, opened, square) = best.unwrap();
    println!(
        "stretch t {t0:.2} to {t1:.2}, {} plates; the joint {d:.2} from the point: Python's rule {opened:.4}, \
         square-end rule {square:.4}",
        specs.len()
    );
    // The opening's two terms (`_overhang`: the thickness and the across axis), each plate's length over width (the
    // gate reads a bar from JOINT_ASPECT), and the two plates refitted on one across axis as `_folds` does.
    if let [a, b] = specs[..] {
        for (p, q) in [(a, b), (b, a)] {
            let thick = th / 2.0 * q.pl.y.dot(p.pl.x).abs();
            let across = q.hz * q.pl.z.dot(p.pl.x).abs();
            println!(
                "  overhang: thickness {thick:.4}, across {across:.4}; half / hz {:.3}",
                q.pl.half / q.hz
            );
        }
        let ja = a.pl.o - a.pl.x * a.pl.half;
        let jm = a.pl.o + a.pl.x * a.pl.half;
        let jb = b.pl.o + b.pl.x * b.pl.half;
        let span = (jb - ja).normalise().unwrap();
        let z = a.pl.z + b.pl.z;
        let z = (z - span * z.dot(span)).normalise().unwrap();
        let jn = jm - z * (jm - ja).dot(z);
        let refit = |s: &Spec, p: Plate| {
            let (e0, e1) = (s.pl.plan(Xz::new(s.x0, 0.0)), s.pl.plan(Xz::new(s.x1, 0.0)));
            Spec {
                pl: p,
                x0: p.plane_x(e0, 0.0),
                x1: p.plane_x(e1, 0.0),
                ..*s
            }
        };
        let fa = refit(&a, framed(&a.pl, ja, jn, z).unwrap());
        let fb = refit(&b, framed(&b.pl, jn, jb, z).unwrap());
        let opened = joints(&lay, &mut out, &[fa, fb]);
        let fold = -reaches(&opened[0], &opened[1], th)
            .into_iter()
            .fold(f64::INFINITY, f64::min);
        println!(
            "  one across axis: opening {fold:.4}, the joint point moved {:.4}",
            (jn - jm).length()
        );
        // The skin checks' two figures on both lays: every corner's height over S square to its plate (`_on_s`: the
        // band DECK_T to skin_up, ON_S_TOL = SAG_MAX either way), and how far a corner reaches past the strip's
        // edges (the laps; 0 inside). The boxes' corners and the end points on the end plates.
        let tol = r.sag_max();
        let band = (RoofDims::DECK_T - tol, RoofDims::skin_up() + tol);
        let mid_t = strip.point((t0 + t1) / 2.0).unwrap();
        let inward: Vec<f64> = strip.edges.iter().map(|e| e.e.cross(mid_t - e.o).signum()).collect();
        let figures = |sp: &[Spec], with_ends: bool| {
            let mut corners: Vec<(Plate, Vec3)> = Vec::new();
            for s in sp {
                for x in [s.x0, s.x1] {
                    for zs in [-s.hz, s.hz] {
                        for ys in [-th / 2.0, th / 2.0] {
                            corners.push((s.pl, s.pl.at(Xz::new(x, zs)) + s.pl.y * ys));
                        }
                    }
                }
            }
            let end_plates = if with_ends {
                vec![(sp[0].pl, 0), (sp[sp.len() - 1].pl, 1)]
            } else {
                Vec::new()
            };
            for (pl, at) in end_plates {
                for e in ends {
                    let q = e[at];
                    for ys in [-th / 2.0, th / 2.0] {
                        corners.push((pl, q.at_z(level(&pl, q)) + pl.y * ys));
                    }
                }
            }
            let (mut lo, mut hi, mut over) = (f64::INFINITY, f64::NEG_INFINITY, 0.0_f64);
            for (pl, p) in corners {
                let off = (p.z - s.height(p.plan()).unwrap()) * pl.y.z.abs();
                lo = lo.min(off);
                hi = hi.max(off);
                for (k, e) in strip.edges.iter().enumerate() {
                    over = over.max(-inward[k] * e.e.cross(p.plan() - e.o));
                }
            }
            (lo, hi, over)
        };
        for (name, sp) in [("Python's lay", &python), ("one across axis", &opened)] {
            for (part, with_ends) in [("boxes", false), ("boxes and end points", true)] {
                let (lo, hi, over) = figures(sp, with_ends);
                println!(
                    "  {name}, {part}: over S {lo:.4} to {hi:.4} (band {:.4} to {:.4}), past the edges {over:.4}",
                    band.0, band.1
                );
            }
        }
    }
    assert!((opened - ACCEPTED_JOINT).abs() < ACCEPTED_ROUND, "{opened}");
}
