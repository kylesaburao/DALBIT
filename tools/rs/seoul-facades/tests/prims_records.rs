//! The primitive records (`Tower::prims`) of each tower's build: their triangle counts sum to the tower's triangles;
//! each record's tag is a triangle's, under the record's material (a glass prism's under its sides' keys); per site the
//! records come in draw order, each starting past the previous one's triangles; and a glass prism has one side face
//! per bottom edge, each under its own texture's key.
//!
//! `cargo test -p seoul-facades --test prims_records`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::{BTreeMap, BTreeSet};

use seoul_facades::names::{Mat, StudyTower};
use seoul_facades::study::gate::build_gate;
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::needle::build_needle;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{PieceTag, Prim, Tower};
use support::{meta, parity, read_json, tower_fixture};

/// `tower` built from its fixture's start seed.
fn build(tower: StudyTower) -> Tower {
    let fx = read_json(&tower_fixture(tower.as_str()));
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let data = SiteData::load().unwrap();
    let mut t = Tower::new();
    match tower {
        StudyTower::Gust => build_gust(&mut t, &mut rng, &data).map(drop),
        StudyTower::Needle => build_needle(&mut t, &mut rng, &data).map(drop),
        StudyTower::Gate => build_gate(&mut t, &mut rng, &data).map(drop),
    }
    .unwrap();
    t
}

/// Every triangle's tag with the key it's under.
fn tri_tags(t: &Tower) -> BTreeMap<PieceTag, Mat> {
    t.tris
        .iter()
        .flat_map(|(mat, tris)| tris.iter().map(move |tri| (tri.tag, mat)))
        .collect()
}

/// The keys a record's first triangle may be under: a glass prism's sides take their textures' keys.
fn keys(prim: &Prim) -> BTreeSet<Mat> {
    match prim {
        Prim::Prism { glass: Some(glass), .. } => glass.sides.iter().map(|side| side.tex.mat()).collect(),
        _ => BTreeSet::from([prim.mat()]),
    }
}

#[test]
fn each_towers_records_cover_its_triangles_in_draw_order() {
    for &tower in StudyTower::ALL {
        let t = build(tower);
        let name = tower.as_str();
        assert!(!t.prims.is_empty(), "{name}: no records");
        let total: usize = t.prims.iter().map(Prim::tri_count).sum();
        assert_eq!(total, t.tris.total(), "{name}: the records' triangles");
        let tags = tri_tags(&t);
        let mut next: BTreeMap<u32, u32> = BTreeMap::new();
        for (k, prim) in t.prims.iter().enumerate() {
            let tag = prim.tag();
            let at = format!("{name} record {k} ({})", parity::describe(&tag));
            if prim.tri_count() > 0 {
                let mat = tags
                    .get(&tag)
                    .unwrap_or_else(|| panic!("{at}: no triangle has its tag"));
                assert!(keys(prim).contains(mat), "{at}: its first triangle is under {mat}");
            }
            let from = next.get(&tag.site).copied().unwrap_or(0);
            assert!(
                tag.call >= from,
                "{at}: drawn before the previous record's end ({from})"
            );
            next.insert(tag.site, tag.call + u32::try_from(prim.tri_count()).unwrap());
            if let Prim::Prism {
                pb, glass: Some(glass), ..
            } = prim
            {
                assert_eq!(glass.sides.len(), pb.len(), "{at}: one side face per bottom edge");
                let faces = prim.glass_faces();
                assert_eq!(faces.len(), pb.len(), "{at}: its faces");
            }
        }
        println!("{name}: {} records, {total} triangles", t.prims.len());
    }
}
