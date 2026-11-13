//! Production's skeleton: every layer registers on sample plans with ids that parse as graph node ids, each layer's
//! graph validates once the earlier layers' outputs stand in as sources, every kind of the table is registered once
//! per id, each unported build is a typed `Unported`, and the names hold their invariants.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;

use graph::{BuildError, BuildInputs, Fingerprint, Graph, InputId, NodeId, SourceId};
use keepout::{Clearance, KeepOutClass};
use seoul_core::ElementId;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::archive_object;
use seoul_production::compounds::floor::CompoundFloorSpec;
use seoul_production::compounds::rows::CompoundSpec;
use seoul_production::fixtures::model::FixtureSpec;
use seoul_production::lines::ring_lines::RingLinesSpec;
use seoul_production::lines::strips::StripsSpec;
use seoul_production::names::ids::{self, MAIN, link, roof, stadium};
use seoul_production::names::kinds::{
    COMPOUND, COMPOUND_FLOOR, COMPOUND_INDEX, CROSS, HANGERS, KINDS, Layer, PA, PORTAL, RIG_ENVELOPE, RIG_ENVELOPES,
    RING, RISER, RISERS, kind_of,
};
use seoul_production::names::{KEEP_OUT, keepout as classes, rows};
use seoul_production::nodes::{Member, MemberKind};
use seoul_production::register::*;
use seoul_production::show::fixturelist::FixtureRowsSpec;
use seoul_production::{ElementOut, NodeCtx};

/// The kinds whose builds are filled: the envelope and portal nodes, the compound nodes and the rig's members, which
/// read their inputs first.
const PORTED: [&str; 12] = [
    RIG_ENVELOPE,
    RIG_ENVELOPES,
    PORTAL,
    COMPOUND_INDEX,
    COMPOUND_FLOOR,
    RISER,
    RISERS,
    COMPOUND,
    RING,
    CROSS,
    PA,
    HANGERS,
];
const COMPOUNDS: [u32; 2] = [1, 2];
const HANGS: [u32; 2] = [1, 2];
/// A stand-in peer node's kind.
const PEER_KIND: &str = "peer";

fn rings() -> Vec<String> {
    vec![
        "rigging.production_annulus.001".to_owned(),
        "house.rigging.outer_annulus.001".to_owned(),
    ]
}

fn src(id: &str) -> Vec<SourceId> {
    vec![archive_object(id).unwrap()]
}

fn members() -> Vec<Member> {
    vec![
        Member {
            id: "rigging.portal_footing.001".to_owned(),
            kind: MemberKind::Footing,
        },
        Member {
            id: "rigging.portal_column.001".to_owned(),
            kind: MemberKind::Column {
                beams: vec!["rigging.portal_collecting_beam.002".to_owned()],
            },
        },
        Member {
            id: "rigging.portal_collecting_beam.002".to_owned(),
            kind: MemberKind::Beam,
        },
    ]
}

fn interface() -> InterfacePlan {
    InterfacePlan {
        compound_sources: src("production.compound_plinth.001"),
        compounds: COMPOUNDS
            .iter()
            .map(|&n| CompoundFloorSpec {
                n,
                sources: src("production.distribution_cabinet.001"),
            })
            .collect(),
        riser_sources: src("basement.production_shaft.001"),
        members: members(),
        rings: rings(),
        ring_sources: src("rigging.production_annulus.001"),
        cross_sources: src("rigging.cross_member.001"),
        hangs: HANGS.to_vec(),
        pa_sources: src("rigging.central_pa_hanger.001"),
    }
}

fn tables() -> TablesPlan {
    TablesPlan {
        spots_sources: src("stage.stage_base.001"),
        detail_sources: src("stage.dj_counter.001"),
        monitors_sources: src("experience.perimeter_monitor.001"),
        hangs: HANGS.to_vec(),
        sound_sources: vec![],
        laser_sources: vec![],
        fixture_rows: FixtureRowsSpec {
            rings: rings(),
            hangs: HANGS.to_vec(),
            sources: src("rigging.ring_moving_light.001"),
        },
        fixtures: vec![FixtureSpec {
            key: "Head001".to_owned(),
            mounts: vec![ids::production(RING, &rings()[0]).unwrap()],
            sources: vec![],
        }],
        sensors: vec![SensorSpec {
            id: "experience.rig_sensor.001".to_owned(),
            sources: src("experience.rig_sensor.001"),
        }],
    }
}

fn fill() -> FillPlan {
    FillPlan {
        compounds: COMPOUNDS.iter().map(|&n| CompoundSpec { n, sources: vec![] }).collect(),
        posts: vec![1],
        ring_lines: vec![RingLinesSpec {
            ring: rings()[0].clone(),
            tiles: vec![],
        }],
        strips: vec![StripsSpec {
            run: 1,
            ring: rings()[0].clone(),
            tiles: vec![],
        }],
    }
}

fn check_plan(elements: &[NodeId]) -> CheckPlan {
    CheckPlan {
        element_checks: vec![ElementCheck {
            check: "led-vs-carrier".to_owned(),
            element: elements[1].clone(),
            reads: vec![elements[0].clone()],
        }],
        main_checks: vec![MainCheck {
            check: "built-id-once".to_owned(),
            reads: elements.to_vec(),
        }],
    }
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

/// Adds a stand-in node for every node input the graph lacks: another section's node of the same layer, which the
/// shared layer's graph holds when every section has registered.
fn stand_in_peers(g: &mut Graph) {
    let present: BTreeSet<NodeId> = g.nodes().map(|n| n.id().clone()).collect();
    let missing: BTreeSet<NodeId> = g
        .nodes()
        .flat_map(|n| n.inputs().iter().cloned())
        .filter_map(|i| match i {
            InputId::Node(id) if !present.contains(&id) => Some(id),
            _ => None,
        })
        .collect();
    for id in missing {
        assert_ne!(id.section(), ids::SECTION, "{id}: a Production input not registered");
        let node = graph::Node::new(
            id.clone(),
            PEER_KIND,
            Fingerprint::of_bytes(b"peer"),
            Fingerprint::of_bytes(id.as_str().as_bytes()),
            vec![],
            |_: &BuildInputs| Ok(graph::encode(&()).unwrap()),
        );
        g.add_node(node).unwrap();
    }
}

/// Every layer's graph, in run order.
fn layers() -> Vec<(Layer, Graph)> {
    let ctx = NodeCtx::new().unwrap();
    let mut out = Vec::new();
    let mut g = Graph::new();
    register_interface(&mut g, &ctx, &interface()).unwrap();
    out.push((Layer::Interface, g));
    let mut g = Graph::new();
    let primary = PrimaryPlan {
        towers: TowerKey::ALL.to_vec(),
        rings: rings(),
        sources: src("rigging.primary_hanger.001"),
    };
    register_primary(&mut g, &ctx, &primary).unwrap();
    out.push((Layer::Primary, g));
    let mut g = Graph::new();
    register_tables(&mut g, &ctx, &tables()).unwrap();
    out.push((Layer::Tables, g));
    let mut g = Graph::new();
    register_fill(&mut g, &ctx, &fill()).unwrap();
    out.push((Layer::Fill, g));
    let mut g = Graph::new();
    let show = ShowPlan {
        rings: rings(),
        sources: vec![],
    };
    register_show(&mut g, &ctx, &show).unwrap();
    out.push((Layer::Show, g));
    let elements: Vec<NodeId> = out[3].1.nodes().map(|n| n.id().clone()).take(2).collect();
    let mut g = Graph::new();
    register_check(&mut g, &ctx, &check_plan(&elements)).unwrap();
    out.push((Layer::Check, g));
    out
}

#[test]
fn every_layer_registers_and_validates() {
    let mut kinds = BTreeSet::new();
    let mut ids_seen = BTreeSet::new();
    for (layer, mut g) in layers() {
        for n in g.nodes() {
            let id = n.id();
            assert_eq!(NodeId::new(id.as_str()).unwrap(), *id);
            ElementId::new(id.as_str()).unwrap();
            assert_eq!(id.section(), ids::SECTION);
            assert!(ids_seen.insert(id.clone()), "{id} registered twice");
            let kind = kind_of(id.kind()).unwrap_or_else(|| panic!("{id}: no kind"));
            assert_eq!(kind.layer, layer, "{id}");
            assert_eq!(n.kind(), kind.name);
            kinds.insert(kind.name);
        }
        stand_in_peers(&mut g);
        validate_with_sources(&mut g);
    }
    println!("skeleton: {} nodes over {} kinds", ids_seen.len(), kinds.len());
    assert_eq!(kinds.len(), KINDS.len(), "every kind registered");
    let mut names = BTreeSet::new();
    assert!(KINDS.iter().all(|k| names.insert(k.name)), "a kind twice");
}

#[test]
fn a_build_is_a_typed_unported() {
    for (_, g) in layers() {
        for n in g.nodes() {
            let err = (n.build_fn())(&BuildInputs::default()).unwrap_err();
            if PORTED.contains(&n.kind()) {
                // A ported kind reads its inputs first: with none given, it fails on them, never as unported.
                assert!(!err.to_string().contains("unported"), "{}: {err:?}", n.id());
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
fn an_earlier_layer_is_a_source_and_a_later_one_is_refused() {
    let hangers = ids::production(HANGERS, MAIN).unwrap();
    assert!(link(Layer::Interface, &hangers).is_err());
    assert!(matches!(link(Layer::Primary, &hangers).unwrap(), InputId::Node(_)));
    assert!(matches!(link(Layer::Tables, &hangers).unwrap(), InputId::Source(_)));
    let trusses = ids::roof_main(roof::TRUSSES).unwrap();
    assert!(matches!(link(Layer::Interface, &trusses).unwrap(), InputId::Node(_)));
    let curve = ids::spine_curve(TowerKey::Gust).unwrap();
    assert!(link(Layer::Interface, &curve).is_err());
    assert!(matches!(link(Layer::Primary, &curve).unwrap(), InputId::Node(_)));
    let interfaces = ids::stadium_main(stadium::INTERFACES).unwrap();
    assert!(matches!(link(Layer::Tables, &interfaces).unwrap(), InputId::Source(_)));
    let unknown = ids::of(ids::STADIUM, "drum_bay", "k001").unwrap();
    assert!(link(Layer::Check, &unknown).is_err());
}

#[test]
fn an_element_out_round_trips() {
    let id = ElementId::of(ids::SECTION, RING, &rings()[0]).unwrap();
    let raw = geom::Solid::Ball(geom::solid::Ball::new(geom::Vec3::ZERO, 1.0).unwrap());
    let class = classes::class(classes::RING_MOUNT).unwrap();
    let keep = keepout::KeepOut::inflated(
        id.node_id().clone(),
        class,
        &raw,
        Clearance::new("LIT_CLEAR", 0.0).unwrap(),
    )
    .unwrap();
    let out = ElementOut {
        rows: seoul_core::ElementRows::new(id),
        keep_outs: vec![keep],
        facts: vec![1.5_f64, 2.5],
        layout: (),
    };
    let bytes = graph::encode(&out).unwrap();
    let back: ElementOut<Vec<f64>> = graph::decode(bytes.as_bytes()).unwrap();
    assert_eq!(back, out);
}

#[test]
fn the_keep_out_table_has_one_row_per_class_apart_from_the_core_table() {
    let mut seen = BTreeSet::new();
    for row in &KEEP_OUT {
        assert!(seen.insert(row.class), "class {} twice", row.class);
        assert!(
            seoul_core::keepouts::row(row.class).is_none(),
            "{} is a core class",
            row.class
        );
        KeepOutClass::new(row.class).unwrap();
        Clearance::new(row.clearance, 0.0).unwrap();
        for k in row.reserved_by.iter().chain(row.must_clear) {
            assert!(kind_of(k).is_some(), "{}: no kind {k}", row.class);
        }
    }
    classes::class(seoul_core::keepouts::RIG_CLEARANCE).unwrap();
    assert!(classes::class("no-such-class").is_err());
}

#[test]
fn the_row_names_fill_their_patterns() {
    assert_eq!(
        rows::numbered(rows::source::RISER, 1),
        "house.production.service_riser.001"
    );
    assert_eq!(rows::reveal_id(2), "house.stage.platform_reveal.02");
    assert_eq!(rows::compound_model(3), "Compound03");
    assert_eq!(rows::compound_placement(3), "compound.03");
    assert_eq!(rows::chunk_model(rows::model::RINGS, 1), "Rings");
    assert_eq!(rows::chunk_model(rows::model::RINGS, 2), "Rings_2");
    assert_eq!(rows::fixture_model("ring", "Head001"), "Rig/ring/Head001");
    assert_eq!(rows::target(5), "Target5");
}
