//! The Site's skeleton: every layer registers on sample plans with ids that parse as graph node ids, each layer's graph
//! validates once the earlier layers' outputs stand in as sources, every kind of the table is registered, each build
//! is a typed `Unported` until its package fills it (a filled kind, `PORTED`, fails on its first undeclared input), and
//! the names and the check table hold their invariants.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;

use graph::{BuildError, BuildInputs, Fingerprint, Graph, InputId, NodeId, SourceId};
use keepout::{Clearance, KeepOutClass};
use seoul_core::ElementId;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::kit_path;
use seoul_site::checks::{CHECKS, Form};
use seoul_site::names::KEEP_OUT;
use seoul_site::names::ids;
use seoul_site::names::keepout as site_keepout;
use seoul_site::names::kinds::{
    APPROACH, APRON, ARCHIVE, CHECK, COLUMNS, DISTRICT, DISTRICT_BLOCK, DRUM, ENTRANCE_COURT, ENTRY, EXIT, FACE_KERB,
    FILL_ORDER, FOOTPATH, FOOTPRINT, FORECOURT, FRAME, FRAMES, GROVES, HEAD, KINDS, LAWN, Layer, OPENING, OPENINGS,
    PATH_LAMPS, PLATE, PLAZA, RING_FURNITURE, SERVICE_HEAD, WALK, YARD, kind_of,
};
use seoul_site::primaries::footprint::FootprintSource;
use seoul_site::register::*;
use seoul_site::{NodeCtx, fills, primaries};

/// The tier table's `site.*` rows, read in the test (the table is the checks crate's).
const TIERS: &str = include_str!("../../checks/tables/seoul.tiers");
/// The rows' prefix.
const SITE_PREFIX: &str = "site.";
/// The exits' serials.
const EXITS: std::ops::RangeInclusive<u32> = 1..=12;
/// The kinds whose packages have filled their builds.
const PORTED: [&str; 29] = [
    DISTRICT,
    DISTRICT_BLOCK,
    OPENINGS,
    ARCHIVE,
    FOOTPRINT,
    DRUM,
    COLUMNS,
    OPENING,
    HEAD,
    FRAME,
    PLATE,
    PLAZA,
    APRON,
    ENTRY,
    LAWN,
    FORECOURT,
    EXIT,
    WALK,
    FACE_KERB,
    FOOTPATH,
    ENTRANCE_COURT,
    YARD,
    SERVICE_HEAD,
    FRAMES,
    APPROACH,
    RING_FURNITURE,
    PATH_LAMPS,
    GROVES,
    CHECK,
];

fn consts() -> Vec<SourceId> {
    vec![kit_path(&["Detail", "COPLANAR_SET"]).unwrap()]
}

fn page(name: &str) -> Vec<SourceId> {
    vec![ids::page_source(name).unwrap()]
}

/// Adds every source a node reads that the graph lacks (an earlier layer's output or a source item), then validates.
fn validate_with_sources(g: &mut Graph) {
    let missing: BTreeSet<SourceId> = g
        .nodes()
        .flat_map(|n| n.inputs().iter().cloned())
        .filter_map(|i| match i {
            InputId::Source(s) => Some(s),
            InputId::Node(_) => None,
        })
        .filter(|s| g.source(s).is_none())
        .collect();
    for s in missing {
        let fp = Fingerprint::of_bytes(s.as_str().as_bytes());
        g.add_source(s, fp, graph::encode(&()).unwrap()).unwrap();
    }
    g.validate().unwrap();
}

/// Every layer's graph, in run order.
fn layers() -> Vec<(Layer, Graph)> {
    let ctx = NodeCtx::new().unwrap();
    let towers = TowerKey::ALL.to_vec();
    let mut out = Vec::new();
    let mut g = Graph::new();
    let interface = InterfacePlan {
        district: page(ids::PAGE_DISTRICT),
        district_block: page(ids::PAGE_SITE),
        openings: page(ids::PAGE_BELOW),
        archive: consts(),
    };
    register_interface(&mut g, &ctx, &interface).unwrap();
    out.push((Layer::Interface, g));
    let mut g = Graph::new();
    register_primary(
        &mut g,
        &ctx,
        &PrimaryPlan {
            towers: towers.clone(),
            footprints: FootprintSource::default(),
            consts: consts(),
        },
    )
    .unwrap();
    out.push((Layer::Primary, g));
    let mut g = Graph::new();
    let fill = FillPlan {
        towers: towers.clone(),
        forecourts: ids::FORECOURTS.to_vec(),
        exits: EXITS.collect(),
        courts: towers.clone(),
        approaches: vec![ids::GOODS_LIFT],
        consts: consts(),
    };
    register_fill(&mut g, &ctx, &fill).unwrap();
    out.push((Layer::Fill, g));
    let mut g = Graph::new();
    let walk = fills::walk::id(ids::tower_key(towers[0])).unwrap();
    let pieces = PiecesPlan {
        towers,
        lamps: vec![walk.clone()],
        groves: vec![fills::lawn::id(ids::MAIN).unwrap()],
        consts: consts(),
    };
    register_pieces(&mut g, &ctx, &pieces).unwrap();
    out.push((Layer::Pieces, g));
    let mut g = Graph::new();
    let checks = CheckPlan {
        element_checks: vec![ElementCheck {
            check: "yard_setback".into(),
            element: fills::yard::id(ids::MAIN).unwrap(),
            reads: primaries::footprint_ids(&TowerKey::ALL).unwrap(),
        }],
        main_checks: vec![MainCheck {
            check: "no_holes".into(),
            reads: vec![walk],
        }],
    };
    register_check(&mut g, &ctx, &checks).unwrap();
    out.push((Layer::Check, g));
    out
}

#[test]
fn every_layer_registers_and_validates() {
    let mut kinds = BTreeSet::new();
    let mut count = 0;
    for (layer, mut g) in layers() {
        for n in g.nodes() {
            let id = n.id();
            assert_eq!(NodeId::new(id.as_str()).unwrap(), *id);
            ElementId::new(id.as_str()).unwrap();
            assert_eq!(id.section(), ids::SECTION);
            let kind = kind_of(id.kind()).unwrap_or_else(|| panic!("{id}: no kind"));
            assert_eq!(kind.layer, layer, "{id}");
            assert_eq!(n.kind(), kind.name);
            kinds.insert(kind.name);
            count += 1;
        }
        validate_with_sources(&mut g);
    }
    println!("skeleton: {count} nodes over {} kinds", kinds.len());
    assert_eq!(kinds.len(), KINDS.len(), "every kind registered");
}

#[test]
fn a_build_is_a_typed_unported() {
    for (_, g) in layers() {
        for n in g.nodes() {
            let err = (n.build_fn())(&BuildInputs::default()).unwrap_err();
            if PORTED.contains(&n.kind()) {
                // A ported kind reads its inputs first: with none given, its first is undeclared.
                assert!(matches!(err, BuildError::Undeclared(_)), "{}: {err:?}", n.id());
                continue;
            }
            let BuildError::Failed(text) = err else {
                panic!("{}: {err:?}", n.id())
            };
            assert!(text.contains("unported") && text.contains(n.kind()), "{text}");
        }
    }
}

#[test]
fn a_later_layer_is_refused() {
    let frame = primaries::frame::id().unwrap();
    assert!(ids::link(Layer::Interface, &frame).is_err());
    assert!(matches!(ids::link(Layer::Fill, &frame).unwrap(), InputId::Source(_)));
    assert!(matches!(ids::link(Layer::Primary, &frame).unwrap(), InputId::Node(_)));
    let form = ids::towers_form(TowerKey::Gust).unwrap();
    assert!(matches!(ids::link(Layer::Primary, &form).unwrap(), InputId::Source(_)));
    assert!(ids::producer_layer(&NodeId::new("seoul.roof.shell.main").unwrap()).is_err());
}

#[test]
fn the_keep_out_table_has_one_row_per_class() {
    let mut classes = BTreeSet::new();
    for row in &KEEP_OUT {
        assert!(classes.insert(row.class), "class {} twice", row.class);
        KeepOutClass::new(row.class).unwrap();
        Clearance::new(row.clearance, 0.0).unwrap();
        site_keepout::class(row.class).unwrap();
        for k in row.reserved_by.iter().chain(row.consumers) {
            assert!(kind_of(k).is_some(), "{}: no kind {k}", row.class);
        }
    }
    let mut kinds = BTreeSet::new();
    assert!(KINDS.iter().all(|k| kinds.insert(k.name)), "a kind twice");
    assert!(FILL_ORDER.iter().all(|k| kind_of(k).is_some()));
}

#[test]
fn the_check_table_is_the_tier_tables_site_rows() {
    let tiers: Vec<(&str, &str)> = TIERS
        .lines()
        .filter_map(|l| l.strip_prefix(SITE_PREFIX))
        .filter_map(|l| {
            let mut words = l.split_whitespace();
            Some((words.next()?, words.next()?))
        })
        .collect();
    let ours: Vec<&str> = CHECKS.iter().map(|c| c.id).collect();
    let theirs: Vec<&str> = tiers.iter().map(|(id, _)| *id).collect();
    assert_eq!(ours, theirs);
    for (c, (_, tier)) in CHECKS.iter().zip(&tiers) {
        assert_eq!(c.form == Form::Retired, *tier == "retired", "{}", c.id);
        assert!(
            c.kinds.iter().all(|k| *k == ids::SECTION || kind_of(k).is_some()),
            "{}",
            c.id
        );
    }
}
