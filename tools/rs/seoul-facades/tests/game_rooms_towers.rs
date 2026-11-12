//! L3's lit rooms on the three towers as the port builds them (each from its fixture's `seedStart`, the grids from the
//! study's first seed): per tower the glass faces, the lit rectangles, the room and backing rows and the rectangles
//! under the part limit, printed; every room and backing lies inside its glass prism's outline; only NEEDLE's sky stop
//! (its first crown tier's glass, from 3,010 to 3,066: b6's ruling) is clear. The study's full
//! exports gave F8 3,174 / 3,481 / 3,023 lit rectangles on every glass face (GUST, NEEDLE, SKY GATE); here only the
//! tier glass of glass prisms counts (the collar's glass, a direct `quad`, is the lobby hall's glazing and gets none).
//!
//! `cargo test -p seoul-facades --test game_rooms_towers -- --ignored --nocapture`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;

use seoul_facades::game::rooms::clear::is_clear;
use seoul_facades::game::rooms::rooms;
use seoul_facades::lower::Coplanar;
use seoul_facades::lower::place::Placement;
use seoul_facades::names::{ElementId, ElementKind, StudyTower};
use seoul_facades::study::gate::build_gate;
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::needle::build_needle;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::rooms::faces::GlassTex;
use seoul_facades::study::rooms::lit_textures;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{PieceTag, Prim, Tower};
use support::{meta, parity, read_json, tower_fixture};

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

/// NEEDLE's sky stop glass, bottom and top (its first crown tier's glass, b6's ruling for brief 64 wave 2).
const SKY_STOP_GLASS: [f64; 2] = [3010.0, 3066.0];
/// Heights agree to this (studs).
const NEAR: f64 = 1e-9;

/// The tower built from its fixture's seed.
fn built(tower: StudyTower) -> Tower {
    let fx = read_json(&tower_fixture(tower.as_str()));
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    let data = SiteData::load().unwrap();
    match tower {
        StudyTower::Gust => {
            build_gust(&mut t, &mut rng, &data).unwrap();
        }
        StudyTower::Needle => {
            build_needle(&mut t, &mut rng, &data).unwrap();
        }
        StudyTower::Gate => {
            build_gate(&mut t, &mut rng, &data).unwrap();
        }
    }
    t
}

/// Whether study point (x, z) lies inside the convex outline `pb` (or on it).
fn inside(pb: &[[f64; 2]], p: [f64; 2]) -> bool {
    let n = pb.len();
    let side = |i: usize| {
        let (a, b) = (pb[i], pb[(i + 1) % n]);
        (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
    };
    (0..n).all(|i| side(i) >= 0.0) || (0..n).all(|i| side(i) <= 0.0)
}

#[test]
#[ignore = "builds the three towers: run by hand for the counts"]
fn count_the_towers() {
    let grids = lit_textures(&mut Lcg::new());
    for tower in [StudyTower::Gust, StudyTower::Needle, StudyTower::Gate] {
        let t = built(tower);
        // At the origin unturned, so a row's plan (x, -y) is the study's (x, z).
        let place = Placement {
            tower: tower.tower_key(),
            centre: [0.0, 0.0],
            yaw_deg: 0.0,
        };
        // One element per prism, so each panel can be checked against its own prism's outline.
        let index: BTreeMap<PieceTag, u32> = t.prims.iter().zip(0..).map(|(p, i)| (p.tag(), i)).collect();
        let element = |tag: &PieceTag| ElementId::new(tower.tower_key(), ElementKind::Slice, index[tag], 0, 0);
        let got = rooms(
            &t.prims,
            &grids,
            &place,
            &|tag, _| Ok(element(tag)),
            &[],
            &[],
            coplanar(),
        )
        .unwrap();
        for prim in &t.prims {
            let Prim::Prism { pb, tag, .. } = prim else {
                continue;
            };
            let Some(rows) = got.out.rows.get(&element(tag)) else {
                continue;
            };
            for row in rows {
                let c = row.part.centre;
                assert!(inside(pb, [c.x, -c.y]), "{tag:?}: a panel at {c:?} outside its prism");
            }
        }
        let r = got.report;
        let clear: Vec<(f64, f64, usize)> = t
            .prims
            .iter()
            .filter(|p| is_clear(&p.tag()))
            .filter_map(|p| match p {
                Prim::Prism {
                    y0,
                    y1,
                    pb,
                    glass: Some(_),
                    ..
                } => Some((*y0, *y1, pb.len())),
                _ => None,
            })
            .collect();
        if tower == StudyTower::Needle {
            assert_eq!(clear.len(), 1, "NEEDLE's one sky stop");
            let (y0, y1, n) = clear[0];
            assert!(
                (y0 - SKY_STOP_GLASS[0]).abs() < NEAR && (y1 - SKY_STOP_GLASS[1]).abs() < NEAR,
                "the sky stop's glass runs {y0} to {y1}"
            );
            assert_eq!(r.clear, n);
        } else {
            assert!(clear.is_empty() && r.clear == 0);
        }
        let glass_quads = t
            .prims
            .iter()
            .filter(|p| matches!(p, Prim::Quad { mat, .. } if GlassTex::from_mat(*mat).is_ok()))
            .count();
        println!(
            "{}: {} glass faces, {} lit rectangles: {} room rows, {} backing rows; {} rooms under the part limit \
             (thinnest {:?}), {} faces; {} clear faces; {glass_quads} glass quads without rooms",
            tower.display_name(),
            r.faces,
            r.lit,
            r.rooms,
            r.backings,
            r.thin_rooms.count,
            r.thin_rooms.thinnest,
            r.thin_backings.count,
            r.clear
        );
        assert_eq!(r.rooms + r.thin_rooms.count, r.lit);
        assert_eq!(r.backings + r.thin_backings.count + r.clear, r.faces);
    }
}
