//! The interface parity test's inputs: the repo's context and the towers' nodes (`seoul-towers`: each placed form,
//! joint record and stone spec) run through their own build functions in input order, as `seoul-towers`' own tests run
//! them (no executor, so no machine lock). Production's rig list node, which the stone specs read, stands in from this
//! crate's dump of towerfix2's Python `seoul_production.rig_envelopes(ctx)` ([`RIG_FIXTURE`], the lowered portal), which
//! the run's own rig, read from Production's committed page (`run::band::page_rig`), equals (`tests/rig_page.rs`).
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use cache::FingerprintBuilder;
use geom::Vec3;
use graph::{BuildInputs, Graph, InputId, Node, NodeId, Output, decode, encode};
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::joint::JointRecord;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::stone::TowerStoneSpec;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towers::context::TowerContext;
use seoul_towers::nodes::{add_sources, form_id, joint_id, nodes};
use seoul_towers::spec::node::{rig_envelopes_id, stone_spec_id};
use seoul_towers::towers::ALL;
use serde_json::Value;

/// The environment variable naming a rig dump to read instead of [`RIG_FIXTURE`].
pub const RIG_ENV: &str = "SEOUL_ORACLE_RIG_ENVELOPES";
/// The dump of towerfix2's `seoul_production.rig_envelopes(ctx)`, the lowered portal.
pub const RIG_FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/rig_envelopes.json");
/// The stand-in rig node's domain.
const RIG_STAND_IN: &str = "seoul-facades.tests.rig_envelopes";

/// A float written as its repr string.
fn repr(v: &Value) -> f64 {
    v.as_str()
        .expect("a float as its repr string")
        .parse()
        .expect("a float")
}

fn vec3(v: &Value) -> Vec3 {
    Vec3::new(repr(&v[0]), repr(&v[1]), repr(&v[2]))
}

fn role(name: &str) -> RigRole {
    [
        RigRole::Footing,
        RigRole::Column,
        RigRole::ColumnFoot,
        RigRole::CollectingBeam,
    ]
    .into_iter()
    .find(|r| r.name() == name)
    .unwrap_or_else(|| panic!("a rig role {name}"))
}

/// The rig's envelopes as the Python dumped them, in its order ([`RIG_ENV`]'s dump, else [`RIG_FIXTURE`]).
pub fn rig() -> Vec<RigEnvelope> {
    let path = std::env::var(RIG_ENV).unwrap_or_else(|_| RIG_FIXTURE.to_owned());
    let dump: Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    dump["rig_envelopes"]
        .as_array()
        .unwrap()
        .iter()
        .map(|e| RigEnvelope {
            id: e["Id"].as_str().unwrap().to_owned(),
            role: role(e["Role"].as_str().unwrap()),
            c: vec3(&e["C"]),
            s: vec3(&e["S"]),
            yaw: repr(&e["Yaw"]),
            exposed: e
                .get("Exposed")
                .map(|t| TowerKey::from_key(t.as_str().unwrap()).unwrap()),
        })
        .collect()
}

/// The stand-in for `seoul.production.rig_envelopes.all`: no inputs, [`rig`] as its output.
fn rig_node() -> Node {
    let fp = FingerprintBuilder::new(RIG_STAND_IN).finish();
    let out = encode(&rig()).unwrap();
    Node::new(
        rig_envelopes_id().unwrap(),
        "rig_envelopes",
        fp,
        fp,
        Vec::new(),
        move |_| Ok(out.clone()),
    )
}

/// The repo's root.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Each tower's placed form, joint record and stone spec, built through the nodes, and the context read.
pub struct Built {
    /// By tower.
    pub forms: BTreeMap<TowerKey, PlacedForm>,
    /// By tower.
    pub joints: BTreeMap<TowerKey, JointRecord>,
    /// By tower.
    pub specs: BTreeMap<TowerKey, TowerStoneSpec>,
    /// The context read.
    pub cx: TowerContext,
}

/// Loads the repo's context and runs the rig's stand-in, then every towers node in `nodes()`' order.
pub fn build() -> Built {
    let cx = TowerContext::load(&repo()).unwrap();
    let mut graph = Graph::new();
    add_sources(&mut graph, &cx).unwrap();
    let mut outputs: BTreeMap<NodeId, Output> = BTreeMap::new();
    for node in std::iter::once(rig_node()).chain(nodes().unwrap()) {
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
    let mut specs = BTreeMap::new();
    for key in ALL {
        specs.insert(key, decode(outputs[&stone_spec_id(key).unwrap()].as_bytes()).unwrap());
        forms.insert(key, decode(outputs[&form_id(key).unwrap()].as_bytes()).unwrap());
        joints.insert(key, decode(outputs[&joint_id(key).unwrap()].as_bytes()).unwrap());
    }
    Built {
        forms,
        joints,
        specs,
        cx,
    }
}
