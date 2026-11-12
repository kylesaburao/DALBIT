//! The spines' node builds through the graph's codec: each tower's `roof.spine_curve.<T>` and `roof.spine.<T>` and the
//! crown run on inputs encoded as their producers write them (the shell's and seat's `ElementOut`, the keep-offs'
//! `ElementOut<()>` with the Python's members as `fixture` keep-outs, and the Kit values under their source ids), and
//! their outputs decode as the spines' facts.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod spines;

use std::collections::BTreeMap;
use std::sync::Arc;

use graph::{BuildInputs, InputId, NodeId, encode};
use keepout::KeepOut;
use seoul_core::consts::kit_refs::{COPLANAR_SET_PATH, JOINT_TOL_PATH};
use seoul_core::facts::SpineCurve;
use seoul_core::sources::kit_path;
use seoul_core::tolerance::COPLANAR_TOL_PATH;
use seoul_core::{ElementId, ElementRows};
use seoul_roof::NodeCtx;
use seoul_roof::element::ElementOut;
use seoul_roof::names::ids;
use seoul_roof::names::kinds::{KEEPOFF, SEAT, SPINE_CURVE};
use seoul_roof::primaries::{shell_id, tower_kind_id};
use seoul_roof::spines::consts::{RULE_PATHS, SpineRules};
use seoul_roof::spines::crown::CrownFacts;
use seoul_roof::spines::spine::SpineFacts;
use seoul_roof::spines::{spine_crown_node, spine_curve_node, spine_node};
use serde::Serialize;

use spines::{arr, dump, fixture_keep_outs, member, repo, rules, shell};

fn element<F: Serialize>(id: &NodeId, facts: F, keep_outs: Vec<KeepOut>) -> Arc<[u8]> {
    let out = ElementOut {
        rows: ElementRows::new(ElementId::new(id.as_str()).unwrap()),
        keep_outs,
        facts,
        layout: (),
    };
    encode(&out).unwrap().into_bytes().into()
}

#[test]
fn the_spine_nodes_build_from_encoded_inputs() {
    let Some(d) = dump() else { return };
    let sh = shell(&d);
    let rules = rules(&repo());
    let ctx = NodeCtx::new().unwrap();
    let consts = SpineRules::sources().unwrap();
    let mut values: BTreeMap<InputId, Arc<[u8]>> = BTreeMap::new();
    for (path, v) in RULE_PATHS
        .iter()
        .zip([rules.joint_tol, rules.coplanar_tol, rules.coplanar_set])
    {
        values.insert(
            InputId::Source(kit_path(path).unwrap()),
            encode(&v).unwrap().into_bytes().into(),
        );
    }
    assert_eq!(
        consts,
        [&JOINT_TOL_PATH[..], &COPLANAR_TOL_PATH, &COPLANAR_SET_PATH].map(|p| kit_path(p).unwrap())
    );
    values.insert(
        InputId::Node(shell_id().unwrap()),
        element(&shell_id().unwrap(), sh.clone(), Vec::new()),
    );
    let towers: Vec<_> = sh.seats.iter().map(|s| s.key).collect();
    for (i, seat) in sh.seats.iter().enumerate() {
        let t = seat.key;
        let seat_id = tower_kind_id(SEAT, t).unwrap();
        values.insert(
            InputId::Node(seat_id.clone()),
            element(&seat_id, seat.clone(), Vec::new()),
        );
        let keepoff = tower_kind_id(KEEPOFF, t).unwrap();
        let members: Vec<_> = arr(&d["seats"][i]["tower_members"]).iter().map(member).collect();
        let keep = fixture_keep_outs(&keepoff, &members);
        values.insert(InputId::Node(keepoff.clone()), element(&keepoff, (), keep));
        let inputs = BuildInputs::new(values.clone());
        let node = spine_curve_node(&ctx, t).unwrap();
        let out = (node.build_fn())(&inputs).unwrap();
        let curve: ElementOut<SpineCurve> = graph::decode(out.as_bytes()).unwrap();
        assert_eq!(curve.facts.tower, t);
        let curve_id = tower_kind_id(SPINE_CURVE, t).unwrap();
        values.insert(InputId::Node(curve_id), out.into_bytes().into());
        let node = spine_node(&ctx, t, &consts).unwrap();
        let out = (node.build_fn())(&BuildInputs::new(values.clone())).unwrap();
        let spine: ElementOut<SpineFacts> = graph::decode(out.as_bytes()).unwrap();
        assert_eq!(spine.keep_outs.len(), spine.rows.parts.len());
        assert_eq!(spine.rows.id.as_str(), ids::roof("spine", t.key()).unwrap().as_str());
    }
    let node = spine_crown_node(&ctx, &towers, &consts).unwrap();
    let out = (node.build_fn())(&BuildInputs::new(values)).unwrap();
    let crown: ElementOut<CrownFacts> = graph::decode(out.as_bytes()).unwrap();
    assert_eq!(crown.keep_outs.len(), 1);
}
