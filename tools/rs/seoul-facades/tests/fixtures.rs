//! The committed oracle reads whole: each tower's fixture parses and agrees with its export's meta (its counts, its
//! place in the build order, its seeds chained tower to tower), every material key it holds is a [`Mat`] and back, the
//! lit-room grids are well formed, and the data cut from the spec parses and is the spec's (the ceiling's runs decode
//! to the gate fixture's rows, each tower's site is its fixture's, the stadium's tables are whole). The shared parity
//! bound holds a sample to itself and not past it.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeSet;
use std::path::Path;

use seoul_facades::SPEC_SHA256;
use seoul_facades::names::{Builder, Helper, Mat, STUDY_BUILD_ORDER, StudyTower};
use serde_json::Value;
use support::{
    CEIL_FILE, DATA, FIXTURES, PARK_FILE, ROOMS_FILE, SITE_FILE, SITE_SITES, SITE_STADIUM, SPEC_FILE, TOL,
    assert_sample, decode_ceiling, field, meta, read_json, rooms, sample_diff, sites, stadium,
};

/// Each record group's key in a fixture and its name under `meta.counts`.
const GROUPS: [(&str, &str); 3] = [
    (field::BOXES, field::BOXES),
    (field::TRIS, meta::TRIANGLES),
    (field::BLOBS, field::BLOBS),
];

fn fixture(tower: StudyTower) -> Value {
    read_json(&support::tower_fixture(tower.as_str()))
}

#[test]
fn each_fixture_is_its_tower_in_the_build_order() {
    assert_eq!(
        StudyTower::BUILD_ORDER,
        StudyTower::ALL,
        "the table's order is the build order"
    );
    let mut seed = None;
    for tower in StudyTower::BUILD_ORDER {
        let fx = fixture(tower);
        assert_eq!(fx[field::SPEC_SHA256], SPEC_SHA256);
        let m = &fx[field::META];
        assert_eq!(m[meta::TOWER], tower.as_str());
        assert_eq!(m[meta::NAME], tower.display_name());
        assert_eq!(m[meta::ORDER_INDEX], tower.order_index());
        assert_eq!(m[meta::BUILD_ORDER], serde_json::json!(STUDY_BUILD_ORDER));
        if let Some(seed) = seed {
            assert_eq!(m[meta::SEED_START], seed, "{tower} starts where the tower before ends");
        }
        seed = Some(m[meta::SEED_END].clone());
    }
}

#[test]
fn each_fixture_counts_equal_its_exports_and_samples_are_well_placed() {
    for tower in StudyTower::BUILD_ORDER {
        let fx = fixture(tower);
        let every = fx[field::EVERY].as_u64().unwrap() as usize;
        for (group, counted) in GROUPS {
            let records = fx[group].as_object().unwrap();
            let counts = fx[field::META][meta::COUNTS][counted].as_object().unwrap();
            let keys = |m: &serde_json::Map<String, Value>| m.keys().cloned().collect::<Vec<_>>();
            assert_eq!(keys(records), keys(counts), "{tower} {group}: keys");
            for (mat, rec) in records {
                let count = rec[field::COUNT].as_u64().unwrap() as usize;
                assert_eq!(counts[mat], count, "{tower} {group} {mat}: count");
                let at: Vec<usize> = rec[field::SAMPLES]
                    .as_array()
                    .unwrap()
                    .iter()
                    .map(|s| s[field::INDEX].as_u64().unwrap() as usize)
                    .collect();
                let mut want: Vec<usize> = (0..count).step_by(every).collect();
                if count > 0 && want.last() != Some(&(count - 1)) {
                    want.push(count - 1);
                }
                assert_eq!(at, want, "{tower} {group} {mat}: sampled indices");
            }
        }
    }
}

#[test]
fn every_material_key_is_a_mat_and_every_mat_is_used() {
    let mut used = BTreeSet::new();
    for tower in StudyTower::BUILD_ORDER {
        let fx = fixture(tower);
        let materials = fx[field::META][meta::MATERIALS].as_object().unwrap().keys();
        let groups = GROUPS
            .iter()
            .flat_map(|(group, _)| fx[*group].as_object().unwrap().keys());
        for key in materials.chain(groups) {
            let mat = Mat::parse(key).unwrap();
            assert_eq!(mat.as_str(), key);
            used.insert(mat);
        }
    }
    assert_eq!(
        used.into_iter().collect::<Vec<_>>(),
        Mat::ALL,
        "the table is exactly the exports' keys"
    );
}

#[test]
fn every_tag_names_a_builder_and_a_helper() {
    for tower in StudyTower::BUILD_ORDER {
        let fx = fixture(tower);
        for group in [field::BOXES, field::TRIS, field::BLOBS] {
            for rec in fx[group].as_object().unwrap().values() {
                for sample in rec[field::SAMPLES].as_array().unwrap() {
                    let tag = &sample[field::TAG];
                    Builder::parse(tag[field::BUILDER].as_str().unwrap()).unwrap();
                    Helper::parse(tag[field::HELPER].as_str().unwrap()).unwrap();
                    assert!(tag[field::SITE].as_u64().unwrap() > 0);
                }
            }
        }
    }
}

#[test]
fn the_room_grids_are_well_formed() {
    let doc = read_json(&Path::new(FIXTURES).join(ROOMS_FILE));
    let n = doc[rooms::N].as_u64().unwrap() as usize;
    let gate = fixture(StudyTower::BUILD_ORDER[0]);
    assert_eq!(
        doc[rooms::SEED_AFTER],
        gate[field::META][meta::SEED_START],
        "the towers start where the rooms end"
    );
    assert!(doc[rooms::SEED_START].as_u64().is_some());
    let grids = doc[rooms::GRIDS].as_array().unwrap();
    for grid in grids {
        let tones = grid[rooms::TONES].as_array().unwrap().len() as u32;
        let rows = grid[rooms::ROWS].as_array().unwrap();
        assert_eq!(rows.len(), n);
        let (mut lit, mut blinded) = (0u64, 0u64);
        for row in rows {
            let row = row.as_str().unwrap();
            assert_eq!(row.chars().count(), n);
            for cell in row.chars().filter(|c| *c != rooms::UNLIT) {
                let code = u32::from(cell) - u32::from(rooms::FIRST);
                assert!(code < tones * rooms::SLOTS, "cell {cell:?}");
                lit += 1;
                blinded += u64::from(code % rooms::SLOTS != 0);
            }
        }
        assert_eq!(grid[rooms::LIT], lit);
        assert_eq!(grid[rooms::BLINDED], blinded);
        // litTexture draws once per row, once per cell, then per lit cell its tone and blind test, and a blind's size.
        let cells = (n * n) as u64;
        assert_eq!(
            grid[rooms::DRAWS],
            n as u64 + cells + rooms::DRAWS_PER_LIT * lit + blinded
        );
    }
}

#[test]
fn the_spec_data_parses() {
    let data = Path::new(DATA);
    let park = read_json(&data.join(PARK_FILE));
    assert!(!park.as_object().unwrap().is_empty());
    let rle = std::fs::read_to_string(data.join(CEIL_FILE)).unwrap();
    let gate = fixture(StudyTower::Gate);
    let want: Vec<String> = gate[field::CEILING][field::ROWS]
        .as_array()
        .unwrap()
        .iter()
        .map(|r| r.as_str().unwrap().to_owned())
        .collect();
    assert_eq!(want.len(), want[0].len(), "the painting is square");
    assert_eq!(decode_ceiling(&rle, want[0].len()), want);
    let spec = std::fs::read_to_string(data.join(SPEC_FILE)).unwrap();
    assert_eq!(spec.trim_end(), SPEC_SHA256, "the data files were cut from the spec");
}

#[test]
fn the_sites_are_the_fixtures_and_the_stadium_is_whole() {
    let doc = read_json(&Path::new(DATA).join(SITE_FILE));
    let (site_data, stad) = (&doc[SITE_SITES], &doc[SITE_STADIUM]);
    for tower in StudyTower::BUILD_ORDER {
        let key = tower.as_str();
        let fx = fixture(tower);
        let site = &fx[field::META][meta::SITE];
        assert_eq!(site[meta::CENTRE], site_data[key][sites::CENTRE], "{key}: centre");
        assert_eq!(site[meta::YAW_DEGREES], site_data[key][sites::YAW], "{key}: yaw");
        assert!(fx[field::META][meta::COLLAR_BAY].is_object(), "{key}: its collar bay");
        for table in stadium::PER_TOWER {
            assert!(!stad[table][key].is_null(), "{key}: STADIUM.{table}");
        }
    }
    let side = 2 * stad[stadium::HALF].as_u64().unwrap() as usize + 1;
    let grid = stad[stadium::GRID].as_array().unwrap();
    assert_eq!(grid.len(), side, "the roof grid's rows");
    for row in grid {
        assert_eq!(row.as_array().unwrap().len(), side, "the roof grid is square");
    }
}

#[test]
fn the_parity_bound_takes_a_sample_within_its_rounding_and_not_past_it() {
    let gate = fixture(StudyTower::Gate);
    let (_, rec) = gate[field::BOXES].as_object().unwrap().iter().next().unwrap();
    let sample = &rec[field::SAMPLES][0][field::MATRIX];
    let mut built: Vec<f64> = sample.as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect();
    built[0] += TOL / 2.0;
    assert_sample(sample, &built, "half the bound off");
    built[0] += TOL;
    assert!(sample_diff(sample, &built) > TOL);
}
