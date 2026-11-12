//! L7's element map on the three towers as the port builds them (each from its fixture's `seedStart`), with the
//! lowering run through it, each part's finish its material's (`lower::finish`): per tower the elements, the largest
//! element by pieces placed ([`ElementMap::counts`]) and by parts lowered, printed; every lowered row's element is a
//! placed piece's, never the container's fallback; and the planting's rows per tower (L4).
//!
//! `cargo test -p seoul-facades --test game_elements_towers -- --ignored --nocapture`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;

use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::planting::planting;
use seoul_facades::lower::finish::finish;
use seoul_facades::lower::{Coplanar, Placement, lower};
use seoul_facades::names::{ElementId, Mat, StudyTower};
use seoul_facades::study::gate::build_gate;
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::needle::build_needle;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{PieceTag, Tower};
use support::{meta, parity, read_json, tower_fixture};

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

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

#[test]
#[ignore = "builds and lowers the three towers: run by hand for the counts"]
fn count_the_elements() {
    for tower in [StudyTower::Gust, StudyTower::Needle, StudyTower::Gate] {
        let t = built(tower);
        let key = tower.tower_key();
        let map = ElementMap::of(key, &t, &t.prims).unwrap();
        let counts = map.counts();
        let (most_pieces, pieces) = counts.iter().max_by_key(|(_, n)| **n).unwrap();
        let place = Placement {
            tower: key,
            centre: [0.0, 0.0],
            yaw_deg: 0.0,
        };
        let lowered = lower(
            &t,
            &t.prims,
            &place,
            &|mat: Mat| finish(mat, key),
            &|tag: &PieceTag| map.element_of(tag),
            &[],
            coplanar(),
        )
        .unwrap();
        assert!(
            !lowered.rows.contains_key(&ElementId::container(key)),
            "a lowered row fell back to the container"
        );
        let parts: BTreeMap<ElementId, usize> = lowered.rows.iter().map(|(id, rows)| (*id, rows.len())).collect();
        let (most_parts, n_parts) = parts.iter().max_by_key(|(_, n)| **n).unwrap();
        println!(
            "{}: {} elements placed, the largest {} with {pieces} pieces; {} elements with rows, {} parts, the largest {} \
             with {n_parts} parts",
            tower.display_name(),
            counts.len(),
            most_pieces,
            parts.len(),
            parts.values().sum::<usize>(),
            most_parts
        );
    }
}

#[test]
#[ignore = "builds the three towers: run by hand for the counts"]
fn count_the_planting_rows() {
    for tower in [StudyTower::Gust, StudyTower::Needle, StudyTower::Gate] {
        let t = built(tower);
        let key = tower.tower_key();
        let map = ElementMap::of(key, &t, &t.prims).unwrap();
        let place = Placement {
            tower: key,
            centre: [0.0, 0.0],
            yaw_deg: 0.0,
        };
        let out = planting(&t, &place, &|tag: &PieceTag| map.element_of(tag)).unwrap();
        let rows: usize = out.rows.values().map(Vec::len).sum();
        println!(
            "{}: {rows} planting rows in {} elements, from {} blobs",
            tower.display_name(),
            out.rows.len(),
            t.blobs.total()
        );
    }
}
