//! The Shell on hand-built seats (`common`): the bearing indexes answer as the Python's linear scans, S and R are
//! continuous across the sector ends, the return lands as `_find_returns` places it, the crease lines lie on S's
//! piece boundaries (a beak's bridge among them), and the data survives the graph's codec.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod common;

use common::{ARRIVAL_MOUTH, DECK, GAP, ROOT, arrival, plain};
use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::shell::{BridgeKind, CreaseKind, ShellData};
use seoul_roofshell::outline::{mouth_range, sector_linear};
use seoul_roofshell::surface::{window_bridge, window_bridge_linear};
use seoul_roofshell::turn::{TURN, ccw_from};
use seoul_roofshell::{Sector, ShellEval};

/// Bearings sampled by the golden-ratio sequence.
const QUERIES: usize = 20_000;
const GOLDEN: f64 = 0.618_033_988_749_894_9;
/// Radians either side of a sector end S and R are compared over.
const DELTA: f64 = 1e-7;
/// S's slope stays under this across a sector end (the Python suite's SLOPE_MAX).
const SLOPE_MAX: f64 = 2.0;
/// R is continuous across a sector end: its change over DELTA / SHRINK is under its change over DELTA over SHRINK_TOL
/// (a jump would not shrink with the step), or under FLAT where R is level.
const SHRINK: f64 = 100.0;
const SHRINK_TOL: f64 = 10.0;
const FLAT: f64 = 1e-9;
/// Shares of the outline band in from the outline, and of R, the continuity is read at.
const DEPTHS: [f64; 3] = [0.25, 0.5, 0.75];
const DEEP: f64 = 0.5;
const TOL: f64 = 1e-6;

/// Every bearing an index cuts at, with the floats beside it and its turns either side.
fn edge_queries(s: &ShellData) -> Vec<f64> {
    let mut at: Vec<f64> = Vec::new();
    for e in &s.edges {
        at.extend([e.a0, e.a0 + e.span]);
    }
    for k in 0..s.edges.len() {
        let (start, width) = mouth_range(s, k).unwrap();
        at.extend([start, start + width]);
    }
    for r in &s.returns {
        at.extend([r.ray, r.ray + r.width]);
    }
    for b in &s.bridges {
        at.extend([b.start, b.start + b.width]);
    }
    let mut out = Vec::new();
    for a in at {
        for q in [a, a.next_up(), a.next_down(), a + TURN, a - TURN] {
            out.push(q);
        }
    }
    out
}

fn sectors_of(s: &ShellData) -> Vec<f64> {
    let mut out: Vec<f64> = s.edges.iter().flat_map(|e| [e.a0, e.a0 + e.span]).collect();
    out.extend(s.returns.iter().map(|r| r.ray));
    out
}

#[test]
fn index_matches_linear_scan() {
    for s in [plain(true), arrival()] {
        let mut queries: Vec<f64> = (0..QUERIES).map(|k| (k as f64 * GOLDEN).fract() * TURN).collect();
        queries.extend(edge_queries(&s));
        for q in queries {
            assert_eq!(s.sector(q), sector_linear(&s, q), "sector at {q}");
            let t = seoul_roofshell::turn::wrap(q);
            assert_eq!(window_bridge(&s, t), window_bridge_linear(&s, t), "bridge at {t}");
        }
    }
}

#[test]
fn height_continuous_across_sectors() {
    for s in [plain(true), arrival()] {
        for a in sectors_of(&s) {
            let change = |d: f64| (s.edge_radius(a + d).unwrap() - s.edge_radius(a - d).unwrap()).abs();
            let (wide, narrow) = (change(DELTA), change(DELTA / SHRINK));
            assert!(
                narrow < wide / SHRINK_TOL || narrow < FLAT,
                "R jumps at {a}: {narrow} over DELTA / SHRINK, {wide} over DELTA"
            );
            let band = s.params.outline_band;
            let rs = DEPTHS.iter().map(|d| s.edge_radius(a).unwrap() - band * d);
            for r in rs.chain([s.edge_radius(a).unwrap() * DEEP]) {
                let at = |t: f64| Vec2::new(ROOT.x + r * t.cos(), ROOT.y + r * t.sin());
                let slope =
                    (s.height(at(a + DELTA)).unwrap() - s.height(at(a - DELTA)).unwrap()).abs() / (2.0 * r * DELTA);
                assert!(slope < SLOPE_MAX, "S jumps across {a} at r {r}: slope {slope}");
            }
        }
    }
}

#[test]
fn the_return_lands_on_the_member() {
    let s = arrival();
    let k = ARRIVAL_MOUTH;
    let nxt = (k + 1) % s.seats.len();
    assert_eq!(s.returns.len(), 1);
    let [e, j] = s.return_edge(k).unwrap();
    let ra = dist(ROOT, *s.edges[k].chain.last().unwrap());
    assert!(
        (dist(ROOT, e) - ra).abs() < TOL,
        "E stands at the mouth's clockwise end's radius"
    );
    let at = s.edges[nxt].cut.expect("the landing tower's edge is cut");
    assert_eq!(s.edges[nxt].chain[0], j);
    let full: Vec<Vec2> = s.seats[nxt].edge.iter().map(|v| v.p).collect();
    assert_eq!(&s.edges[nxt].chain[1..], &full[at..]);
    let m = &s.seats[nxt].members[s.returns[0].member];
    assert!(
        (dist(full[at], m.a) - GAP).abs() < TOL,
        "the landing point rounds the member's corner GAP off it"
    );
    assert!(
        full[1..at].iter().all(|p| (dist(*p, m.a) - GAP).abs() > TOL),
        "and is the first to"
    );
    let face = s.return_face(k).unwrap();
    let off = (j - face.corner).dot(face.normal);
    assert!(
        (off - common::DEPTH).abs() < TOL,
        "J stands the landing depth off the arrival face ({off})"
    );
    for q in 1..48 {
        let p = e + (j - e) * (f64::from(q) / 48.0);
        assert!(
            (s.height(p).unwrap() - DECK).abs() < TOL,
            "the return is level at the deck"
        );
        assert!(matches!(s.sector(s.bearing(p)).unwrap(), Sector::Return { mouth, .. } if mouth == k));
    }
    let springs = s.mouth_springs().unwrap();
    assert!(springs.iter().any(|q| dist(*q, e) < TOL) && springs.iter().any(|q| dist(*q, j) < TOL));
    let (cj, inner) = s.return_cut(k, common::WIDTH).unwrap();
    assert_eq!(cj, j);
    assert!(
        ((inner - j).dot(face.normal)).abs() < TOL,
        "the cut runs along the arrival face's plane"
    );
}

#[test]
fn creases_on_a_beak_bridge() {
    let s = plain(true);
    let beak = s
        .bridges
        .iter()
        .find(|b| matches!(b.kind, BridgeKind::Beak { tower: 0, .. }))
        .expect("a beak bridge");
    let BridgeKind::Beak { vertex, .. } = beak.kind else {
        unreachable!()
    };
    let find = |kind: CreaseKind| s.creases.iter().find(|c| c.kind == kind).expect("the crease");
    let at_beak = find(CreaseKind::ChainVertex { tower: 0, vertex });
    let start = find(CreaseKind::BridgeStart(beak.kind));
    let end = find(CreaseKind::BridgeEnd(beak.kind));
    assert!(ccw_from(start.bearing, at_beak.bearing) < ccw_from(start.bearing, end.bearing));
    for c in &s.creases {
        let r_out = s.edge_radius(c.bearing).unwrap();
        assert!(
            (dist(ROOT, c.polyline[0]) - r_out).abs() < TOL,
            "{:?} starts on the outline",
            c.kind
        );
        assert_eq!(c.polyline.len(), c.bend.len());
        let spine = |k: usize| s.seats[k].truss.angle;
        let n = s.seats.len();
        assert!(ccw_from(spine(c.lobe), c.bearing) < ccw_from(spine(c.lobe), spine((c.lobe + 1) % n)) || n == 1);
    }
    // An unbridged sector end's crease runs in exactly the band.
    let end1 = find(CreaseKind::TowerEnd { tower: 1 });
    let depth = dist(ROOT, end1.polyline[0]) - dist(ROOT, *end1.polyline.last().unwrap());
    assert!(
        (depth - s.params.outline_band).abs() < TOL,
        "the crease reaches the band ({depth})"
    );
    // The beak is a kink and a collinear vertex none: the bends at the outline tell them apart.
    let plain_vertex = find(CreaseKind::ChainVertex { tower: 1, vertex: 5 });
    assert!(
        at_beak.bend[0].abs() > 1e3 * plain_vertex.bend[0].abs(),
        "{} {}",
        at_beak.bend[0],
        plain_vertex.bend[0]
    );
    assert!(at_beak.bend[0] < 0.0, "the beak is a crest");
    let sorted = s.creases.windows(2).all(|w| w[0].bearing <= w[1].bearing);
    assert!(sorted);
}

#[test]
fn shell_data_survives_the_codec() {
    let s = arrival();
    let bytes = graph::encode(&s).unwrap();
    let back: ShellData = graph::decode(bytes.as_bytes()).unwrap();
    assert_eq!(back, s);
    assert_eq!(back.height(Vec2::new(300.0, 20.0)), s.height(Vec2::new(300.0, 20.0)));
}
