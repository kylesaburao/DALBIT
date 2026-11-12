//! The graph without running it: ids and prefixes, duplicate and missing ids, cycles (named in order, from the
//! smallest id, self-loops included), the node fingerprint, build inputs, the codec, keep-out tile inputs and the
//! crate's code hash.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;
use std::path::PathBuf;
use std::sync::Arc;

use graph::{
    Bounds, BuildError, BuildInputs, CodecError, Fingerprint, Graph, GraphError, InputId, NodeId, SourceId,
    code_fingerprint, decode, encode, node_fingerprint, tile_inputs,
};
use support::{Counts, add_value, id, node_in, src, src_in, sum_node};

/// The crates graph's code hash must cover: itself and its path dependencies.
const CLOSURE: [&str; 3] = ["graph", "cache", "common"];

#[test]
fn ids_are_validated_and_split() {
    let node = NodeId::new("gen.roofs.deck.lobe2.run031").unwrap();
    assert_eq!(
        (node.tool(), node.section(), node.kind(), node.key()),
        ("gen", "roofs", "deck", "lobe2.run031")
    );
    assert!(node.has_prefix("gen.roofs"));
    assert!(node.has_prefix("gen.roofs.deck.lobe2.run031"));
    assert!(!node.has_prefix("gen.roof"), "prefixes match whole segments");
    for bad in [
        "gen.roofs.deck",
        "gen..deck.key",
        "gen.roofs.deck.key/1",
        "",
        "gen.roofs.deck.key.",
    ] {
        assert!(matches!(NodeId::new(bad), Err(GraphError::BadId { .. })), "{bad}");
    }
    assert!(SourceId::new("kit.Lights").is_ok());
    assert!(matches!(SourceId::new("kit"), Err(GraphError::BadId { .. })));
}

#[test]
fn duplicates_and_missing_inputs_are_errors() {
    let counts = Counts::default();
    let mut graph = Graph::new();
    graph.add_node(sum_node("v.k.a", &[], &counts)).unwrap();
    let again = graph.add_node(sum_node("v.k.a", &[], &counts));
    assert!(matches!(again, Err(GraphError::DuplicateNode(_))));
    add_value(&mut graph, "test.s", 1);
    let again = graph.add_source(src("test.s"), Fingerprint::of_bytes(b"1"), encode(&1u64).unwrap());
    assert!(matches!(again, Err(GraphError::DuplicateSource(_))));
    graph
        .add_node(sum_node("v.k.b", &[node_in("v.k.zz"), src_in("test.none")], &counts))
        .unwrap();
    let Err(GraphError::MissingInputs(missing)) = graph.validate() else {
        panic!("missing inputs pass")
    };
    assert_eq!(
        missing,
        vec![(id("v.k.b"), node_in("v.k.zz")), (id("v.k.b"), src_in("test.none"))]
    );
}

#[test]
fn a_cycle_names_every_node_in_order() {
    let counts = Counts::default();
    let mut graph = Graph::new();
    // a reads z, z reads m, m reads z: the cycle is m -> z (m reads z, z reads m), from its smallest id.
    graph.add_node(sum_node("y.k.a", &[node_in("y.k.z")], &counts)).unwrap();
    graph.add_node(sum_node("y.k.z", &[node_in("y.k.m")], &counts)).unwrap();
    graph.add_node(sum_node("y.k.m", &[node_in("y.k.z")], &counts)).unwrap();
    let Err(GraphError::Cycle(cycle)) = graph.validate() else {
        panic!("a cycle passes")
    };
    assert_eq!(cycle, vec![id("y.k.m"), id("y.k.z")]);
    let message = GraphError::Cycle(cycle).to_string();
    assert!(message.contains("y.k.m -> testgen.y.k.z -> testgen.y.k.m"), "{message}");

    let mut graph = Graph::new();
    graph.add_node(sum_node("y.k.b", &[node_in("y.k.c")], &counts)).unwrap();
    graph.add_node(sum_node("y.k.c", &[node_in("y.k.d")], &counts)).unwrap();
    graph.add_node(sum_node("y.k.d", &[node_in("y.k.b")], &counts)).unwrap();
    let Err(GraphError::Cycle(cycle)) = graph.validate() else {
        panic!("a cycle passes")
    };
    assert_eq!(cycle, vec![id("y.k.b"), id("y.k.c"), id("y.k.d")]);

    let mut graph = Graph::new();
    graph
        .add_node(sum_node("y.k.self", &[node_in("y.k.self")], &counts))
        .unwrap();
    let Err(GraphError::Cycle(cycle)) = graph.validate() else {
        panic!("a self-loop passes")
    };
    assert_eq!(cycle, vec![id("y.k.self")]);
}

#[test]
fn the_fingerprint_keys_on_kind_code_params_and_input_hashes_in_order() {
    let counts = Counts::default();
    let node = sum_node("f.k.a", &[node_in("f.k.b"), node_in("f.k.c")], &counts);
    let (one, two) = (Fingerprint::of_bytes(b"1"), Fingerprint::of_bytes(b"2"));
    let base = node_fingerprint(&node, &[one, two]);
    assert_eq!(base, node_fingerprint(&node, &[one, two]));
    assert_ne!(base, node_fingerprint(&node, &[two, one]), "input order counts");
    let other = sum_node("f.k.other", &[node_in("f.k.b"), node_in("f.k.c")], &counts);
    assert_eq!(
        base,
        node_fingerprint(&other, &[one, two]),
        "the id is not part of the key"
    );
}

#[test]
fn build_inputs_serve_declared_inputs_only() {
    let declared = node_in("i.k.a");
    let value: Arc<[u8]> = encode(&7u64).unwrap().into_bytes().into();
    let inputs = BuildInputs::new(BTreeMap::from([(declared.clone(), value)]));
    assert_eq!(inputs.node::<u64>(&id("i.k.a")).unwrap(), 7);
    assert_eq!(inputs.get::<u64>(&declared).unwrap(), 7);
    let other = node_in("i.k.b");
    assert_eq!(inputs.bytes(&other), Err(BuildError::Undeclared(other)));
    assert!(matches!(inputs.get::<String>(&declared), Err(BuildError::Input { .. })));
}

#[test]
fn the_codec_round_trips_and_uses_every_byte() {
    let value = (String::from("x"), vec![1.5f64, -0.0], BTreeMap::from([(2u32, true)]));
    let output = encode(&value).unwrap();
    assert_eq!(encode(&value).unwrap(), output, "deterministic");
    assert_eq!(
        decode::<(String, Vec<f64>, BTreeMap<u32, bool>)>(output.as_bytes()).unwrap(),
        value
    );
    let mut longer = output.into_bytes();
    longer.push(0);
    let decoded = decode::<(String, Vec<f64>, BTreeMap<u32, bool>)>(&longer);
    assert_eq!(decoded, Err(CodecError::TrailingBytes(1)));
}

/// A test box.
struct Box3([f64; 3], [f64; 3]);

impl Bounds for Box3 {
    fn lower(&self) -> [f64; 3] {
        self.0
    }
    fn upper(&self) -> [f64; 3] {
        self.1
    }
}

#[test]
fn tile_inputs_are_the_touching_producers_sorted() {
    let tile = Box3([0.0, 0.0, 0.0], [10.0, 10.0, 10.0]);
    let producers = vec![
        (id("t.k.z"), Box3([5.0, 5.0, 5.0], [6.0, 6.0, 6.0])),
        (id("t.k.face"), Box3([10.0, 0.0, 0.0], [12.0, 1.0, 1.0])),
        (id("t.k.apart"), Box3([10.5, 0.0, 0.0], [12.0, 1.0, 1.0])),
        (id("t.k.below"), Box3([0.0, 0.0, -3.0], [1.0, 1.0, -0.1])),
        (id("t.k.a"), Box3([-5.0, -5.0, -5.0], [0.0, 0.0, 0.0])),
        (id("t.k.z"), Box3([1.0, 1.0, 1.0], [2.0, 2.0, 2.0])),
        (id("t.k.nan"), Box3([f64::NAN, 50.0, 50.0], [f64::NAN, 60.0, 60.0])),
    ];
    let expected = vec![id("t.k.a"), id("t.k.face"), id("t.k.z")];
    assert_eq!(tile_inputs(&producers, &tile), expected);
    let mut reversed = producers;
    reversed.reverse();
    assert_eq!(
        tile_inputs(&reversed, &tile),
        expected,
        "independent of the producers' order"
    );
    let nan_everywhere = vec![(id("t.k.nan"), Box3([f64::NAN; 3], [f64::NAN; 3]))];
    assert_eq!(
        tile_inputs(&nan_everywhere, &tile),
        vec![id("t.k.nan")],
        "NaN never proves boxes apart"
    );
}

#[test]
fn the_code_hash_covers_the_dependency_closure_and_the_lock() {
    let manifest = PathBuf::from(std::env::var(cache::MANIFEST_DIR_VAR).unwrap());
    let dirs = cache::code_dirs_of(&manifest).unwrap();
    let workspace = manifest.parent().unwrap().canonicalize().unwrap();
    for krate in CLOSURE {
        assert!(
            dirs.contains(&workspace.join(krate).join(cache::SRC_DIR)),
            "{krate} is in {dirs:?}"
        );
    }
    let lock = manifest.join(cache::WORKSPACE_LOCK);
    let expected = cache::code_hash_with_files(&dirs, &[(cache::CARGO_LOCK, &lock)]).unwrap();
    assert_eq!(code_fingerprint().unwrap(), expected);
    assert_ne!(
        expected,
        cache::code_hash(&dirs).unwrap(),
        "the workspace's Cargo.lock is in it"
    );
    let _ = InputId::from(src("test.s"));
}
