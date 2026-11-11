//! Shared by the integration tests: the repo, its loaded context, and the towers' nodes run through their own build
//! functions in input order (the executor's job without its pool, so a test needs no machine lock).
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use graph::{BuildInputs, Graph, InputId, NodeId, Output, decode};
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::joint::JointRecord;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towers::context::TowerContext;
use seoul_towers::nodes::{add_sources, form_id, joint_id, nodes};
use seoul_towers::towers::ALL;

/// The repo's root.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Each tower's placed form and joint record, built through the nodes.
pub struct Built {
    /// By tower.
    pub forms: BTreeMap<TowerKey, PlacedForm>,
    /// By tower.
    pub joints: BTreeMap<TowerKey, JointRecord>,
    /// The context read.
    pub cx: TowerContext,
}

/// Loads the repo's context and runs every towers node (forms before joints, as `nodes()` lists them).
pub fn build() -> Built {
    let cx = TowerContext::load(&repo()).unwrap();
    let mut graph = Graph::new();
    add_sources(&mut graph, &cx).unwrap();
    let mut outputs: BTreeMap<NodeId, Output> = BTreeMap::new();
    for node in nodes().unwrap() {
        let mut values: BTreeMap<InputId, Arc<[u8]>> = BTreeMap::new();
        for input in node.inputs() {
            let bytes = match input {
                InputId::Source(s) => graph.source(s).expect("a declared source").value.as_bytes().to_vec(),
                InputId::Node(n) => outputs.get(n).expect("an earlier node").as_bytes().to_vec(),
            };
            values.insert(input.clone(), Arc::from(bytes));
        }
        let out = (node.build_fn())(&BuildInputs::new(values)).unwrap_or_else(|e| panic!("{:?}: {e}", node.id()));
        outputs.insert(node.id().clone(), out);
        graph.add_node(node).unwrap();
    }
    graph.validate().unwrap();
    let mut forms = BTreeMap::new();
    let mut joints = BTreeMap::new();
    for key in ALL {
        forms.insert(key, decode(outputs[&form_id(key).unwrap()].as_bytes()).unwrap());
        joints.insert(key, decode(outputs[&joint_id(key).unwrap()].as_bytes()).unwrap());
    }
    Built { forms, joints, cx }
}
