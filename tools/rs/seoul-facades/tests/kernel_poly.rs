//! The kernel's plan polygons against the study's own code run under node (`oracle/kernel_ref.js`, which writes
//! `tests/fixtures/kernel_poly.json`): every polygon, edge list, offset, clip and stack the three towers' setup lines
//! compute, with `rot2`, `insidePoly` and `fpt` cases. Tags, counts and inside tests are exact; coordinates are held to
//! [`TOL`].
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::Path;

use seoul_facades::SPEC_SHA256;
use seoul_facades::study::poly::{
    D2R, Edge, EdgeTag, F, Offset, Poly, Pt, chamfer_rect, clip_x, edges, fpt, inside_poly, offset, rect, rot2, stack,
};
use serde::Deserialize;
use support::TOL;

/// The fixture.
const FIXTURE: &str = "kernel_poly.json";

/// Whether `got` is within the parity bound ([`TOL`]) of `want`.
fn close(got: f64, want: f64) -> bool {
    (got - want).abs() <= TOL
}

fn close_pt(got: Pt, want: Pt) -> bool {
    close(got[0], want[0]) && close(got[1], want[1])
}

#[derive(Deserialize)]
struct JsPoly {
    pts: Vec<Pt>,
    tags: Vec<char>,
}

fn tag(letter: char) -> EdgeTag {
    [
        EdgeTag::Main,
        EdgeTag::Chamfer,
        EdgeTag::Inner,
        EdgeTag::Return,
        EdgeTag::Open,
    ]
    .into_iter()
    .find(|t| t.letter() == letter)
    .unwrap()
}

impl JsPoly {
    fn poly(&self) -> Poly {
        Poly {
            pts: self.pts.clone(),
            tags: self.tags.iter().map(|c| tag(*c)).collect(),
        }
    }

    fn assert_eq(&self, got: &Poly, what: &str) {
        assert_eq!(got.pts.len(), self.pts.len(), "{what}: points");
        for (g, w) in got.pts.iter().zip(&self.pts) {
            assert!(close_pt(*g, *w), "{what}: {g:?} against {w:?}");
        }
        let letters: Vec<char> = got.tags.iter().map(|t| t.letter()).collect();
        assert_eq!(letters, self.tags, "{what}: tags");
    }
}

#[derive(Deserialize)]
struct JsEdge {
    i: usize,
    a: Pt,
    b: Pt,
    e: Pt,
    n: Pt,
    #[serde(rename = "L")]
    l: f64,
    tag: char,
    prev: usize,
    next: usize,
}

fn assert_edges(got: &[Edge], want: &[JsEdge], what: &str) {
    assert_eq!(got.len(), want.len(), "{what}: edges");
    for (g, w) in got.iter().zip(want) {
        let at = format!("{what} edge {}", w.i);
        assert_eq!((g.i, g.prev, g.next, g.tag), (w.i, w.prev, w.next, tag(w.tag)), "{at}");
        for (gp, wp) in [(g.a, w.a), (g.b, w.b), (g.e, w.e), (g.n, w.n)] {
            assert!(close_pt(gp, wp), "{at}: {gp:?} against {wp:?}");
        }
        assert!(close(g.l, w.l), "{at}: L");
    }
}

#[derive(Deserialize)]
struct ChamferCase {
    site: u32,
    w: f64,
    d: f64,
    share: f64,
    rot: f64,
    poly: JsPoly,
    edges: Vec<JsEdge>,
}

#[derive(Deserialize)]
struct RectCase {
    w: f64,
    d: f64,
    poly: JsPoly,
    edges: Vec<JsEdge>,
}

#[derive(Deserialize)]
#[serde(untagged)]
enum JsOffset {
    Uniform(f64),
    ByEdge(Vec<f64>),
}

#[derive(Deserialize)]
struct OffsetCase {
    site: u32,
    poly: JsPoly,
    d: JsOffset,
    out: JsPoly,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct ClipCase {
    poly: JsPoly,
    x0: f64,
    keep_less: bool,
    out: JsPoly,
    edges: Vec<JsEdge>,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct StackCase {
    site: u32,
    yb: f64,
    yt: f64,
    target: f64,
    plant_mid: bool,
    tiers: Vec<[f64; 2]>,
    plants: Vec<[f64; 2]>,
}

#[derive(Deserialize)]
struct Rot2Case {
    p: Pt,
    a: f64,
    out: Pt,
}

#[derive(Deserialize)]
struct InsideCase {
    poly: usize,
    x: f64,
    z: f64,
    inside: bool,
}

#[derive(Deserialize)]
struct FptCase {
    poly: usize,
    edge: usize,
    u: f64,
    d: f64,
    out: Pt,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct PolyFixture {
    spec_sha256: String,
    #[serde(rename = "F")]
    f: f64,
    #[serde(rename = "D2R")]
    d2r: f64,
    chamfers: Vec<ChamferCase>,
    rects: Vec<RectCase>,
    offsets: Vec<OffsetCase>,
    clips: Vec<ClipCase>,
    stacks: Vec<StackCase>,
    rot2: Vec<Rot2Case>,
    inside: Vec<InsideCase>,
    polys: Vec<JsPoly>,
    fpt: Vec<FptCase>,
}

fn fixture() -> PolyFixture {
    let path = Path::new(support::FIXTURES).join(FIXTURE);
    serde_json::from_value(support::read_json(&path)).unwrap()
}

#[test]
fn the_constants_are_the_studys() {
    let fx = fixture();
    assert_eq!(fx.spec_sha256, SPEC_SHA256);
    assert_eq!(fx.f, F);
    assert_eq!(fx.d2r, D2R);
}

#[test]
fn chamfered_and_plain_rectangles_and_their_edges() {
    let fx = fixture();
    assert!(!fx.chamfers.is_empty() && !fx.rects.is_empty());
    for c in &fx.chamfers {
        let what = format!(
            "chamferRect({}, {}, {}, {}) at line {}",
            c.w, c.d, c.share, c.rot, c.site
        );
        let p = chamfer_rect(c.w, c.d, c.share, c.rot);
        c.poly.assert_eq(&p, &what);
        assert_edges(&edges(&p), &c.edges, &what);
    }
    for c in &fx.rects {
        let what = format!("rect({}, {})", c.w, c.d);
        let p = rect(c.w, c.d);
        c.poly.assert_eq(&p, &what);
        assert_edges(&edges(&p), &c.edges, &what);
    }
}

#[test]
fn offsets_uniform_and_per_edge() {
    let fx = fixture();
    assert!(fx.offsets.iter().any(|c| matches!(c.d, JsOffset::ByEdge(_))));
    for (k, c) in fx.offsets.iter().enumerate() {
        let what = format!("offset {k} at line {}", c.site);
        let got = match &c.d {
            JsOffset::Uniform(d) => offset(&c.poly.poly(), Offset::Uniform(*d)),
            JsOffset::ByEdge(ds) => offset(&c.poly.poly(), Offset::ByEdge(&|f: &Edge| ds[f.i])),
        };
        c.out.assert_eq(&got, &what);
    }
}

#[test]
fn an_untagged_polygon_reads_as_main_and_stays_untagged() {
    let p = Poly {
        pts: rect(4.0, 2.0).pts,
        tags: Vec::new(),
    };
    assert!(edges(&p).iter().all(|f| f.tag == EdgeTag::Main));
    assert!(offset(&p, Offset::Uniform(1.0)).tags.is_empty());
}

#[test]
fn clips_keep_their_side_and_tag_the_cut() {
    let fx = fixture();
    assert_eq!(fx.clips.len(), 2);
    for c in &fx.clips {
        let what = format!("clipX({}, {})", c.x0, c.keep_less);
        let got = clip_x(&c.poly.poly(), c.x0, c.keep_less);
        c.out.assert_eq(&got, &what);
        assert_edges(&edges(&got), &c.edges, &what);
    }
}

#[test]
fn stacks_count_and_place_their_tiers() {
    let fx = fixture();
    for c in &fx.stacks {
        let what = format!(
            "stack({}, {}, {}, {}) at line {}",
            c.yb, c.yt, c.target, c.plant_mid, c.site
        );
        let got = stack(c.yb, c.yt, c.target, c.plant_mid);
        assert_eq!(got.tiers.len(), c.tiers.len(), "{what}: tiers");
        assert_eq!(got.plants.len(), c.plants.len(), "{what}: plants");
        for (g, w) in got.tiers.iter().chain(&got.plants).zip(c.tiers.iter().chain(&c.plants)) {
            assert!(close_pt(*g, *w), "{what}: {g:?} against {w:?}");
        }
    }
}

#[test]
fn rot2_inside_and_fpt() {
    let fx = fixture();
    for c in &fx.rot2 {
        let got = rot2(c.p, c.a);
        assert!(close_pt(got, c.out), "rot2({:?}, {}): {got:?}", c.p, c.a);
    }
    let polys: Vec<Poly> = fx.polys.iter().map(JsPoly::poly).collect();
    assert!(fx.inside.iter().any(|c| c.inside) && fx.inside.iter().any(|c| !c.inside));
    for c in &fx.inside {
        assert_eq!(
            inside_poly(&polys[c.poly], c.x, c.z),
            c.inside,
            "insidePoly({}, {}, {})",
            c.poly,
            c.x,
            c.z
        );
    }
    for c in &fx.fpt {
        let f = edges(&polys[c.poly])[c.edge];
        let got = fpt(&f, c.u, c.d);
        assert!(close_pt(got, c.out), "fpt on {} edge {}: {got:?}", c.poly, c.edge);
    }
}
