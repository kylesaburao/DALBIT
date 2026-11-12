//! The primitives, shared pieces and site functions against the study's own code run under node
//! (`oracle/prims_ref.js`, which writes `tests/fixtures/prims_ref.json`): each case draws into a new tower from one
//! random sequence, and the test compares its pieces in draw order (kind, key, helper, call index and numbers), the
//! tower's count and key order, and the seed after it. Numbers are held to [`TOL`]; draws, counts, tags and the site's
//! yes/no answers are exact.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;
use std::path::Path;

use seoul_facades::SPEC_SHA256;
use seoul_facades::names::{Builder, Helper, Mat, StudyTower};
use seoul_facades::study::fbox::fbox;
use seoul_facades::study::pieces;
use seoul_facades::study::poly::{Edge, EdgeTag, Poly, edges};
use seoul_facades::study::prism::PrismOpt;
use seoul_facades::study::quad::quad;
use seoul_facades::study::ring::Profile;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::{SiteData, clip_hp, env_hits, env_top, roof_in, roof_s, site_env, stadium_bay};
use seoul_facades::study::{StudyPiece, Tower};
use serde::Deserialize;
use serde_json::Value;
use support::TOL;

/// The fixture.
const FIXTURE: &str = "prims_ref.json";
/// The builder and site the cases draw under (the study's driver isn't a builder; the helper and call are compared).
const BUILDER: Builder = Builder::Gust;
/// The site the cases draw under.
const SITE: u32 = 1;

/// Whether `got` is within the parity bound ([`TOL`]) of `want`.
fn close(got: f64, want: f64) -> bool {
    (got - want).abs() <= TOL
}

/// A number the fixture writes as null when infinite: `sign` says which infinity.
fn inf_or(v: Option<f64>, sign: f64) -> f64 {
    v.unwrap_or(sign * f64::INFINITY)
}

fn close_inf(got: f64, want: f64) -> bool {
    if want.is_infinite() {
        got == want
    } else {
        close(got, want)
    }
}

fn all_close(got: &[f64], want: &[f64]) -> bool {
    got.len() == want.len() && got.iter().zip(want).all(|(g, w)| close(*g, *w))
}

#[derive(Deserialize)]
struct PolyJs {
    pts: Vec<[f64; 2]>,
    tags: Vec<String>,
}

fn tag_of(letter: &str) -> EdgeTag {
    [
        EdgeTag::Main,
        EdgeTag::Chamfer,
        EdgeTag::Inner,
        EdgeTag::Return,
        EdgeTag::Open,
    ]
    .into_iter()
    .find(|t| t.letter().to_string() == letter)
    .unwrap_or_else(|| panic!("tag {letter}"))
}

impl PolyJs {
    fn poly(&self) -> Poly {
        Poly {
            pts: self.pts.clone(),
            tags: self.tags.iter().map(|t| tag_of(t)).collect(),
        }
    }
}

#[derive(Deserialize)]
struct OptJs {
    uv: Option<f64>,
    caps: Option<bool>,
}

#[derive(Deserialize)]
struct PieceJs {
    k: String,
    mat: String,
    h: String,
    m: Option<Vec<f64>>,
    v: Option<Vec<f64>>,
    p: Option<Vec<f64>>,
    n: Option<Vec<f64>>,
    uv: Option<Vec<f64>>,
}

#[derive(Deserialize)]
struct KeysJs {
    boxes: Vec<String>,
    tris: Vec<String>,
    blobs: Vec<String>,
}

#[derive(Deserialize)]
struct Case {
    #[serde(rename = "fn")]
    func: String,
    mat: Option<String>,
    edge: Option<usize>,
    #[serde(default)]
    a: Vec<f64>,
    q: Option<[[f64; 3]; 4]>,
    uvs: Option<[[f64; 2]; 4]>,
    pb: Option<String>,
    pt: Option<String>,
    poly: Option<String>,
    above: Option<String>,
    opt: Option<OptJs>,
    prof: Option<Vec<Value>>,
    ys: Option<Vec<f64>>,
    key: Option<String>,
    pieces: Vec<PieceJs>,
    seed: u32,
    count: usize,
    keys: KeysJs,
}

#[derive(Deserialize)]
struct ProfCase {
    prof: Vec<Value>,
    at: Vec<(f64, [[f64; 2]; 4])>,
}

#[derive(Deserialize)]
struct ClipCase {
    h: [f64; 4],
    out: PolyJs,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct EnvCase {
    p: [f64; 2],
    roof_in: bool,
    roof_s: f64,
    env_top: Option<f64>,
    hits: [bool; 3],
}

#[derive(Deserialize)]
struct SitePt {
    q: [f64; 2],
    plan: [f64; 2],
    local: [f64; 2],
    top: Option<f64>,
    hits: bool,
}

#[derive(Deserialize)]
struct SiteCase {
    key: String,
    pts: Vec<SitePt>,
}

#[derive(Deserialize)]
struct BayCase {
    key: String,
    i: usize,
    n: f64,
    j0: f64,
    j1: f64,
    ja: f64,
    jb: f64,
    h0: Option<f64>,
    h1: Option<f64>,
    ur0: f64,
    ur1: f64,
    r0: f64,
    r1: f64,
    ring: PolyJs,
    o: PolyJs,
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Fixture {
    spec_sha256: String,
    seed_start: u32,
    polys: BTreeMap<String, PolyJs>,
    profiles: Vec<ProfCase>,
    clips: Vec<ClipCase>,
    env: Vec<EnvCase>,
    sites: Vec<SiteCase>,
    bays: Vec<BayCase>,
    cases: Vec<Case>,
}

fn fixture() -> Fixture {
    let path = Path::new(support::FIXTURES).join(FIXTURE);
    let fx: Fixture = serde_json::from_value(support::read_json(&path)).unwrap();
    assert_eq!(fx.spec_sha256, SPEC_SHA256);
    fx
}

/// The `[kind, a, b, ...]` profile the fixture names.
fn profile(spec: &[Value]) -> Profile {
    let a: Vec<f64> = spec[1..].iter().map(|v| v.as_f64().unwrap()).collect();
    match spec[0].as_str().unwrap() {
        "eave" => pieces::eave_prof(a[0], a[1], a[2], a[3], a[4]),
        "lip" => pieces::lip_prof(a[0], a[1], a[2], a[3]),
        "rail" => pieces::rail_prof(a[0], a[1], a[2], a[3]),
        other => panic!("profile {other}"),
    }
}

struct Ctx<'a> {
    data: &'a SiteData,
    polys: BTreeMap<String, Poly>,
    cham: Vec<Edge>,
}

impl Ctx<'_> {
    fn poly(&self, name: &Option<String>) -> &Poly {
        &self.polys[name.as_deref().unwrap()]
    }
}

/// Runs one case into `t`.
fn run(ctx: &Ctx<'_>, c: &Case, t: &mut Tower, rng: &mut Lcg) {
    let a = &c.a;
    let mat = || Mat::parse(c.mat.as_deref().unwrap()).unwrap();
    let f = || &ctx.cham[c.edge.unwrap()];
    let key = || StudyTower::parse(c.key.as_deref().unwrap()).unwrap();
    let out = match c.func.as_str() {
        "boxW" => t.box_w(mat(), a[0], a[1], a[2], a[3], a[4], a[5]),
        "blob" => t.blob(mat(), a[0], a[1], a[2], a[3], a[4], a[5]),
        "tree" => t.tree(a[0], a[1], a[2], a[3]),
        "fbox" => fbox(t, mat(), f(), a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7], a[8]),
        "quad" => {
            let q = c.q.unwrap();
            quad(t, mat(), q[0], q[1], q[2], q[3], c.uvs)
        }
        "prism" => {
            let opt = c.opt.as_ref().map_or(PrismOpt::default(), |o| PrismOpt {
                uv: o.uv,
                caps: o.caps.unwrap_or(true),
            });
            t.prism(rng, mat(), ctx.poly(&c.pb), ctx.poly(&c.pt), a[0], a[1], opt)
        }
        "ring" => t.ring(mat(), ctx.poly(&c.poly), a[0], &profile(c.prof.as_ref().unwrap()), a[1]),
        "band" => pieces::band(t, ctx.poly(&c.poly), a[0], a[1], a[2], a[3], a[4], a[5], a[6]),
        "bracket" => pieces::bracket(t, f(), a[0], a[1], a[2]),
        "hbar" => pieces::hbar(t, mat(), f(), a[0], a[1], a[2], a[3], a[4], a[5]),
        "vbar" => pieces::vbar(t, mat(), f(), a[0], a[1], a[2], a[3], a[4], a[5]),
        "vline" => pieces::vline(t, f(), a[0], a[1], a[2], a[3]),
        "frameBars" => pieces::frame_bars(t, mat(), f(), a[0], a[1], a[2], a[3], a[4], a[5], a[6]),
        "diagBars" => pieces::diag_bars(t, mat(), f(), a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7]),
        "gridBars" => pieces::grid_bars(t, mat(), f(), a[0], a[1], a[2], a[3], a[4], a[5], a[6], a[7]),
        "ajaCell" => pieces::aja_cell(t, mat(), f(), a[0], a[1], a[2], a[3], a[4], a[5], a[6]),
        "louvres" => pieces::louvres(t, f(), a[0], a[1], a[2], a[3], a[4]),
        "loggia" => pieces::loggia(t, rng, f(), a[0], a[1], a[2], a[3], a[4]),
        "glassSlices" => pieces::glass_slices(t, rng, ctx.poly(&c.poly), c.ys.as_ref().unwrap()),
        "collarGlass" | "collarStop" | "collar" => {
            let poly = &ctx.polys[key().as_str()];
            let bay = stadium_bay(ctx.data, key(), poly).unwrap();
            match c.func.as_str() {
                "collarGlass" => pieces::collar_glass(t, rng, poly, &bay, a[0]),
                "collarStop" => pieces::collar_stop(t, &edges(poly)[bay.i], &bay, a[0]),
                _ => pieces::collar(t, rng, ctx.data, poly, key(), a[0]).map(|got| assert_eq!(got, bay)),
            }
        }
        "seal" => pieces::seal(t, f(), a[0], a[1], a[2], a[3]),
        "plantTerrace" => {
            let above = c.above.as_ref().map(|n| &ctx.polys[n]);
            pieces::plant_terrace(t, rng, ctx.poly(&c.poly), above, a[0], a[1] as u32)
        }
        other => panic!("no case {other}"),
    };
    out.unwrap_or_else(|e| panic!("{}: {e}", c.func));
}

/// The piece's kind, key and numbers in the fixture's layout.
fn layout(piece: &StudyPiece) -> (&'static str, Mat, Vec<Vec<f64>>) {
    match piece {
        StudyPiece::Box { mat, m } => ("box", *mat, vec![m.to_vec()]),
        StudyPiece::Blob { mat, c, s } => ("blob", *mat, vec![[c.as_slice(), s.as_slice()].concat()]),
        StudyPiece::Tri { mat, p, n, uv } => (
            "tri",
            *mat,
            vec![p.concat(), n.to_vec(), uv.map(|u| u.to_vec()).unwrap_or_default()],
        ),
    }
}

#[test]
fn every_case_draws_as_the_study() {
    let fx = fixture();
    let polys: BTreeMap<String, Poly> = fx.polys.iter().map(|(k, p)| (k.clone(), p.poly())).collect();
    let cham = edges(&polys["cham"]);
    let data = SiteData::load().unwrap();
    let ctx = Ctx {
        data: &data,
        polys,
        cham,
    };
    let mut rng = Lcg(fx.seed_start);
    assert!(!fx.cases.is_empty());
    for (ci, c) in fx.cases.iter().enumerate() {
        let name = format!("case {ci} ({})", c.func);
        let mut t = Tower::new();
        t.cursor.set_builder(BUILDER);
        t.cursor.set_site(SITE);
        run(&ctx, c, &mut t, &mut rng);
        assert_eq!(rng.seed(), c.seed, "{name}: the seed after it");
        assert_eq!(t.count, c.count, "{name}: count");
        let names = |mats: Vec<Mat>| mats.into_iter().map(|m| m.as_str().to_owned()).collect::<Vec<_>>();
        assert_eq!(names(t.boxes.mats().collect()), c.keys.boxes, "{name}: box keys");
        assert_eq!(names(t.tris.mats().collect()), c.keys.tris, "{name}: triangle keys");
        assert_eq!(names(t.blobs.mats().collect()), c.keys.blobs, "{name}: blob keys");
        let mut got: Vec<_> = t.pieces().collect();
        got.sort_by_key(|p| p.tag.call);
        assert_eq!(got.len(), c.pieces.len(), "{name}: pieces");
        for (i, (g, w)) in got.iter().zip(&c.pieces).enumerate() {
            let at = format!("{name} piece {i} ({:?})", g.tag);
            assert_eq!(
                (g.tag.builder, g.tag.site, g.tag.call),
                (BUILDER, SITE, i as u32),
                "{at}"
            );
            assert_eq!(g.tag.helper, Helper::parse(&w.h).unwrap(), "{at}: helper");
            let (kind, mat, nums) = layout(&g.piece);
            assert_eq!(
                (kind, mat.as_str()),
                (w.k.as_str(), w.mat.as_str()),
                "{at}: kind and key"
            );
            let want: Vec<Option<&Vec<f64>>> = match kind {
                "box" => vec![w.m.as_ref()],
                "blob" => vec![w.v.as_ref()],
                _ => vec![w.p.as_ref(), w.n.as_ref(), w.uv.as_ref()],
            };
            let sampled = want[0].is_some();
            for (j, (g, w)) in nums.iter().zip(want).enumerate() {
                match w {
                    Some(w) => assert!(all_close(g, w), "{at}: numbers {j}: {g:?} vs {w:?}"),
                    // A sampled triangle without texture coordinates writes none; an unsampled piece writes nothing.
                    None => assert!(!sampled || g.is_empty(), "{at}: numbers {j}: {g:?} vs none"),
                }
            }
        }
    }
}

#[test]
fn profiles_are_the_studys() {
    let fx = fixture();
    for case in &fx.profiles {
        let prof = profile(&case.prof);
        for (lift, want) in &case.at {
            let got = prof(*lift);
            assert!(all_close(&got.concat(), &want.concat()), "{:?} at {lift}", case.prof);
        }
    }
}

#[test]
fn clip_hp_is_the_studys() {
    let fx = fixture();
    let cham = fx.polys["cham"].poly();
    for case in &fx.clips {
        let [px, pz, nx, nz] = case.h;
        let got = clip_hp(&cham, px, pz, nx, nz);
        assert!(got.tags.is_empty(), "{:?}: no tags", case.h);
        assert!(all_close(&got.pts.concat(), &case.out.pts.concat()), "{:?}", case.h);
    }
}

#[test]
fn the_envelope_is_the_studys() {
    let fx = fixture();
    let d = &SiteData::load().unwrap();
    assert!(!fx.env.is_empty());
    for e in &fx.env {
        let [x, y] = e.p;
        assert_eq!(roof_in(d, x, y), e.roof_in, "roofIn {:?}", e.p);
        assert!(close(roof_s(d, x, y).unwrap(), e.roof_s), "roofS {:?}", e.p);
        let top = env_top(d, x, y).unwrap();
        assert!(close_inf(top, inf_or(e.env_top, -1.0)), "envTop {:?}: {top}", e.p);
        for ((y0, y1), want) in [(0.0, 146.0), (100.0, 200.0), (60.0, 70.0)].into_iter().zip(e.hits) {
            assert_eq!(env_hits(d, x, y, y0, y1).unwrap(), want, "envHits {:?} {y0}..{y1}", e.p);
        }
    }
    for s in &fx.sites {
        let env = site_env(d, StudyTower::parse(&s.key).unwrap()).unwrap();
        for p in &s.pts {
            let [x, z] = p.q;
            assert!(all_close(&env.plan(x, z), &p.plan), "{} plan {:?}", s.key, p.q);
            assert!(
                all_close(&env.local(env.plan(x, z)), &p.local),
                "{} local {:?}",
                s.key,
                p.q
            );
            assert!(
                close_inf(env.top(x, z).unwrap(), inf_or(p.top, -1.0)),
                "{} top {:?}",
                s.key,
                p.q
            );
            assert_eq!(env.hits(x, z, 0.0, 146.0).unwrap(), p.hits, "{} hits {:?}", s.key, p.q);
        }
    }
}

#[test]
fn each_towers_stadium_bay_is_the_studys() {
    let fx = fixture();
    let data = SiteData::load().unwrap();
    assert_eq!(fx.bays.len(), StudyTower::ALL.len());
    for b in &fx.bays {
        let key = StudyTower::parse(&b.key).unwrap();
        let got = stadium_bay(&data, key, &fx.polys[&b.key].poly()).unwrap();
        let k = &b.key;
        assert_eq!(got.i, b.i, "{k}: face");
        assert_eq!(
            [got.n, got.j0, got.j1, got.ja, got.jb],
            [b.n, b.j0, b.j1, b.ja, b.jb],
            "{k}: piers"
        );
        assert!(
            close_inf(got.h0, inf_or(b.h0, 1.0)) && close_inf(got.h1, inf_or(b.h1, -1.0)),
            "{k}: stretch"
        );
        assert!(
            all_close(&[got.ur0, got.ur1, got.r0, got.r1], &[b.ur0, b.ur1, b.r0, b.r1]),
            "{k}: returns and bay"
        );
        assert_eq!(
            got.ring,
            Poly {
                pts: got.ring.pts.clone(),
                tags: b.ring.poly().tags
            },
            "{k}: ring tags"
        );
        assert!(all_close(&got.ring.pts.concat(), &b.ring.pts.concat()), "{k}: ring");
        assert!(all_close(&got.o.pts.concat(), &b.o.pts.concat()), "{k}: outline");
    }
}
