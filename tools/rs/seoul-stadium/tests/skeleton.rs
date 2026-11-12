//! The Stadium's skeleton: every layer registers on sample plans with ids that parse as graph node ids, each layer's
//! graph validates once the earlier layers' outputs and the other sections' same-layer nodes stand in, every kind of
//! the table is registered, each build is a typed `Unported`, and the names hold their invariants.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;

use graph::{BuildError, BuildInputs, Fingerprint, Graph, InputId, Node, NodeId, SourceId};
use keepout::{Clearance, KeepOutClass};
use seoul_core::ElementId;
use seoul_core::facts::PeerSection;
use seoul_core::facts::tower_key::TowerKey;
use seoul_stadium::NodeCtx;
use seoul_stadium::names::ids::{self, CCW, CW, INLAYS};
use seoul_stadium::names::keepout as classes;
use seoul_stadium::names::kinds::{JOINTS, KINDS, Layer, kind_of};
use seoul_stadium::names::{KEEP_OUT, doors};
use seoul_stadium::nodes::JOINTS_KIND;
use seoul_stadium::register::*;

/// A section the Stadium reads no node of.
const UNREAD_SECTION: &str = "streets";

fn src(text: &str) -> SourceId {
    SourceId::new(text).unwrap()
}

fn mouths() -> Vec<(String, [TowerKey; 2])> {
    let [a, b, c] = TowerKey::ALL;
    [[a, b], [b, c]]
        .into_iter()
        .map(|p| (ids::mouth_key(p[0], p[1]), p))
        .collect()
}

fn keyed<K: Clone>(keys: &[K]) -> Vec<Keyed<K>> {
    keys.iter()
        .map(|k| Keyed {
            key: k.clone(),
            tiles: vec![],
        })
        .collect()
}

fn part(n: u32, mouth: &str) -> MouthPart {
    MouthPart {
        n,
        mouth: mouth.to_owned(),
        tiles: vec![],
    }
}

fn consts() -> Vec<SourceId> {
    vec![seoul_core::sources::kit_path(&seoul_core::consts::kit_refs::COPLANAR_SET_PATH).unwrap()]
}

fn tables(m: &[(String, [TowerKey; 2])]) -> TablesPlan {
    let mut plan = TablesPlan {
        consts: consts(),
        ..TablesPlan::default()
    };
    for (n, (mouth, towers)) in (1..).zip(m) {
        plan.mouths.push(MouthSpec {
            mouth: mouth.clone(),
            towers: *towers,
            ends: vec![seoul_stadium::forks::knuckle::id(n).unwrap()],
            branch_tiles: vec![],
            tie_tiles: vec![],
        });
        plan.feet.push(part(n, mouth));
        plan.shoes.push(part(n, mouth));
        plan.nodes.push(part(n, mouth));
    }
    plan
}

fn fill(m: &[(String, [TowerKey; 2])]) -> FillPlan {
    let inlays: Vec<String> = INLAYS.iter().map(|s| (*s).to_owned()).collect();
    FillPlan {
        drum_bays: keyed(&[0, 1]),
        end_screens: keyed(&[1]),
        columns: keyed(&["001".to_owned()]),
        wall_bases: keyed(&[0]),
        wall_base_cores: keyed(&[1]),
        floor_audience: keyed(&[1]),
        floor_rings: keyed(&[0]),
        inlays: keyed(&inlays),
        entrances: keyed(&doors::DOORED.map(str::to_owned)),
        dj_sets: vec![1, 2],
        louvres: keyed(&[0]),
        bands: keyed(&[0]),
        panes: keyed(&[0]),
        innerwalls: keyed(&[1]),
        inner_piers: vec![1],
        glass: vec![GlassSpec {
            mouth: m[0].0.clone(),
            cell: 1,
            tiles: vec![],
        }],
        consts: consts(),
        ..FillPlan::default()
    }
}

/// Adds a stand-in node for every other section's node a node reads in its own layer, and a source for every source
/// it reads (an earlier layer's output or a source item), then validates.
fn validate_with_stand_ins(g: &mut Graph) {
    let inputs: Vec<InputId> = g.nodes().flat_map(|n| n.inputs().iter().cloned()).collect();
    let code = Fingerprint::of_bytes(b"stand-in");
    for input in inputs {
        match input {
            InputId::Source(s) if g.source(&s).is_none() => {
                let fp = Fingerprint::of_bytes(s.as_str().as_bytes());
                g.add_source(s, fp, graph::encode(&()).unwrap()).unwrap();
            }
            InputId::Node(id) if g.node(&id).is_none() => {
                assert_ne!(id.section(), ids::SECTION, "{id}: a Stadium node the layer lacks");
                let node = Node::new(id, "stand_in", code, code, vec![], |_| Ok(graph::encode(&())?));
                g.add_node(node).unwrap();
            }
            _ => {}
        }
    }
    g.validate().unwrap();
}

/// Every layer's graph, in run order.
fn layers() -> Vec<(Layer, Graph)> {
    let ctx = NodeCtx::new().unwrap();
    let m = mouths();
    let mut out = Vec::new();
    let mut g = Graph::new();
    let interface = InterfacePlan {
        pages: vec![
            src("page.Below"),
            seoul_core::sources::page_source(PeerSection::Towers).unwrap(),
        ],
        consts: consts(),
    };
    register_interface(&mut g, &ctx, &interface).unwrap();
    out.push((Layer::Interface, g));
    let primary = PrimaryPlan {
        towers: TowerKey::ALL.to_vec(),
        mouths: m.iter().map(|(k, _)| k.clone()).collect(),
        facets: vec![0, 1],
        piers: vec![1],
        joint_beams: vec![1],
        arch_facets: vec![60],
        saddles: vec![1],
        well_heads: vec![1],
        riser_trims: vec![1],
        consts: consts(),
    };
    let mut g = Graph::new();
    register_primary(&mut g, &ctx, &primary).unwrap();
    out.push((Layer::Primary, g));
    let mut g = Graph::new();
    register_tables(&mut g, &ctx, &tables(&m)).unwrap();
    out.push((Layer::Tables, g));
    let mut g = Graph::new();
    register_fill(&mut g, &ctx, &fill(&m)).unwrap();
    out.push((Layer::Fill, g));
    let fork_lines = [CCW, CW]
        .map(|side| seoul_stadium::forks::strips::id(&m[0].0, side).unwrap())
        .to_vec();
    let show = ShowPlan {
        wall_lines: vec![WallLineSpec {
            role: seoul_core::consts::show_runs::BASE_GROOVE_ROLE.to_owned(),
            n: 1,
            strips: vec![seoul_stadium::drum::base::id(0).unwrap()],
        }],
        fork_lines,
        consts: consts(),
    };
    let mut g = Graph::new();
    register_show(&mut g, &ctx, &show).unwrap();
    out.push((Layer::Show, g));
    let elements: Vec<NodeId> = out[3].1.nodes().map(|n| n.id().clone()).take(2).collect();
    let check = CheckPlan {
        element_checks: vec![ElementCheck {
            check: "floor_coplanar".to_owned(),
            element: elements[0].clone(),
            reads: vec![elements[1].clone()],
        }],
        main_checks: vec![MainCheck {
            check: "global_coplanar".to_owned(),
            reads: elements.clone(),
        }],
    };
    let mut g = Graph::new();
    register_check(&mut g, &ctx, &check).unwrap();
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
            let built = if kind.name == JOINTS { JOINTS_KIND } else { kind.name };
            assert_eq!(n.kind(), built, "{id}");
            kinds.insert(kind.name);
            count += 1;
        }
        validate_with_stand_ins(&mut g);
    }
    println!("skeleton: {count} nodes over {} kinds", kinds.len());
    assert_eq!(kinds.len(), KINDS.len(), "every kind registered");
}

#[test]
fn every_id_pattern_is_registered_once() {
    let mut seen = BTreeSet::new();
    for (_, g) in layers() {
        for n in g.nodes() {
            assert!(seen.insert(n.id().clone()), "{} twice", n.id());
        }
    }
}

#[test]
fn a_build_is_a_typed_unported() {
    for (_, g) in layers() {
        for n in g.nodes().filter(|n| n.kind() != JOINTS_KIND) {
            let err = (n.build_fn())(&BuildInputs::default()).unwrap_err();
            let BuildError::Failed(text) = err else {
                panic!("{}: {err:?}", n.id())
            };
            assert!(text.contains("unported") && text.contains(n.kind()), "{text}");
        }
    }
}

#[test]
fn a_later_layer_is_refused() {
    let spans = seoul_stadium::plan::spans::id().unwrap();
    let stage = seoul_stadium::stage::id().unwrap();
    assert!(ids::link(Layer::Interface, &stage).is_err());
    assert!(matches!(ids::link(Layer::Fill, &stage).unwrap(), InputId::Source(_)));
    assert!(matches!(ids::link(Layer::Primary, &stage).unwrap(), InputId::Node(_)));
    assert!(matches!(ids::link(Layer::Primary, &spans).unwrap(), InputId::Source(_)));
    let mouth = ids::roof_mouth(&mouths()[0].0).unwrap();
    assert!(ids::link(Layer::Interface, &mouth).is_err());
    assert!(matches!(ids::link(Layer::Primary, &mouth).unwrap(), InputId::Node(_)));
    let risers = ids::risers().unwrap();
    assert!(matches!(
        ids::link(Layer::Interface, &risers).unwrap(),
        InputId::Node(_)
    ));
    let unknown = ids::of(UNREAD_SECTION, "walker", "001").unwrap();
    assert!(ids::link(Layer::Fill, &unknown).is_err());
}

#[test]
fn the_keep_out_table_has_one_row_per_class() {
    let mut seen = BTreeSet::new();
    for row in &KEEP_OUT {
        assert!(seen.insert(row.class), "class {} twice", row.class);
        KeepOutClass::new(row.class).unwrap();
        Clearance::new(row.clearance, 0.0).unwrap();
        assert!(
            seoul_core::keepouts::row(row.class).is_none(),
            "{} is a core class",
            row.class
        );
        assert_eq!(classes::class(row.class).unwrap().as_str(), row.class);
        for k in row.reserved_by.iter().chain(row.must_clear) {
            assert!(kind_of(k).is_some(), "{}: no kind {k}", row.class);
        }
    }
    assert!(classes::class(seoul_core::keepouts::FORK).is_err());
    let mut kinds = BTreeSet::new();
    assert!(KINDS.iter().all(|k| kinds.insert(k.name)), "a kind twice");
}

#[test]
fn the_door_leaves_number_four_per_doored_entrance() {
    assert_eq!(doors::DOORED.len() * doors::LEAVES_PER_ENTRANCE, 28);
    assert_eq!(doors::SIDES.len() * 2, doors::LEAVES_PER_ENTRANCE);
    assert_ne!(doors::TRACK_OUTER, doors::TRACK_INNER);
}
