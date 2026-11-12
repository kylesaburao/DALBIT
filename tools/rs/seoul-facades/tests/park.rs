//! `build_park` against the study: the park alone, built into an empty sink, draws no random numbers, tags every piece
//! with the park, draws exactly the node harness's count per site and material (`groups.json` of `oracle/harness.js`),
//! and its pieces are SKY GATE's fixture's park records: under each material the park's pieces sit in one run of the
//! tower's records (`buildGate` calls `buildPark` once), and there is exactly one place for that run where every sampled
//! record tagged with the park equals its piece within the fixture's bound, with the same site, and no record tagged
//! otherwise falls inside it.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;

use seoul_facades::names::{Builder, Helper, Mat, StudyTower};
use seoul_facades::study::Tower;
use seoul_facades::study::park::{build_park, site};
use seoul_facades::study::rng::Lcg;
use serde_json::Value;
use support::{field, read_json, tower_fixture};

/// Half a step of the export's 4 decimals (`r4`), with floating-point slack: the fixture's bound on a float.
const EXPORT_HALF: f64 = 0.5e-4 + 1e-9;
/// Any seed: the park draws nothing.
const SEED: u32 = 1;
/// A triangle's corners and normals in the export: three floats per corner.
const CORNERS: usize = 3;

/// The kind of piece, by its group in the fixture.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
enum Group {
    Box,
    Tri,
    Blob,
}

impl Group {
    fn key(self) -> &'static str {
        match self {
            Self::Box => field::BOXES,
            Self::Tri => field::TRIS,
            Self::Blob => field::BLOBS,
        }
    }
}

/// The harness's pieces per site and material (`groups.json`'s park rows: `n` for boxes and blobs, two triangles per
/// `quads` for prisms and rings).
const COUNTS: &[(Group, Mat, u32, usize)] = &[
    (Group::Box, Mat::Pave, site::FORECOURT, 2),
    (Group::Box, Mat::Dark, site::LOBBY_DOOR, 2),
    (Group::Box, Mat::Hanji, site::DOOR_LEAVES, 4),
    (Group::Box, Mat::Oak, site::DOOR_CANOPY, 2),
    (Group::Box, Mat::Line, site::CANOPY_LINE, 2),
    (Group::Box, Mat::Dark, site::FORECOURT_BOLLARDS, 10),
    (Group::Box, Mat::Line, site::FORECOURT_BOLLARDS, 10),
    (Group::Box, Mat::Lawn, site::BEDS, 229),
    (Group::Box, Mat::Rock, site::BODIES, 48),
    (Group::Box, Mat::Pave, site::PAVING, 17),
    (Group::Box, Mat::Stone, site::PAVING, 1),
    (Group::Box, Mat::Pave, site::STAIRS, 6),
    (Group::Box, Mat::Oak, site::DECK, 1),
    (Group::Box, Mat::Stone, site::CORE, 1),
    (Group::Box, Mat::Line, site::CORE_LINE, 1),
    (Group::Box, Mat::Giwa, site::CORE_EAVE, 1),
    (Group::Box, Mat::GlassBox, site::CORE_GLASS, 1),
    (Group::Box, Mat::Oak, site::CORE_CANOPY, 1),
    (Group::Box, Mat::Giwa, site::POOL_BED, 1),
    (Group::Box, Mat::Water, site::WATER, 6),
    (Group::Box, Mat::Stone, site::RIMS_ALONG_X, 2),
    (Group::Box, Mat::Stone, site::RIMS_ALONG_Y, 2),
    (Group::Box, Mat::Pave, site::LANDING, 1),
    (Group::Box, Mat::Pave, site::STONES, 11),
    (Group::Box, Mat::Stone, site::PLINTH, 1),
    (Group::Box, Mat::Oak, site::FLOOR, 1),
    (Group::Box, Mat::Oak, site::POSTS, 4),
    (Group::Box, Mat::Oak, site::CENTRE_BLOCK, 1),
    (Group::Tri, Mat::Oak, site::ROOF_CEILING, 40),
    (Group::Tri, Mat::Giwa, site::EAVE, 352),
    (Group::Tri, Mat::Line, site::EAVE_LINE, 352),
    (Group::Tri, Mat::Giwa, site::ROOF, 40),
    (Group::Box, Mat::Oak, site::FINIAL, 1),
    (Group::Box, Mat::Dark, site::SCOPE_POSTS, 6),
    (Group::Box, Mat::Rail, site::SCOPE_HEADS, 6),
    (Group::Box, Mat::Dark, site::BENCHES, 6),
    (Group::Box, Mat::Oak, site::BENCHES, 6),
    (Group::Box, Mat::Dark, site::BOLLARDS, 15),
    (Group::Box, Mat::Line, site::BOLLARDS, 15),
    (Group::Box, Mat::Line, site::UPLIGHTS, 4),
    (Group::Box, Mat::Trunk, site::PINE_TRUNKS, 9),
    (Group::Blob, Mat::Pine, site::PINE_PADS, 88),
    (Group::Box, Mat::Trunk, site::MAPLE_TRUNKS, 18),
    (Group::Blob, Mat::Green, site::MAPLE_LEAVES, 105),
    (Group::Blob, Mat::Maple, site::MAPLE_LEAVES, 200),
    (Group::Box, Mat::Bamboo, site::CULMS, 414),
    (Group::Blob, Mat::Bamboo, site::CULM_CROWNS, 164),
    (Group::Blob, Mat::Azalea, site::AZALEAS, 37),
    (Group::Blob, Mat::Green, site::AZALEAS, 73),
    (Group::Blob, Mat::Rock, site::ROCKS, 64),
    (Group::Box, Mat::Bglass, site::GUARDS, 2),
    (Group::Box, Mat::SigRail, site::GUARDS, 2),
    (Group::Box, Mat::Dark, site::GUARDS, 2),
];

/// One piece as the fixture writes it: its floats in the export's order, its site.
struct Record {
    floats: Vec<f64>,
    site: u32,
}

/// The park's pieces by group and material, in draw order.
fn park() -> (Tower, BTreeMap<(Group, Mat), Vec<Record>>) {
    let mut t = Tower::new();
    let mut rng = Lcg(SEED);
    build_park(&mut t, &mut rng).unwrap();
    assert_eq!(rng, Lcg(SEED), "the park draws no random numbers");
    let mut out: BTreeMap<(Group, Mat), Vec<Record>> = BTreeMap::new();
    for (mat, values) in t.boxes.iter() {
        let recs = out.entry((Group::Box, mat)).or_default();
        recs.extend(values.iter().map(|v| Record {
            floats: v.piece.to_vec(),
            site: v.tag.site,
        }));
    }
    for (mat, values) in t.tris.iter() {
        let recs = out.entry((Group::Tri, mat)).or_default();
        recs.extend(values.iter().map(|v| {
            let mut floats: Vec<f64> = v.piece.p.iter().flatten().copied().collect();
            floats.extend((0..CORNERS).flat_map(|_| v.piece.n));
            Record {
                floats,
                site: v.tag.site,
            }
        }));
    }
    for (mat, values) in t.blobs.iter() {
        let recs = out.entry((Group::Blob, mat)).or_default();
        recs.extend(values.iter().map(|v| Record {
            floats: v.piece.to_vec(),
            site: v.tag.site,
        }));
    }
    (t, out)
}

/// A fixture sample's floats in [`Record`]'s order.
fn sample_floats(group: Group, sample: &Value) -> Vec<f64> {
    let keys: &[&str] = match group {
        Group::Box => &[field::MATRIX],
        Group::Tri => &[field::POS, field::NOR],
        Group::Blob => &[field::VALUES],
    };
    keys.iter()
        .flat_map(|k| sample[*k].as_array().unwrap().iter().map(|v| v.as_f64().unwrap()))
        .collect()
}

fn equal(a: &[f64], b: &[f64]) -> bool {
    a.len() == b.len() && a.iter().zip(b).all(|(x, y)| (x - y).abs() <= EXPORT_HALF)
}

#[test]
fn every_piece_is_the_parks_and_each_site_draws_the_harness_count() {
    let (t, _) = park();
    let mut got: BTreeMap<(Group, Mat, u32), usize> = BTreeMap::new();
    let mut tally = |group: Group, mat: Mat, site: u32| *got.entry((group, mat, site)).or_default() += 1;
    for (mat, values) in t.boxes.iter() {
        values.iter().for_each(|v| tally(Group::Box, mat, v.tag.site));
    }
    for (mat, values) in t.tris.iter() {
        values.iter().for_each(|v| tally(Group::Tri, mat, v.tag.site));
    }
    for (mat, values) in t.blobs.iter() {
        values.iter().for_each(|v| tally(Group::Blob, mat, v.tag.site));
    }
    let want: BTreeMap<(Group, Mat, u32), usize> = COUNTS.iter().map(|&(g, m, s, n)| ((g, m, s), n)).collect();
    assert_eq!(got, want);
    for piece in t.pieces() {
        assert_eq!(piece.tag.builder, Builder::Park);
        assert_eq!(piece.tag.helper, Helper::Inline);
    }
    let boxes_and_blobs = t.boxes.total() + t.blobs.total();
    assert_eq!(t.count, boxes_and_blobs, "count raises for every box and blob");
}

#[test]
fn the_parks_pieces_are_the_fixtures_park_records() {
    let (_, park) = park();
    let fx = read_json(&tower_fixture(StudyTower::Gate.as_str()));
    for ((group, mat), recs) in &park {
        let entry = &fx[group.key()][mat.as_str()];
        let count = entry[field::COUNT].as_u64().unwrap() as usize;
        let samples = entry[field::SAMPLES].as_array().unwrap();
        let tagged = |s: &Value| s[field::TAG][field::BUILDER] == Builder::Park.as_str();
        let first = samples
            .iter()
            .find(|s| tagged(s))
            .map(|s| s[field::INDEX].as_u64().unwrap() as usize);
        let n = recs.len();
        assert!(n <= count, "{group:?} {mat}: {n} park pieces, {count} in the tower");
        let fits = |p: usize| {
            samples.iter().all(|s| {
                let i = s[field::INDEX].as_u64().unwrap() as usize;
                let inside = i >= p && i < p + n;
                if !tagged(s) {
                    return !inside;
                }
                inside && {
                    let r = &recs[i - p];
                    r.site == s[field::TAG][field::SITE].as_u64().unwrap() as u32
                        && equal(&r.floats, &sample_floats(*group, s))
                }
            })
        };
        let places: Vec<usize> = (0..=count - n).filter(|&p| fits(p)).collect();
        match first {
            // A sampled park record pins the run.
            Some(_) => assert_eq!(
                places.len(),
                1,
                "{group:?} {mat}: the park's {n} pieces fit at {places:?}"
            ),
            // Too few to be sampled: the run fits between the tower's other samples.
            None => assert!(!places.is_empty(), "{group:?} {mat}: no room for the park's {n} pieces"),
        }
    }
    for group in [Group::Box, Group::Tri, Group::Blob] {
        for (mat, entry) in fx[group.key()].as_object().unwrap() {
            let parks = entry[field::SAMPLES]
                .as_array()
                .unwrap()
                .iter()
                .any(|s| s[field::TAG][field::BUILDER] == Builder::Park.as_str());
            let mat = Mat::parse(mat).unwrap();
            assert!(
                !parks || park.contains_key(&(group, mat)),
                "{group:?} {mat}: the fixture has park records"
            );
        }
    }
}
