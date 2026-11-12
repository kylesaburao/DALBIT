//! The primitives and shared pieces against the study's own code run under node (`oracle/prims_ref.js`, which writes
//! `tests/fixtures/prims_ref.json`, read through `prims`): each case draws into a new tower from one random sequence,
//! and the test compares its pieces in draw order (kind, key, helper, call index and numbers), the tower's count and
//! key order, and the seed after it; and the profiles. Numbers are held to `TOL`; draws, counts and tags are exact.
//! The site functions are `prims_site`'s.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod prims;
mod support;

use std::collections::BTreeMap;

use prims::{Case, all_close, fixture};
use seoul_facades::names::{Builder, Helper, Mat, StudyTower};
use seoul_facades::study::fbox::fbox;
use seoul_facades::study::pieces;
use seoul_facades::study::poly::{Edge, Poly, edges};
use seoul_facades::study::prism::PrismOpt;
use seoul_facades::study::quad::quad;
use seoul_facades::study::ring::Profile;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::{SiteData, stadium_bay};
use seoul_facades::study::{StudyPiece, Tower};
use serde_json::Value;

/// The builder and site the cases draw under (the study's driver isn't a builder; the helper and call are compared).
const BUILDER: Builder = Builder::Gust;
/// The site the cases draw under.
const SITE: u32 = 1;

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
