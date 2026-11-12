//! L8, the show lines, on a synthetic tower drawn as the study draws its light lines: two bands, the junction roof and
//! the collar (its ring broken by an open run), each with its giwa and rail rings beside the lip; a steady tier line;
//! the chamfer `vline`s through three tiers, a steady core line, a collar line and one coincident copy. Checked: run
//! ids well-formed, unique and numbered from 001 per role in today's order; every played piece in exactly one run and
//! no steady one in any; each run's samples 1 to its count, one per strip, the strip's lowered parts sharing it; the
//! parts the lowering's own; no two parts of a run sharing a face plane over an area; the rings counter-clockwise in
//! plan under two turns (one a mirror of the other's sense), the broken ring starting after its break; the domains' and
//! the Show table's shape as the club reads them, each run its own element; a role switched off making no run; the
//! element map moving each played piece, and only those, to its run's element. Sampled by length at Kit's
//! `CHAMFER_SAMPLE` (`BAND_LIFT_RUN / EAVE_SEGS`): a chamfer box cut into `ceil(length / CHAMFER_SAMPLE)` equal parts
//! bottom up, abutting, within the box (under one sample, exactly two, between two and three, a tier); the runs, their
//! ids and the eave runs unchanged; each chamfer run's samples the sum of its boxes' cuts, one part each, each part
//! within its box; no face plane shared over an area; the sampled lowering writing each run part as its piece's row,
//! and a chamfer role switched off cutting nothing. By hand (ignored), on the three towers as the run builds and
//! places them: the runs per role, the samples and parts before and after the cut, the face-plane check, and the
//! sampled lowering through the element map putting each run's parts in its element; and the run inventory for the
//! movement data, written to the path in `SHOW_RUNS_OUT`.
//!
//! Run: `cargo test -p seoul-facades --test game_show` (from `tools/rs`); the towers by hand:
//! `cargo test -p seoul-facades --test game_show -- --ignored --nocapture count_the_towers_runs`; the inventory:
//! `SHOW_RUNS_OUT=<file> cargo test -p seoul-facades --test game_show -- --ignored write_the_run_inventory`.

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use geom::Vec3;
use kit::Kit;
use luaupage::{Value, parse_page};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;
use seoul_facades::FacadeError;
use seoul_facades::game::elements::{ElementError, ElementMap};
use seoul_facades::game::show::{
    DOMAIN_DIRECTION, DOMAIN_ORIGIN, HOUSE, ID_SEP, NUMBER_DIGITS, ShowKit, ShowOut, ShowRole, ShowRun, TOWER_RADIUS,
    Topology, chamfer_sample, show, show_sampled,
};
use seoul_facades::lower::boxes::{StudyBox, parts as box_parts, samples, solid, study_boxes, upright};
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::limits::SECTION_CORNERS;
use seoul_facades::lower::ring::segment;
use seoul_facades::lower::solid::Solid;
use seoul_facades::lower::{Coplanar, Placement, lower_sampled};
use seoul_facades::names::{Builder, ElementId, Helper, Mat, StudyTower};
use seoul_facades::page::show_plan::SHOW_PLAN_PATH;
use seoul_facades::run::place::{forms, placement};
use seoul_facades::run::stage1;
use seoul_facades::study::rooms::faces::GlassTex;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{GlassFaces, GlassSide, PieceTag, Prim, Tagged, Tower};
use seoul_towerkit::values::face_kit;
use seoul_towers::context::TowerContext;

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

/// Two faces facing one way agree to this (`studio/context/tests/seoul_towerkit_show_test.py`'s `TOL`, studs).
const TOL: f64 = 1e-6;
/// Two faces sharing less than this share no area (the same test's `AREA_TOL`, square studs).
const AREA_TOL: f64 = 1e-4;
/// The venue the club reads (`seoul_core`'s `VENUE_ID`).
const VENUE: &str = seoul_core::rows::names::VENUE_ID;

/// The study's sites the synthetic tower draws at (html lines at main eeda0bd9d).
const BAND: u32 = 598;
const TIER_LINE: u32 = 544;
const JUNCTION_EAVE: u32 = 613;
const JUNCTION_LIP: u32 = 614;
const COLLAR: u32 = 633;
const CHAMFER_LINE: u32 = 550;
const CORE_LINE: u32 = 562;

/// The synthetic outline: GUST's top block (`chamferRect(445, 340, 0.15)`).
const W: f64 = 445.0;
const D: f64 = 340.0;
const SHARE: f64 = 0.15;
/// The band's profile (`band(T, poly, y, 22, 30, 25, 25, 120, ...)`) and the collar's (`lipProf(10, 20, 15, 10)`, 80).
const BAND_LIP: [f64; 5] = [22.0, 30.0, 25.0, 25.0, 120.0];
const COLLAR_LIP: [f64; 5] = [10.0, 20.0, 15.0, 10.0, 80.0];
/// The collar's open run: the edge its ring skips (the stadium bay's face).
const OPEN_EDGE: usize = 2;
/// The tiers the chamfer lines run through, and their inset from a chamfer's ends (html line 550).
const TIERS: [[f64; 2]; 3] = [[130.0, 280.0], [290.0, 440.0], [450.0, 600.0]];
const LINE_INSET: f64 = 3.0;

fn place(tower: TowerKey, yaw_deg: f64) -> Placement {
    Placement {
        tower,
        centre: [1460.116, 231.491],
        yaw_deg,
    }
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

/// One edge of `poly`: its start, unit direction, unit normal (the study's `[-e1, e0]`) and length.
fn edge(poly: &[[f64; 2]], i: usize) -> ([f64; 2], [f64; 2], [f64; 2], f64) {
    let (a, b) = (poly[i], poly[(i + 1) % poly.len()]);
    let l = (b[0] - a[0]).hypot(b[1] - a[1]);
    let e = [(b[0] - a[0]) / l, (b[1] - a[1]) / l];
    (a, e, [-e[1], e[0]], l)
}

/// `lipProf(p, t, lift, extra)` at lift `f` (html line 345).
fn lip(p: [f64; 5], f: f64) -> [[f64; 2]; 4] {
    let (o, y) = (p[0] + p[3] * f, p[1] + p[2] * f);
    [[o - 3.0, y], [o + 0.7, y - 1.0], [o + 0.7, y + 2.6], [o - 3.0, y + 2.6]]
}

/// A flat rectangle profile (the rail's and giwa's stand-ins beside the lip: what matters is that they come between).
fn plain(_: f64) -> [[f64; 2]; 4] {
    [[0.0, 0.0], [1.0, 0.0], [1.0, 1.0], [0.0, 1.0]]
}

/// The study's `ring` sweep (html line 307) round `poly` (odd edges chamfers) as `(edge, corners, lifted)` per
/// segment, skipping the edge `open` (an open run).
fn sweep(
    poly: &[[f64; 2]],
    y: f64,
    prof: &dyn Fn(f64) -> [[f64; 2]; 4],
    lift_len: f64,
    open: Option<usize>,
) -> Vec<(usize, [[f64; 3]; 8], bool)> {
    let n = poly.len();
    let chamfer = |i: usize| i % 2 == 1;
    let mit = |n1: [f64; 2], n2: [f64; 2]| {
        let k = 1.0 + n1[0] * n2[0] + n1[1] * n2[1];
        [(n1[0] + n2[0]) / k, (n1[1] + n2[1]) / k]
    };
    let g = |t: f64| if t < 1.0 { (1.0 - t) * (1.0 - t) } else { 0.0 };
    let mut out = Vec::new();
    for i in (0..n).filter(|i| Some(*i) != open) {
        let (a, e, nn, l) = edge(poly, i);
        let b = poly[(i + 1) % n];
        let (prev, next) = (edge(poly, (i + n - 1) % n), edge(poly, (i + 1) % n));
        let (sl, el) = (chamfer((i + n - 1) % n), chamfer((i + 1) % n));
        let mut rows: Vec<(f64, f64)> = Vec::new();
        if chamfer(i) {
            rows.extend([(0.0, 1.0), (l / 2.0, 1.35), (l, 1.0)]);
        } else {
            let mut ss = vec![0.0, l];
            for k in 1..=6 {
                let s = lift_len * f64::from(k) / 6.0;
                if s < l / 2.0 - 1.0 {
                    ss.extend([s, l - s]);
                }
            }
            ss.sort_by(f64::total_cmp);
            for s in ss {
                let f = (if sl { g(s / lift_len) } else { 0.0 }).max(if el { g((l - s) / lift_len) } else { 0.0 });
                rows.push((s, f));
            }
        }
        let (m0, m1) = (mit(prev.2, nn), mit(nn, next.2));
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
            out.push((i, c, w[0].1 > 0.0 || w[1].1 > 0.0));
        }
    }
    out
}

/// The synthetic tower and what it should give.
struct Drawn {
    tower: Tower,
    prims: Vec<Prim>,
    /// The played pieces, by role.
    played: BTreeMap<PieceTag, ShowRole>,
    /// The steady line pieces (and the coincident copy, which the lowering merges into its twin).
    steady: BTreeSet<PieceTag>,
    /// Each eave segment's corners, by tag.
    corners: BTreeMap<PieceTag, [[f64; 3]; 8]>,
    /// The collar's segments' tags.
    collar: BTreeSet<PieceTag>,
}

/// Tags pieces as the study's cursor does: per site, the next call.
#[derive(Default)]
struct Cursor(BTreeMap<u32, u32>);

impl Cursor {
    fn tag(&mut self, builder: Builder, helper: Helper, site: u32, pieces: u32) -> PieceTag {
        let call = self.0.entry(site).or_default();
        let tag = PieceTag {
            builder,
            helper,
            site,
            call: *call,
        };
        *call += pieces;
        tag
    }
}

/// A ring call: its segments pushed as primitive records, each tagged with its first triangle's tag.
fn ring_call(
    d: &mut Drawn,
    cur: &mut Cursor,
    mat: Mat,
    at: (Helper, u32),
    segs: &[(usize, [[f64; 3]; 8], bool)],
) -> Vec<PieceTag> {
    let mut tags = Vec::new();
    for (_, c, lifted) in segs {
        let tag = cur.tag(Builder::Gust, at.0, at.1, 8);
        d.prims.push(Prim::RingSegment {
            mat,
            tag,
            corners: *c,
            lifted: *lifted,
        });
        tags.push(tag);
    }
    tags
}

/// `fbox(T, 'line', f, u, (ya + yb) / 2, d, 3, yb - ya, 1.2)` on edge `i` of `poly` (`vline`, html line 364).
fn vline(poly: &[[f64; 2]], i: usize, u: f64, ya: f64, yb: f64) -> [f64; 16] {
    let (a, e, n, _) = edge(poly, i);
    let (w, h, t, d) = (3.0, yb - ya, 1.2, 0.7);
    let x = a[0] + e[0] * u + n[0] * d;
    let z = a[1] + e[1] * u + n[1] * d;
    [
        e[0] * w,
        0.0,
        e[1] * w,
        0.0, //
        0.0,
        h,
        0.0,
        0.0, //
        n[0] * t,
        0.0,
        n[1] * t,
        0.0, //
        x,
        (ya + yb) / 2.0,
        z,
        1.0,
    ]
}

fn draw() -> Drawn {
    let poly = chamfer_rect(W, D, SHARE);
    let mut d = Drawn {
        tower: Tower::new(),
        prims: Vec::new(),
        played: BTreeMap::new(),
        steady: BTreeSet::new(),
        corners: BTreeMap::new(),
        collar: BTreeSet::new(),
    };
    let mut cur = Cursor::default();
    let lip_of = |p: [f64; 5]| move |f: f64| lip(p, f);
    // Two bands: giwa, lip, rail, as `band` draws them.
    for y in [650.0, 1310.0] {
        ring_call(
            &mut d,
            &mut cur,
            Mat::Giwa,
            (Helper::Band, BAND),
            &sweep(&poly, y, &plain, BAND_LIP[4], None),
        );
        let segs = sweep(&poly, y, &lip_of(BAND_LIP), BAND_LIP[4], None);
        for (t, s) in ring_call(&mut d, &mut cur, Mat::Line, (Helper::Band, BAND), &segs)
            .into_iter()
            .zip(&segs)
        {
            d.played.insert(t, ShowRole::Eave);
            d.corners.insert(t, s.1);
        }
        ring_call(
            &mut d,
            &mut cur,
            Mat::Rail,
            (Helper::Band, BAND),
            &sweep(&poly, y, &plain, BAND_LIP[4], None),
        );
    }
    // A tier's eave line: steady.
    let segs = sweep(&poly, 400.0, &lip_of(BAND_LIP), BAND_LIP[4], None);
    let tier = ring_call(&mut d, &mut cur, Mat::Line, (Helper::Inline, TIER_LINE), &segs);
    d.steady.extend(tier);
    // The junction roof: giwa then its lip.
    ring_call(
        &mut d,
        &mut cur,
        Mat::Giwa,
        (Helper::Inline, JUNCTION_EAVE),
        &sweep(&poly, 2090.0, &plain, 80.0, None),
    );
    let segs = sweep(&poly, 2090.0, &lip_of(BAND_LIP), 80.0, None);
    for (t, s) in ring_call(&mut d, &mut cur, Mat::Line, (Helper::Inline, JUNCTION_LIP), &segs)
        .into_iter()
        .zip(&segs)
    {
        d.played.insert(t, ShowRole::Eave);
        d.corners.insert(t, s.1);
    }
    // The collar: giwa, then its lip broken by the open run.
    ring_call(
        &mut d,
        &mut cur,
        Mat::Giwa,
        (Helper::Collar, COLLAR),
        &sweep(&poly, 110.0, &plain, 80.0, Some(OPEN_EDGE)),
    );
    let segs = sweep(&poly, 110.0, &lip_of(COLLAR_LIP), COLLAR_LIP[4], Some(OPEN_EDGE));
    for (t, s) in ring_call(&mut d, &mut cur, Mat::Line, (Helper::Collar, COLLAR), &segs)
        .into_iter()
        .zip(&segs)
    {
        d.played.insert(t, ShowRole::Eave);
        d.corners.insert(t, s.1);
        d.collar.insert(t);
    }
    // The chamfer lines through the tiers, a core line on each main face, a collar line.
    let push = |d: &mut Drawn, cur: &mut Cursor, helper: Helper, site: u32, m: [f64; 16]| {
        let tag = cur.tag(Builder::Gust, helper, site, 1);
        d.tower.boxes.entry(Mat::Line).push(Tagged { piece: m, tag });
        tag
    };
    for [ya, yb] in TIERS {
        for i in (0..poly.len()).filter(|i| i % 2 == 1) {
            let l = edge(&poly, i).3;
            for u in [LINE_INSET, l - LINE_INSET] {
                let t = push(
                    &mut d,
                    &mut cur,
                    Helper::Vline,
                    CHAMFER_LINE,
                    vline(&poly, i, u, ya, yb),
                );
                d.played.insert(t, ShowRole::Chamfer);
            }
        }
        for i in (0..poly.len()).filter(|i| i % 2 == 0) {
            let l = edge(&poly, i).3;
            let t = push(
                &mut d,
                &mut cur,
                Helper::Vline,
                CORE_LINE,
                vline(&poly, i, l / 2.0, ya, yb),
            );
            d.steady.insert(t);
        }
    }
    let t = push(
        &mut d,
        &mut cur,
        Helper::Collar,
        COLLAR,
        vline(&poly, 0, 20.0, 12.0, 88.0),
    );
    d.steady.insert(t);
    // A coincident copy of the first chamfer line: the lowering keeps the first, so the copy is in no run.
    let first = vline(&poly, 1, LINE_INSET, TIERS[0][0], TIERS[0][1]);
    let t = push(&mut d, &mut cur, Helper::Vline, CHAMFER_LINE, first);
    d.steady.insert(t);
    d
}

fn run_both(d: &Drawn, p: &Placement) -> ShowOut {
    show(&d.tower, &d.prims, p, ShowRole::ALL).unwrap()
}

fn placements() -> [Placement; 2] {
    [place(TowerKey::Gust, 29.072), place(TowerKey::Needle, 270.0)]
}

#[test]
fn run_ids_are_well_formed_unique_and_numbered_per_role() {
    let d = draw();
    for p in placements() {
        let out = run_both(&d, &p);
        let ids: Vec<&str> = out.runs.iter().map(|r| r.id.as_str()).collect();
        assert_eq!(ids.iter().collect::<BTreeSet<_>>().len(), ids.len(), "ids unique");
        let mut next: BTreeMap<ShowRole, u32> = BTreeMap::new();
        for r in &out.runs {
            let parts: Vec<&str> = r.id.split(ID_SEP).collect();
            assert_eq!(parts.len(), 4, "{}", r.id);
            assert_eq!(parts[0], HOUSE);
            assert_eq!(parts[1], p.tower.key());
            assert_eq!(parts[2], r.role.as_str());
            assert_eq!(parts[3].len(), NUMBER_DIGITS);
            let n = next.entry(r.role).or_insert(1);
            assert_eq!(parts[3].parse::<u32>().unwrap(), *n, "{} numbered in order", r.id);
            assert_eq!(
                r.element,
                ElementId::show_run(p.tower, r.role, *n),
                "{} is its own element",
                r.id
            );
            *n += 1;
        }
        let roles: Vec<ShowRole> = out.runs.iter().map(|r| r.role).collect();
        assert!(roles.windows(2).all(|w| w[0] <= w[1]), "eave runs, then chamfer runs");
        // Two bands, the junction lip and the collar; 4 chamfers x 2 lines.
        assert_eq!(next[&ShowRole::Eave] - 1, 4);
        assert_eq!(next[&ShowRole::Chamfer] - 1, 8);
    }
}

#[test]
fn every_played_piece_is_in_exactly_one_run_and_no_steady_one_in_any() {
    let d = draw();
    let out = run_both(&d, &placements()[0]);
    let mut seen: BTreeMap<PieceTag, Vec<&str>> = BTreeMap::new();
    for r in &out.runs {
        for tag in r.parts.iter().map(|p| p.tag).collect::<BTreeSet<_>>() {
            seen.entry(tag).or_default().push(&r.id);
            assert_eq!(
                d.played.get(&tag),
                Some(&r.role),
                "{tag:?} plays in {} as its role",
                r.id
            );
        }
    }
    for tag in d.played.keys() {
        assert_eq!(seen.get(tag).map_or(0, Vec::len), 1, "{tag:?} in exactly one run");
    }
    for tag in &d.steady {
        assert!(!seen.contains_key(tag), "steady {tag:?} in a run");
    }
}

#[test]
fn samples_run_one_per_strip_and_the_parts_are_the_lowerings() {
    let d = draw();
    let p = placements()[0];
    let out = run_both(&d, &p);
    let boxes: BTreeMap<PieceTag, [f64; 16]> = d
        .tower
        .boxes
        .iter()
        .flat_map(|(_, v)| v.iter().map(|b| (b.tag, b.piece)))
        .collect();
    for r in &out.runs {
        let mut strips: BTreeMap<u32, BTreeSet<PieceTag>> = BTreeMap::new();
        let mut parts: BTreeMap<PieceTag, Vec<(usize, Solid)>> = BTreeMap::new();
        for part in &r.parts {
            assert_eq!(part.domain, r.id);
            strips.entry(part.sample).or_default().insert(part.tag);
            parts.entry(part.tag).or_default().push((part.part, part.solid));
        }
        let want: Vec<u32> = (1..=r.sample_count).collect();
        assert_eq!(
            strips.keys().copied().collect::<Vec<_>>(),
            want,
            "{} samples 1..count",
            r.id
        );
        assert!(strips.values().all(|t| t.len() == 1), "{}: one piece a sample", r.id);
        let samples: Vec<u32> = r.parts.iter().map(|p| p.sample).collect();
        assert!(
            samples.windows(2).all(|w| w[0] <= w[1]),
            "{}: parts in sample order",
            r.id
        );
        for (tag, got) in parts {
            let ring = d.prims.iter().find_map(|prim| match prim {
                Prim::RingSegment {
                    tag: t,
                    corners,
                    lifted,
                    ..
                } if *t == tag => Some((corners, *lifted)),
                _ => None,
            });
            let lowered: Vec<Solid> = match ring {
                Some((c, lifted)) => segment(Mat::Line, c, lifted, tag, &p)
                    .unwrap()
                    .parts
                    .into_iter()
                    .map(|(_, s)| s)
                    .collect(),
                None => vec![
                    solid(
                        &StudyBox {
                            mat: Mat::Line,
                            m: boxes[&tag],
                            tag,
                        },
                        &p,
                    )
                    .unwrap(),
                ],
            };
            let want: Vec<(usize, Solid)> = lowered.into_iter().enumerate().collect();
            assert_eq!(got, want, "{tag:?}'s parts are the lowering's");
        }
    }
    let chamfer: Vec<u32> = out
        .runs
        .iter()
        .filter(|r| r.role == ShowRole::Chamfer)
        .map(|r| r.sample_count)
        .collect();
    assert!(
        chamfer.iter().all(|n| *n == 3),
        "each chamfer line through its three tiers: {chamfer:?}"
    );
}

/// A part's faces: (outward unit normal, corners).
fn faces(s: &Solid) -> Vec<(Vec3, Vec<Vec3>)> {
    let [u, v, w] = s.axes;
    let [sx, sy, sz] = s.size.map(|x| x / 2.0);
    let at = |a: f64, b: f64, c: f64| s.centre + u * a + v * b + w * c;
    match s.shape {
        Shape::Wedge => {
            // The right angle on the -v, -w edge, the legs along +v and +w (`lower::solid`).
            let (r, p, q) = ((-sy, -sz), (sy, -sz), (-sy, sz));
            let tri = |a: f64| vec![at(a, r.0, r.1), at(a, p.0, p.1), at(a, q.0, q.1)];
            let rect = |m: (f64, f64), n: (f64, f64)| {
                vec![at(-sx, m.0, m.1), at(sx, m.0, m.1), at(sx, n.0, n.1), at(-sx, n.0, n.1)]
            };
            let slope = (v * s.size[2] + w * s.size[1]).normalise().unwrap();
            vec![
                (-u, tri(-sx)),
                (u, tri(sx)),
                (-w, rect(r, p)),
                (-v, rect(r, q)),
                (slope, rect(p, q)),
            ]
        }
        _ => {
            let axes = [(u, sx), (v, sy), (w, sz)];
            let mut out = Vec::new();
            for k in 0..3 {
                let (n, h) = axes[k];
                let (a, ha) = axes[(k + 1) % 3];
                let (b, hb) = axes[(k + 2) % 3];
                for sign in [1.0, -1.0] {
                    let c = s.centre + n * (sign * h);
                    let quad = vec![
                        c - a * ha - b * hb,
                        c + a * ha - b * hb,
                        c + a * ha + b * hb,
                        c - a * ha + b * hb,
                    ];
                    out.push((n * sign, quad));
                }
            }
            out
        }
    }
}

/// A convex polygon in a plane's 2D basis, counter-clockwise.
fn flat(poly: &[Vec3], e1: Vec3, e2: Vec3) -> Vec<(f64, f64)> {
    let mut pts: Vec<(f64, f64)> = poly.iter().map(|p| (p.dot(e1), p.dot(e2))).collect();
    if area(&pts) < 0.0 {
        pts.reverse();
    }
    pts
}

fn area(p: &[(f64, f64)]) -> f64 {
    (0..p.len())
        .map(|k| {
            let (a, b) = (p[k], p[(k + 1) % p.len()]);
            a.0 * b.1 - b.0 * a.1
        })
        .sum::<f64>()
        / 2.0
}

/// The area two coplanar convex faces share (`seoul_towerkit_show_test.py`'s `_shared_area`, any convex faces).
fn shared(f: &[Vec3], g: &[Vec3], n: Vec3) -> f64 {
    let e1 = (f[1] - f[0]).normalise().unwrap();
    let e2 = n.cross(e1);
    let (mut poly, clip) = (flat(f, e1, e2), flat(g, e1, e2));
    for k in 0..clip.len() {
        let (a, b) = (clip[k], clip[(k + 1) % clip.len()]);
        let side = |p: (f64, f64)| (b.0 - a.0) * (p.1 - a.1) - (b.1 - a.1) * (p.0 - a.0);
        let mut out = Vec::new();
        for i in 0..poly.len() {
            let (p, q) = (poly[i], poly[(i + 1) % poly.len()]);
            let (sp, sq) = (side(p), side(q));
            if sp >= 0.0 {
                out.push(p);
            }
            if (sp >= 0.0) != (sq >= 0.0) {
                let t = sp / (sp - sq);
                out.push((p.0 + (q.0 - p.0) * t, p.1 + (q.1 - p.1) * t));
            }
        }
        poly = out;
        if poly.len() < 3 {
            return 0.0;
        }
    }
    area(&poly).abs()
}

#[test]
fn no_two_parts_of_a_run_share_a_face_plane_over_an_area() {
    let d = draw();
    for p in placements() {
        let out = run_both(&d, &p);
        for r in &out.runs {
            let fs: Vec<Vec<(Vec3, Vec<Vec3>)>> = r.parts.iter().map(|part| faces(&part.solid)).collect();
            for i in 0..fs.len() {
                for j in i + 1..fs.len() {
                    for (n, f) in &fs[i] {
                        for (m, g) in &fs[j] {
                            let coplanar = n.dot(*m) > 1.0 - TOL && (n.dot(f[0]) - m.dot(g[0])).abs() < TOL;
                            let a = if coplanar { shared(f, g, *n) } else { 0.0 };
                            assert!(
                                a <= AREA_TOL,
                                "{}: parts {:?}/{} and {:?}/{} share {a} square studs of one face plane",
                                r.id,
                                r.parts[i].tag,
                                r.parts[i].part,
                                r.parts[j].tag,
                                r.parts[j].part
                            );
                        }
                    }
                }
            }
        }
    }
}

/// A ring segment's section centres in plan, at its two rows.
fn ends(c: &[[f64; 3]; 8], p: &Placement) -> (Vec3, Vec3) {
    let mean = |r: &[[f64; 3]]| r.iter().fold(Vec3::ZERO, |acc, x| acc + p.point(*x)) * (1.0 / SECTION_CORNERS as f64);
    (mean(&c[..SECTION_CORNERS]), mean(&c[SECTION_CORNERS..]))
}

#[test]
fn rings_turn_counter_clockwise_in_plan_and_a_broken_ring_starts_after_its_break() {
    let d = draw();
    for p in placements() {
        let centre = Vec3::new(p.centre[0], p.centre[1], 0.0);
        let out = run_both(&d, &p);
        for r in out.runs.iter().filter(|r| r.role == ShowRole::Eave) {
            assert_eq!(r.topology, Topology::Ring);
            let strips: Vec<PieceTag> = {
                let mut v: Vec<PieceTag> = Vec::new();
                for part in &r.parts {
                    if v.last() != Some(&part.tag) {
                        v.push(part.tag);
                    }
                }
                v
            };
            // Each strip's ends in its sample's direction: a strip runs from the end it shares with the one before.
            let raw: Vec<(Vec3, Vec3)> = strips.iter().map(|t| ends(&d.corners[t], &p)).collect();
            let oriented: Vec<(Vec3, Vec3)> = (0..raw.len())
                .map(|k| {
                    let (a, b) = raw[k];
                    let next = raw[(k + 1) % raw.len()];
                    let meets = |x: Vec3| (x - next.0).length().min((x - next.1).length());
                    if meets(b) <= meets(a) { (a, b) } else { (b, a) }
                })
                .collect();
            let turn: f64 = oriented
                .iter()
                .map(|(a, b)| (*a - centre).plan().cross((*b - centre).plan()))
                .sum();
            assert!(
                turn > 0.0,
                "{} turns counter-clockwise in plan (yaw {})",
                r.id,
                p.yaw_deg
            );
            let n = oriented.len();
            let joined: Vec<bool> = (0..n)
                .map(|k| (oriented[k].1 - oriented[(k + 1) % n].0).length() < TOL)
                .collect();
            let broken = strips.iter().all(|t| d.collar.contains(t));
            if broken {
                assert!(
                    joined[..n - 1].iter().all(|j| *j),
                    "{}: one stretch from sample 1",
                    r.id
                );
                assert!(
                    !joined[n - 1],
                    "{}: its break between the last sample and the first",
                    r.id
                );
            } else {
                assert!(joined.iter().all(|j| *j), "{}: closed", r.id);
            }
        }
        // Closed rings bottom up, then the broken collar.
        let eave_low: Vec<f64> = out
            .runs
            .iter()
            .filter(|r| r.role == ShowRole::Eave)
            .map(|r| r.parts.iter().map(|x| x.solid.centre.z).fold(f64::INFINITY, f64::min))
            .collect();
        assert!(
            eave_low[0] < eave_low[1] && eave_low[1] < eave_low[2],
            "closed rings bottom up: {eave_low:?}"
        );
        assert!(
            out.runs[3].parts.iter().all(|x| d.collar.contains(&x.tag)),
            "the broken collar last"
        );
    }
}

#[test]
fn the_domains_and_show_table_are_in_the_shape_the_club_reads() {
    let d = draw();
    let p = placements()[0];
    let out = run_both(&d, &p);
    assert_eq!(out.show.venue, VENUE);
    assert_eq!(out.arch_domains.len(), out.runs.len());
    assert_eq!(out.show.runs.len(), out.runs.len());
    for ((r, dom), row) in out.runs.iter().zip(&out.arch_domains).zip(&out.show.runs) {
        assert_eq!(dom.id, r.id);
        assert_eq!(dom.group, p.tower.key());
        assert_eq!(dom.topology, r.role.topology());
        assert_eq!(
            dom.topology.as_str(),
            if r.role == ShowRole::Eave { "ring" } else { "path" }
        );
        assert!(dom.sample_count >= 1 && dom.sample_count == r.sample_count);
        assert_eq!((dom.origin, dom.direction), (DOMAIN_ORIGIN, DOMAIN_DIRECTION));
        assert_eq!((dom.origin, dom.direction, dom.radius), (0, 1, TOWER_RADIUS));
        assert_eq!(TOWER_RADIUS, 1.0);
        assert_eq!((row.model, row.run.as_str()), (r.element, r.id.as_str()));
    }
}

#[test]
fn a_role_switched_off_makes_no_run() {
    let d = draw();
    let p = placements()[0];
    let eaves = show(&d.tower, &d.prims, &p, &[ShowRole::Eave]).unwrap();
    assert!(eaves.runs.iter().all(|r| r.role == ShowRole::Eave) && eaves.runs.len() == 4);
    let none = show(&d.tower, &d.prims, &p, &[]).unwrap();
    assert!(none.runs.is_empty() && none.arch_domains.is_empty() && none.show.runs.is_empty());
}

/// GUST's glass slices' site (html line 541): the slice the element map places the synthetic tower's pieces by.
const GLASS_SLICE: u32 = 541;

#[test]
fn the_element_map_moves_each_played_piece_to_its_run() {
    let mut d = draw();
    let poly = chamfer_rect(W, D, SHARE);
    let side = GlassSide {
        tex: GlassTex::Glass0,
        uo: 0.0,
        us: 1.0,
        vo: 0.0,
        run: 0.0,
    };
    // One glass slice over the drawing's height, which the map places every piece by.
    d.prims.push(Prim::Prism {
        mat: Mat::Glass,
        tag: Cursor::default().tag(Builder::Gust, Helper::GlassSlices, GLASS_SLICE, 1),
        pb: poly.clone(),
        pt: poly.clone(),
        y0: TIERS[0][0],
        y1: TIERS[2][1],
        caps: false,
        glass: Some(GlassFaces {
            sides: vec![side; poly.len()],
        }),
    });
    let p = placements()[0];
    let out = run_both(&d, &p);
    let before = ElementMap::of(p.tower, &d.tower, &d.prims).unwrap();
    let mut map = before.clone();
    map.assign_runs(&out).unwrap();
    let mut run_of: BTreeMap<PieceTag, ElementId> = BTreeMap::new();
    for r in &out.runs {
        run_of.extend(r.parts.iter().map(|part| (part.tag, r.element)));
    }
    assert!(!run_of.is_empty());
    for (tag, placed) in map.all() {
        match run_of.get(tag) {
            Some(run) => assert_eq!(placed.id, *run, "{tag:?} in its run"),
            None => assert_eq!(placed.id, before.element_of(tag), "{tag:?} stays in its facade element"),
        }
        assert_eq!(placed.slot, before.placed(tag).unwrap().slot, "{tag:?} keeps its slot");
    }
    // Assigning again changes nothing; a steady piece in a run is an error.
    let again = map.clone();
    map.assign_runs(&out).unwrap();
    assert_eq!(map, again);
    let steady = *d.steady.iter().next().unwrap();
    let mut wrong = out.clone();
    wrong.runs[0].parts[0].tag = steady;
    assert!(matches!(
        before.clone().assign_runs(&wrong),
        Err(FacadeError::Elements(ElementError::RunPiece { .. }))
    ));
}

/// The largest area two parts of one run share on one face plane (the face-plane check's measure).
fn worst_shared(r: &ShowRun) -> f64 {
    let fs: Vec<Vec<(Vec3, Vec<Vec3>)>> = r.parts.iter().map(|part| faces(&part.solid)).collect();
    let mut worst = 0.0f64;
    for i in 0..fs.len() {
        for j in i + 1..fs.len() {
            for (n, f) in &fs[i] {
                for (m, g) in &fs[j] {
                    if n.dot(*m) > 1.0 - TOL && (n.dot(f[0]) - m.dot(g[0])).abs() < TOL {
                        worst = worst.max(shared(f, g, *n));
                    }
                }
            }
        }
    }
    worst
}

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Kit's `CHAMFER_SAMPLE` (`BAND_LIFT_RUN / EAVE_SEGS`).
fn kit_sample() -> f64 {
    chamfer_sample(&face_kit(&Kit::load(&repo()).unwrap()).unwrap())
}

/// The study boxes by tag.
fn boxes_of(t: &Tower) -> BTreeMap<PieceTag, StudyBox> {
    study_boxes(t).into_iter().map(|b| (b.tag, b)).collect()
}

/// Whether `part` lies within `whole` (every corner inside its box, to [`TOL`]).
fn within(part: &Solid, whole: &Solid) -> bool {
    let [u, v, w] = part.axes;
    let h = part.size.map(|x| x / 2.0);
    let signs = [-1.0, 1.0];
    signs.iter().all(|a| {
        signs.iter().all(|b| {
            signs.iter().all(|c| {
                let p = part.centre + u * (a * h[0]) + v * (b * h[1]) + w * (c * h[2]) - whole.centre;
                (0..3).all(|k| p.dot(whole.axes[k]).abs() <= whole.size[k] / 2.0 + TOL)
            })
        })
    })
}

/// Checks a sampled show against the uncut one on tower `t`: the same runs and eave runs, and each chamfer run's
/// samples by length (the module doc). Returns the samples and parts the cut adds.
fn check_sampled(t: &Tower, plain: &ShowOut, cut: &ShowOut, place: &Placement, sample: f64) -> (u32, usize) {
    let boxes = boxes_of(t);
    let ids = |o: &ShowOut| {
        o.runs
            .iter()
            .map(|r| (r.id.clone(), r.role, r.element))
            .collect::<Vec<_>>()
    };
    assert_eq!(ids(plain), ids(cut), "the runs, their ids and order unchanged");
    assert_eq!(plain.arch_domains.len(), cut.arch_domains.len());
    let (mut samples_added, mut parts_added) = (0, 0);
    for (a, r) in plain.runs.iter().zip(&cut.runs) {
        if r.role == ShowRole::Eave {
            assert_eq!(a, r, "{}: an eave run unchanged", r.id);
            continue;
        }
        assert!(!r.closed && r.topology == Topology::Path, "{}: an open path", r.id);
        let mut tags: Vec<PieceTag> = Vec::new();
        for p in &r.parts {
            if tags.last() != Some(&p.tag) {
                tags.push(p.tag);
            }
        }
        let want: usize = tags
            .iter()
            .map(|tag| {
                let whole = solid(&boxes[tag], place).unwrap();
                samples(whole.size[upright(&whole).0], sample)
            })
            .sum();
        assert_eq!(r.sample_count as usize, want, "{}: the sum of its boxes' cuts", r.id);
        assert_eq!(r.parts.len(), want, "{}: one part a sample", r.id);
        let numbers: Vec<u32> = r.parts.iter().map(|p| p.sample).collect();
        assert_eq!(
            numbers,
            (1..=r.sample_count).collect::<Vec<_>>(),
            "{}: samples 1..count",
            r.id
        );
        for p in &r.parts {
            let b = &boxes[&p.tag];
            let lowered = box_parts(b, place, Some(sample)).unwrap();
            assert_eq!(
                p.solid, lowered[p.part],
                "{}: {:?}/{} is the lowering's",
                r.id, p.tag, p.part
            );
            assert!(
                within(&p.solid, &solid(b, place).unwrap()),
                "{}: a sample within its box",
                r.id
            );
        }
        let z: Vec<f64> = r.parts.iter().map(|p| p.solid.centre.z).collect();
        assert!(z.windows(2).all(|w| w[0] < w[1]), "{}: samples bottom up", r.id);
        samples_added += r.sample_count - a.sample_count;
        parts_added += r.parts.len() - a.parts.len();
    }
    (samples_added, parts_added)
}

#[test]
fn a_chamfer_box_is_cut_into_equal_parts_by_length() {
    let s = kit_sample();
    let poly = chamfer_rect(W, D, SHARE);
    let p = placements()[0];
    let tag = Cursor::default().tag(Builder::Gust, Helper::Vline, CHAMFER_LINE, 1);
    let tier = TIERS[0][1] - TIERS[0][0];
    // Under one sample, exactly two, between two and three, and a tier.
    for (length, n) in [
        (s / 2.0, 1),
        (2.0 * s, 2),
        (2.0 * s + s / 2.0, 3),
        (tier, (tier / s).ceil() as usize),
    ] {
        let b = StudyBox {
            mat: Mat::Line,
            m: vline(&poly, 1, LINE_INSET, TIERS[0][0], TIERS[0][0] + length),
            tag,
        };
        let whole = solid(&b, &p).unwrap();
        assert_eq!(
            box_parts(&b, &p, None).unwrap(),
            vec![whole],
            "no sample: the box whole"
        );
        let got = box_parts(&b, &p, Some(s)).unwrap();
        assert_eq!(got.len(), n, "a {length} stud line in {n} parts");
        let (k, up) = upright(&whole);
        let ends = |x: &Solid| (x.centre - up * (x.size[k] / 2.0), x.centre + up * (x.size[k] / 2.0));
        assert!(
            (ends(&got[0]).0 - ends(&whole).0).length() < TOL,
            "from the box's bottom"
        );
        assert!((ends(&got[n - 1]).1 - ends(&whole).1).length() < TOL, "to its top");
        for (i, part) in got.iter().enumerate() {
            assert_eq!((part.shape, part.axes), (whole.shape, whole.axes));
            for j in 0..3 {
                let want = if j == k { length / n as f64 } else { whole.size[j] };
                assert!((part.size[j] - want).abs() < TOL, "part {i}'s size {j}");
            }
            assert!(within(part, &whole));
            if i + 1 < n {
                assert!(
                    (ends(part).1 - ends(&got[i + 1]).0).length() < TOL,
                    "parts abut, bottom up"
                );
            }
        }
    }
    let b = StudyBox {
        mat: Mat::Line,
        m: vline(&poly, 1, LINE_INSET, TIERS[0][0], TIERS[0][1]),
        tag,
    };
    for bad in [0.0, -s, f64::NAN] {
        assert!(box_parts(&b, &p, Some(bad)).is_err(), "a sample of {bad} refused");
    }
}

#[test]
fn sampled_chamfer_runs_sample_by_length_and_keep_their_runs() {
    let s = kit_sample();
    let d = draw();
    let kit = ShowKit {
        roles: ShowRole::ALL,
        chamfer_sample: s,
    };
    for p in placements() {
        let plain = run_both(&d, &p);
        let cut = show_sampled(&d.tower, &d.prims, &p, &kit).unwrap();
        let (samples_added, _) = check_sampled(&d.tower, &plain, &cut, &p, s);
        assert!(samples_added > 0, "the tiers are longer than a sample");
        for r in &cut.runs {
            let a = worst_shared(r);
            assert!(
                a <= AREA_TOL,
                "{}: two parts share {a} square studs of one face plane",
                r.id
            );
        }
        for (r, dom) in cut.runs.iter().zip(&cut.arch_domains) {
            assert_eq!(dom.sample_count, r.sample_count);
        }
    }
}

#[test]
fn the_sampled_lowering_writes_each_run_part_as_its_row() {
    let s = kit_sample();
    let mut d = draw();
    let poly = chamfer_rect(W, D, SHARE);
    let side = GlassSide {
        tex: GlassTex::Glass0,
        uo: 0.0,
        us: 1.0,
        vo: 0.0,
        run: 0.0,
    };
    d.prims.push(Prim::Prism {
        mat: Mat::Glass,
        tag: Cursor::default().tag(Builder::Gust, Helper::GlassSlices, GLASS_SLICE, 1),
        pb: poly.clone(),
        pt: poly.clone(),
        y0: TIERS[0][0],
        y1: TIERS[2][1],
        caps: false,
        glass: Some(GlassFaces {
            sides: vec![side; poly.len()],
        }),
    });
    // The lowering of the boxes alone (the chamfer lines'): the study's count is its boxes, and no primitive.
    d.tower.count = d.tower.boxes.total();
    let p = placements()[0];
    for roles in [ShowRole::ALL, &[ShowRole::Eave][..]] {
        let kit = ShowKit {
            roles,
            chamfer_sample: s,
        };
        let out = show_sampled(&d.tower, &d.prims, &p, &kit).unwrap();
        let mut map = ElementMap::of(p.tower, &d.tower, &d.prims).unwrap();
        map.assign_runs(&out).unwrap();
        let lowered = lower_sampled(
            &d.tower,
            &[],
            &p,
            &|mat: Mat| finish(mat, p.tower),
            &|tag: &PieceTag| map.element_of(tag),
            &[],
            coplanar(),
            kit.chamfer_cut(),
            &[],
        )
        .unwrap();
        for r in out.runs.iter().filter(|r| r.role == ShowRole::Chamfer) {
            let rows = &lowered.rows[&r.element];
            assert_eq!(rows.len(), r.parts.len(), "{}: its parts are its element's rows", r.id);
            for part in &r.parts {
                let row = rows.iter().filter(|x| x.tag == part.tag).nth(part.part).unwrap();
                assert!(
                    (row.centre - part.solid.centre).length() < TOL,
                    "{}: {:?}/{}",
                    r.id,
                    part.tag,
                    part.part
                );
            }
        }
        let chamfer_rows: usize = lowered
            .rows
            .values()
            .flatten()
            .filter(|x| d.played.get(&x.tag) == Some(&ShowRole::Chamfer))
            .count();
        let chamfer_boxes = d.played.values().filter(|r| **r == ShowRole::Chamfer).count();
        if kit.chamfer_cut().is_none() {
            assert_eq!(chamfer_rows, chamfer_boxes, "a chamfer role switched off cuts nothing");
        } else {
            assert!(chamfer_rows > chamfer_boxes, "the played chamfer boxes cut");
        }
    }
}

/// The three towers as the run builds and places them: each tower's study, primitives and placement.
fn run_towers() -> Vec<(StudyTower, Tower, Placement)> {
    let built = stage1::build(&SiteData::load().unwrap()).unwrap();
    let cx = TowerContext::load(&repo()).unwrap();
    let forms = forms(&cx).unwrap();
    [StudyTower::Needle, StudyTower::Gust, StudyTower::Gate]
        .into_iter()
        .map(|tower| {
            let key = tower.tower_key();
            let t = built.tower(tower).unwrap().t.clone();
            (tower, t, placement(key, &forms[&key].form))
        })
        .collect()
}

#[test]
#[ignore = "builds and lowers the three towers: run by hand for the counts"]
fn count_the_towers_runs() {
    let s = kit_sample();
    let kit = ShowKit {
        roles: ShowRole::ALL,
        chamfer_sample: s,
    };
    for (tower, t, p) in run_towers() {
        let plain = show(&t, &t.prims, &p, ShowRole::ALL).unwrap();
        let out = show_sampled(&t, &t.prims, &p, &kit).unwrap();
        let (_, parts_added) = check_sampled(&t, &plain, &out, &p, s);
        let mut per_role: BTreeMap<ShowRole, usize> = BTreeMap::new();
        for r in &out.runs {
            *per_role.entry(r.role).or_default() += 1;
            let a = worst_shared(r);
            assert!(
                a <= AREA_TOL,
                "{}: two parts share {a} square studs of one face plane",
                r.id
            );
        }
        let mut map = ElementMap::of(p.tower, &t, &t.prims).unwrap();
        map.assign_runs(&out).unwrap();
        let lowered = lower_sampled(
            &t,
            &t.prims,
            &p,
            &|mat: Mat| finish(mat, p.tower),
            &|tag: &PieceTag| map.element_of(tag),
            &[],
            coplanar(),
            kit.chamfer_cut(),
            &[],
        )
        .unwrap();
        for r in &out.runs {
            let rows = lowered.rows.get(&r.element).map_or(0, Vec::len);
            assert_eq!(
                rows,
                r.parts.len(),
                "{}: the lowering writes the run's parts in its element",
                r.id
            );
        }
        let samples_of = |o: &ShowOut, role: ShowRole| -> u32 {
            o.runs.iter().filter(|r| r.role == role).map(|r| r.sample_count).sum()
        };
        let parts: usize = out.runs.iter().map(|r| r.parts.len()).sum();
        println!(
            "{}: {} eave runs, {} chamfer runs; eave samples {}; chamfer samples {} uncut, {} sampled at {s} studs; \
             {parts} run parts (+{parts_added}); no two parts of a run share a face plane",
            tower.display_name(),
            per_role.get(&ShowRole::Eave).copied().unwrap_or(0),
            per_role.get(&ShowRole::Chamfer).copied().unwrap_or(0),
            samples_of(&out, ShowRole::Eave),
            samples_of(&plain, ShowRole::Chamfer),
            samples_of(&out, ShowRole::Chamfer),
        );
    }
}

/// A sample's length along its run: its parts' extent along the longest axis of its largest part.
fn run_length(solids: &[&Solid]) -> f64 {
    let volume = |x: &Solid| x.size.iter().product::<f64>();
    let Some(big) = solids.iter().max_by(|a, b| volume(a).total_cmp(&volume(b))) else {
        return 0.0;
    };
    let k = (0..3).max_by(|&a, &b| big.size[a].total_cmp(&big.size[b])).unwrap();
    let dir = big.axes[k];
    let (mut lo, mut hi) = (f64::INFINITY, f64::NEG_INFINITY);
    for x in solids {
        let [u, v, w] = x.axes;
        let h = x.size.map(|e| e / 2.0);
        for a in [-1.0, 1.0] {
            for b in [-1.0, 1.0] {
                for c in [-1.0, 1.0] {
                    let t = (x.centre + u * (a * h[0]) + v * (b * h[1]) + w * (c * h[2])).dot(dir);
                    lo = lo.min(t);
                    hi = hi.max(t);
                }
            }
        }
    }
    hi - lo
}

/// The page's `Root.z` (the street's world height) from the committed clients' plan.
fn root_z() -> f64 {
    let text = std::fs::read_to_string(repo().join(SHOW_PLAN_PATH)).unwrap();
    let page = parse_page(&text).unwrap();
    let plan = page.typed.first().unwrap().value.as_map().unwrap();
    match plan.get("Root").and_then(Value::as_map).and_then(|r| r.get("z")) {
        Some(Value::Number(n)) => n.value(),
        v => panic!("Root.z is {v:?}"),
    }
}

#[test]
#[ignore = "builds the three towers' runs and writes the run inventory to SHOW_RUNS_OUT"]
fn write_the_run_inventory() {
    let out_path = std::env::var("SHOW_RUNS_OUT").expect("SHOW_RUNS_OUT names the inventory's file");
    let s = kit_sample();
    let kit_file = Kit::load(&repo()).unwrap();
    // Kit.world(x, y, z) is (x, Kit.Y0 + z, -y); the rows' z is above the street, at plan.Root.z (SeoulRowsRead).
    let y0 = kit_file.number(&["Y0"]).unwrap();
    let street = root_z();
    let kit = ShowKit {
        roles: ShowRole::ALL,
        chamfer_sample: s,
    };
    let mut runs = Vec::new();
    for (tower, t, p) in run_towers() {
        let out = show_sampled(&t, &t.prims, &p, &kit).unwrap();
        for (r, dom) in out.runs.iter().zip(&out.arch_domains) {
            let mut samples: BTreeMap<u32, Vec<&Solid>> = BTreeMap::new();
            for part in &r.parts {
                samples.entry(part.sample).or_default().push(&part.solid);
            }
            let samples: Vec<serde_json::Value> = samples
                .into_iter()
                .map(|(n, solids)| {
                    let c = solids.iter().fold(Vec3::ZERO, |acc, x| acc + x.centre) * (1.0 / solids.len() as f64);
                    let length = run_length(&solids);
                    serde_json::json!({
                        "sample": n,
                        "centrePlan": [c.x, c.y, c.z],
                        "centreWorld": [c.x, y0 + street + c.z, -c.y],
                        "length": length,
                        "parts": solids.len(),
                    })
                })
                .collect();
            runs.push(serde_json::json!({
                "tower": p.tower.key(),
                "studyTower": tower.as_str(),
                "role": if r.role == ShowRole::Eave { "eave" } else { "chamfer" },
                "id": r.id,
                "topology": r.topology.as_str(),
                "domain": if r.closed { "closed" } else { "open" },
                "sampleCount": r.sample_count,
                "samples": samples,
                "archDomain": {
                    "id": dom.id,
                    "group": dom.group,
                    "topology": dom.topology.as_str(),
                    "sampleCount": dom.sample_count,
                    "origin": dom.origin,
                    "direction": dom.direction,
                    "radius": dom.radius,
                },
            }));
        }
    }
    let doc = serde_json::json!({
        "chamferSample": s,
        "world": "Kit.world(x, y, Root.z + z) = (x, Kit.Y0 + Root.z + z, -y)",
        "y0": y0,
        "rootZ": street,
        "runs": runs,
    });
    std::fs::write(&out_path, serde_json::to_string_pretty(&doc).unwrap() + "\n").unwrap();
    println!(
        "wrote {} runs to {out_path}",
        doc["runs"].as_array().map_or(0, Vec::len)
    );
}
