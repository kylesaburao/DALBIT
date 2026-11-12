//! The Roof's skeleton: every layer registers on sample plans with ids that parse as graph node ids, each layer's graph
//! validates once the earlier layers' outputs stand in as sources, every kind of the table is registered, each build
//! is a typed `Unported` until its package fills it, and the outputs and names hold their invariants.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;

use graph::{BuildError, BuildInputs, Fingerprint, Graph, InputId, NodeId, SourceId};
use keepout::{Clearance, KeepOutClass};
use seoul_core::ElementId;
use seoul_core::ElementRows;
use seoul_core::consts::kit_refs::named_entries;
use seoul_core::facts::PeerSection;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::sources::{archive_object, kit_path};
use seoul_roof::deck::run::RunSpec;
use seoul_roof::names::KEEP_OUT;
use seoul_roof::names::ids;
use seoul_roof::names::kinds::{
    ARRIVAL, BAND, CROSS, CROSSINGS, DECK_COVER, DECK_RUN, END_FRAMES, ENVELOPES, FACTS, KEEPOFF, KINDS, LINES, Layer,
    MOUTH, NODES, PEERS, RIB, RIBFRAMES, SEAT, SHELL, SKIN_CAP, SKIN_CROWN, SKIN_DOMAIN, SKIN_HIGH, SKIN_LOW, SLOT, SPINE,
    SPINE_CROWN, SPINE_CURVE, SPINE_LIGHTS, TOWER, TOWER_EDGE, TRUSSES, kind_of,
};
use seoul_roof::names::rows::family::{FIRST, SECOND};
use seoul_roof::register::*;
use seoul_roof::ribs::RibKey;
use seoul_roof::ribs::cross::CrossSpec;
use seoul_roof::ribs::frames::RibFrameSpec;
use seoul_roof::ribs::nodes::NodesSpec;
use seoul_roof::ribs::parts::RibSpec;
use seoul_roof::skin::lay::BaySpec;
use seoul_roof::{ElementOut, NodeCtx};

const LOBES: [u32; 3] = [0, 1, 2];
/// The kinds whose packages have filled their builds.
const PORTED: [&str; 31] = [
    PEERS,
    TRUSSES,
    BAND,
    TOWER,
    SLOT,
    KEEPOFF,
    SEAT,
    SHELL,
    SPINE_CURVE,
    SPINE,
    SPINE_CROWN,
    END_FRAMES,
    MOUTH,
    ARRIVAL,
    TOWER_EDGE,
    SPINE_LIGHTS,
    FACTS,
    ENVELOPES,
    LINES,
    RIBFRAMES,
    CROSSINGS,
    NODES,
    RIB,
    CROSS,
    SKIN_DOMAIN,
    SKIN_LOW,
    SKIN_HIGH,
    SKIN_CAP,
    SKIN_CROWN,
    DECK_COVER,
    DECK_RUN,
];

fn towers() -> Vec<TowerKey> {
    TowerKey::ALL.to_vec()
}

fn consts() -> Vec<SourceId> {
    named_entries().iter().map(|p| kit_path(p).unwrap()).collect()
}

fn rib(lobe: u32, family: u32, index: u32) -> RibKey {
    RibKey { lobe, family, index }
}

fn plans() -> (InterfacePlan, PrimaryPlan, EnvelopesPlan, FillPlan) {
    let t = towers();
    let interface = InterfacePlan {
        pages: [PeerSection::Stadium, PeerSection::Towers, PeerSection::Production]
            .into_iter()
            .map(|s| (s, ids::page_source(s).unwrap()))
            .collect(),
    };
    let primary = PrimaryPlan {
        towers: t.clone(),
        mouths: vec![[t[0], t[1]], [t[1], t[2]]],
        arrival: [t[2], t[0]],
        chords: vec![archive_object("rigging.radial_truss_chord.001").unwrap()],
        consts: consts(),
    };
    let mut fill = FillPlan {
        towers: t.clone(),
        lobes: LOBES.to_vec(),
        consts: consts(),
        ..FillPlan::default()
    };
    for k in LOBES {
        fill.ribframes.push(RibFrameSpec {
            rib: rib(k, FIRST, 0),
            tiles: vec![],
            first: vec![],
        });
        fill.ribframes.push(RibFrameSpec {
            rib: rib(k, SECOND, 1),
            tiles: vec![],
            first: vec![0],
        });
        fill.nodes.push(NodesSpec {
            lobe: k,
            first: 0,
            second: vec![1],
            tiles: vec![],
        });
        fill.ribs.push(RibSpec {
            rib: rib(k, FIRST, 0),
            tiles: vec![],
            touching: vec![],
            landed: vec![],
        });
        fill.ribs.push(RibSpec {
            rib: rib(k, SECOND, 1),
            tiles: vec![],
            touching: vec![],
            landed: vec![0],
        });
        fill.cross.push(CrossSpec {
            lobe: k,
            ribs: vec![rib(k, FIRST, 0), rib(k, SECOND, 1)],
            nodes: vec![0],
            tiles: vec![],
        });
        for bay in 0..2 {
            fill.skin_low.push(BaySpec {
                lobe: k,
                bay,
                towers: t.clone(),
                tiles: vec![],
                low: vec![],
            });
            fill.skin_high.push(BaySpec {
                lobe: k,
                bay,
                towers: t.clone(),
                tiles: vec![],
                low: vec![0, 1],
            });
            fill.deck_runs.push(RunSpec {
                lobe: k,
                pass: 1,
                bay,
                tiles: vec![],
            });
        }
    }
    (interface, primary, EnvelopesPlan { towers: t }, fill)
}

fn check_plan(elements: &[NodeId]) -> CheckPlan {
    CheckPlan {
        contacts: vec![(1, elements[0].clone(), elements[1].clone())],
        element_checks: vec![ElementCheck {
            check: "deck-cover".to_owned(),
            element: elements[1].clone(),
            reads: vec![elements[0].clone()],
        }],
        main_checks: vec![MainCheck {
            check: "height-probes".to_owned(),
            reads: elements.to_vec(),
        }],
        forks: elements.to_vec(),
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

/// Every layer's graph, in run order.
fn layers() -> Vec<(Layer, Graph)> {
    let ctx = NodeCtx::new().unwrap();
    let (interface, primary, envelopes, fill) = plans();
    let mut out = Vec::new();
    let mut g = Graph::new();
    register_interface(&mut g, &ctx, &interface).unwrap();
    out.push((Layer::Interface, g));
    let mut g = Graph::new();
    register_primary(&mut g, &ctx, &primary).unwrap();
    out.push((Layer::Primary, g));
    let mut g = Graph::new();
    register_envelopes(&mut g, &ctx, &envelopes).unwrap();
    out.push((Layer::Envelopes, g));
    let mut g = Graph::new();
    register_fill(&mut g, &ctx, &fill).unwrap();
    out.push((Layer::Fill, g));
    let elements: Vec<NodeId> = out[3].1.nodes().map(|n| n.id().clone()).take(2).collect();
    let mut g = Graph::new();
    register_check(&mut g, &ctx, &check_plan(&elements)).unwrap();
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
    let shell = ids::roof("shell", "main").unwrap();
    assert!(ids::link(Layer::Interface, &shell).is_err());
    assert!(matches!(ids::link(Layer::Fill, &shell).unwrap(), InputId::Source(_)));
    assert!(matches!(ids::link(Layer::Primary, &shell).unwrap(), InputId::Node(_)));
    let shoes = ids::shoes().unwrap();
    assert!(ids::link(Layer::Primary, &shoes).is_err());
    assert!(matches!(
        ids::link(Layer::Envelopes, &shoes).unwrap(),
        InputId::Source(_)
    ));
}

#[test]
fn an_element_out_round_trips() {
    let id = ElementId::of(ids::SECTION, "rib", &ids::rib_key(1, FIRST, 7)).unwrap();
    let raw = geom::Solid::Ball(geom::solid::Ball::new(geom::Vec3::ZERO, 1.0).unwrap());
    let class = seoul_roof::names::keepout::class(seoul_roof::names::keepout::LATTICE).unwrap();
    let keep = keepout::KeepOut::inflated(
        id.node_id().clone(),
        class,
        &raw,
        Clearance::new("CONTACT", 0.0).unwrap(),
    )
    .unwrap();
    let out = ElementOut {
        rows: ElementRows::new(id),
        keep_outs: vec![keep],
        facts: vec![1.5_f64, 2.5],
        layout: (),
    };
    let bytes = graph::encode(&out).unwrap();
    let back: ElementOut<Vec<f64>> = graph::decode(bytes.as_bytes()).unwrap();
    assert_eq!(back, out);
}

#[test]
fn the_keep_out_table_has_one_row_per_class() {
    let mut classes = BTreeSet::new();
    for row in &KEEP_OUT {
        assert!(classes.insert(row.class), "class {} twice", row.class);
        KeepOutClass::new(row.class).unwrap();
        Clearance::new(row.clearance, 0.0).unwrap();
        for k in row.reserved_by.iter().chain(row.must_clear) {
            assert!(kind_of(k).is_some(), "{}: no kind {k}", row.class);
        }
    }
    let mut kinds = BTreeSet::new();
    assert!(KINDS.iter().all(|k| kinds.insert(k.name)), "a kind twice");
}
