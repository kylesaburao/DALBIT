//! The four layer-1 inputs (package S1) built from the committed pages and the archive, as the graph runs them: each
//! source item made as the binary makes it, each build run on those inputs.
//! - district: DistrictPlan's values as the page writes them, the boulevard walks' ends on their BLOCKS rows, and
//!   the invariant that the bounds plus `reach` are the plates' east edge, where the east run starts;
//! - district block: the held Python Site page's District as written, and the archive's drum and root agreeing with it;
//! - openings: Below's four, with their doors and spans;
//! - archive: the root, drum, columns (CCW), footings, twelve exits, the ground's objects, and the entrance on
//!   SeoulPlan.luau's `Root.landmarks`.
//!
//! The expected numbers are the committed pages' (`studio/context/DistrictPlan.luau`, `SeoulPlanBelow.luau`,
//! `SeoulPlan.luau`) and the held Python Site page's (`oracle::STAGE_A_PAGE`). Run: `cargo test -p seoul-site --test
//! inputs`.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use datum::Datum;
use graph::{BuildInputs, InputId, SourceId};
use luaupage::{Value, parse_page};
use seoul_core::Archive;
use seoul_core::assemble::section_module;
use seoul_core::peers::PageTexts;
use seoul_core::sources::SourceItem;
use seoul_site::consts::site::ENTRY_PLAZA_DEPTH;
use seoul_site::facts::{Face, PlateOpening};
use seoul_site::inputs::district::plates;
use seoul_site::inputs::{archive, district, district_block, openings};
use seoul_site::names::ids::{self, PAGE_BELOW, PAGE_DISTRICT, PAGE_SITE};
use seoul_site::oracle;

/// The committed pages' folder under the repo.
const PAGES: &str = "studio/context";

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Page `name`'s source item, its module `module` and the modules it requires; the Site page is the held Python one
/// (`oracle::stage_a_texts`), as the run reads it.
fn page(name: &str, module: &str) -> SourceItem {
    let texts = if name == PAGE_SITE {
        oracle::stage_a_texts(&repo()).unwrap()
    } else {
        PageTexts::read_module(&repo().join(PAGES), module).unwrap()
    };
    texts.source_as(ids::page_source(name).unwrap()).unwrap()
}

/// A build's inputs from source items.
fn inputs(items: Vec<SourceItem>) -> BuildInputs {
    let values = items
        .into_iter()
        .map(|(id, _, out)| (InputId::Source(id), Arc::<[u8]>::from(out.into_bytes())))
        .collect::<BTreeMap<_, _>>();
    BuildInputs::new(values)
}

#[test]
fn district_reads_districtplan_s_values() {
    let d = district::build(&inputs(vec![page(PAGE_DISTRICT, PAGE_DISTRICT)]))
        .unwrap()
        .facts;
    assert_eq!(
        (d.road_z, d.ground_t, d.reach, d.east_lawn, d.max_part),
        (-0.5, 2.0, 1400.0, 32.0, 2048.0)
    );
    assert_eq!(
        (d.joint, d.grid, d.band, d.band_every, d.setback),
        (0.1, 8.0, 1.0, 2, 30.0)
    );
    assert_eq!(
        (d.boulevard.c, d.boulevard.half, d.boulevard.sw),
        (-200.0, 38.0, [16.0, 16.0])
    );
    assert_eq!(
        (d.saebyeok.c, d.saebyeok.half, d.saebyeok.sw),
        (965.0, 11.0, [8.0, 8.0])
    );
    // DistrictPlan.luau's BLOCKS: BVX_N { 1079, -254, 1289, -238 } (south walk) and { 1016, -162, 1297, -146 } (north)
    assert_eq!(d.walk_ends, [1289.0, 1297.0]);
    assert_eq!(d.bounds, [-463.0, -746.0, 1016.0, 843.0]);
    let s = &d.street;
    assert_eq!(
        (s.tree_crown, s.grate_w, s.lamp_head_l, s.lamp_foot_r),
        (11.0, 4.0, 4.0, 0.6)
    );
    assert_eq!((s.bench_l, s.bin_r, s.bollard_r), (6.0, 0.6, 0.6));
    assert_eq!((s.planter_l, s.planter_w), (8.0, 3.0));
}

#[test]
fn the_bounds_plus_reach_are_the_plates_east_edge_where_the_east_run_starts() {
    let tree = PageTexts::read_module(&repo().join(PAGES), PAGE_DISTRICT)
        .unwrap()
        .tree()
        .unwrap();
    let d = district::read(&tree).unwrap();
    let all = plates::plates(&tree.table).unwrap();
    let edge = plates::east_edge(&all).unwrap();
    assert_eq!(d.bounds[2] + d.reach, edge);
    let east: Vec<_> = all.iter().filter(|p| p[0] >= edge).collect();
    let start = east.iter().map(|p| p[0]).reduce(f64::min);
    assert_eq!(
        start,
        Some(edge),
        "the east run under the east tower starts on the edge"
    );
    assert!(
        all.iter().all(|p| p[2] <= edge || p[0] >= edge),
        "no plate lies across the edge"
    );
    println!(
        "district: bounds {:?}, east edge {edge}, {} east-run plates of {}",
        d.bounds,
        east.len(),
        all.len()
    );
}

#[test]
fn the_district_block_is_the_committed_page_s_and_agrees_with_the_archive() {
    let site = page(PAGE_SITE, &section_module(PAGE_SITE));
    let b = district_block::build(&inputs(vec![site])).unwrap().facts;
    assert_eq!((b.boulevard_y, b.boulevard_end_x), (-200.0, 1405.0));
    let legs: Vec<_> = b.service_road.legs.iter().map(|p| (p.x, p.y)).collect();
    assert_eq!(
        legs,
        [
            (1044.0, -200.0),
            (1044.0, -1002.0),
            (1899.0, -1002.0),
            (1899.0, -815.583)
        ]
    );
    assert_eq!((b.service_road.half, b.service_road.sidewalk), (11.0, 8.0));
    assert_eq!(b.yard, [1918.0, -905.583, 2018.0, -815.583]);
    assert_eq!(b.plate_cuts.len(), 4, "the drum's square and three towers' rects");
    assert_eq!(b.plate_cuts[1], [1953.507, -498.56, 2550.627, 98.56]);
    let a = archive_facts();
    let r = a.drum_r;
    assert_eq!(
        b.plate_cuts[0],
        [a.root.x - r, a.root.y - r, a.root.x + r, a.root.y + r]
    );
    assert_eq!(b.boulevard_y, a.root.y);
    assert_eq!(b.boulevard_end_x, a.root.x - r - ENTRY_PLAZA_DEPTH);
}

#[test]
fn openings_are_below_s_four_with_their_doors() {
    let below = page(PAGE_BELOW, &section_module(PAGE_BELOW));
    let o = openings::build(&inputs(vec![below])).unwrap().facts;
    let want = |key: &str, rect: [f64; 4], door: Option<Face>, span: Option<[f64; 2]>| PlateOpening {
        key: key.to_owned(),
        rect,
        door,
        span,
    };
    assert_eq!(
        o,
        [
            want(
                "ne_stair",
                [1859.0, 12.583, 1890.0, 34.583],
                Some(Face::W),
                Some([24.583, 32.583])
            ),
            want("ramp", [1887.0, -815.583, 1911.0, -623.583], None, None),
            want(
                "yard_stair",
                [1911.0, -815.583, 1921.0, -772.083],
                Some(Face::S),
                Some([1911.0, 1919.0])
            ),
            want("goods_lift", [1908.0, -548.583, 1942.0, -533.583], Some(Face::E), None),
        ]
    );
    assert_eq!(openings::face(""), None);
}

/// The archive node's facts, built from its source items.
fn archive_facts() -> seoul_site::facts::ArchiveFacts {
    let arch = Archive::load(&repo()).unwrap();
    let datum = Datum::load(&repo()).unwrap();
    let items = archive::sources(&arch, &datum).unwrap();
    let ids: Vec<SourceId> = items.iter().map(|(id, _, _)| id.clone()).collect();
    archive::build(&inputs(items), &ids).unwrap().facts
}

/// SeoulPlan.luau's `Root.landmarks.<name>`.
fn landmark(name: &str) -> (f64, f64) {
    let text = std::fs::read_to_string(repo().join(PAGES).join("SeoulPlan.luau")).unwrap();
    let page = parse_page(&text).unwrap();
    let get = |v: &Value, k: &str| v.as_map().unwrap().get(k).unwrap().clone();
    let p = get(&get(&get(&page.ret, "Root"), "landmarks"), name);
    let n = |v: &Value| match v {
        Value::Number(n) => n.value(),
        _ => panic!("not a number"),
    };
    match p {
        Value::List(xs) => (n(&xs[0]), n(&xs[1])),
        other => panic!("{other:?}"),
    }
}

#[test]
fn the_archive_gives_root_drum_columns_footings_exits_ground_and_entrance() {
    let a = archive_facts();
    assert_eq!((a.root.x, a.root.y), (1700.0, -200.0));
    assert_eq!(a.drum_r, 250.0);
    assert_eq!(a.columns.len(), 6);
    assert!(a.columns.iter().all(|c| poly::polygon::signed_area(c) > 0.0));
    assert_eq!(a.footings.len(), 6);
    assert!(
        a.footing_top < 0.0,
        "the footings stand under the street: top {}",
        a.footing_top
    );
    assert_eq!(a.exits.len(), 12);
    assert_eq!(a.exits[0].route_id, "operations.exit_route.001");
    assert!(a.exits.iter().all(|e| e.width > 0.0 && e.group == "operations"));
    let (ex, ey) = landmark("entrance");
    assert_eq!((pyround3(a.entrance.x), pyround3(a.entrance.y)), (ex, ey));
    let [x0, _, x1, _] = a.prism_slot;
    assert!(x0 < x1);
    println!(
        "archive: {} ground points, footing top {}, prism slot {:?}",
        a.ground.len(),
        a.footing_top,
        a.prism_slot
    );
}

/// The page's lattice: 3 places.
fn pyround3(v: f64) -> f64 {
    seoul_core::pyround(v, 3)
}

#[test]
fn each_from_repo_is_its_build_s_facts() {
    let r = repo();
    let district = district::build(&inputs(vec![page(PAGE_DISTRICT, PAGE_DISTRICT)]))
        .unwrap()
        .facts;
    assert_eq!(district::from_repo(&r).unwrap(), district);
    let site = page(PAGE_SITE, &section_module(PAGE_SITE));
    assert_eq!(
        district_block::from_repo(&r).unwrap(),
        district_block::build(&inputs(vec![site])).unwrap().facts
    );
    let below = page(PAGE_BELOW, &section_module(PAGE_BELOW));
    assert_eq!(
        openings::from_repo(&r).unwrap(),
        openings::build(&inputs(vec![below])).unwrap().facts
    );
    assert_eq!(archive::from_repo(&r).unwrap(), archive_facts());
}
