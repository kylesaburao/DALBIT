//! `seoul.stadium.joints.all`: the three towers' joint nodes (in `seoul_stadium.TOWER_NAMES` order: NEEDLE, GUST,
//! SKY GATE) and the plan frame (the datum's items, `seoul_core::sources::frames_inputs`) in; `Vec<Joint>` in
//! `GALLERIES` order out. The caller passes the towers' joint node ids (seoul-towers names them), since section crates
//! don't depend on each other.

use cache::{Fingerprint, FingerprintBuilder};
use graph::{BuildError, BuildInputs, InputId, Node, NodeId, encode};
use seoul_core::facts::joint::JointRecord;
use seoul_core::sources::{frames_from, frames_inputs};

use crate::joints::joints_all;

/// The code hash of this crate's and seoul-core's sources and the workspace's lock (made by `build.rs`).
pub const CODE_HASH: &str = env!("CODE_HASH");
/// The node's id.
pub const JOINTS_ALL: &str = "seoul.stadium.joints.all";
/// The node's build function.
pub const JOINTS_KIND: &str = "joints_all";
/// The domain of the node's parameters.
const PARAMS_DOMAIN: &str = "seoul.stadium.params";

/// The node: `joints` the towers' joint node ids in `TOWER_NAMES` order, then the plan frame's datum items.
pub fn joints_all_node(joints: [NodeId; 3]) -> Result<Node, BuildError> {
    let code = Fingerprint::from_hex(CODE_HASH).map_err(|e| BuildError::failed(e.to_string()))?;
    let id = NodeId::new(JOINTS_ALL).map_err(|e| BuildError::failed(e.to_string()))?;
    let params = FingerprintBuilder::new(PARAMS_DOMAIN).str(JOINTS_KIND).finish();
    let mut inputs: Vec<InputId> = joints.iter().cloned().map(InputId::Node).collect();
    inputs.extend(frames_inputs().map_err(|e| BuildError::failed(e.to_string()))?);
    Ok(Node::new(
        id,
        JOINTS_KIND,
        code,
        params,
        inputs,
        move |ins: &BuildInputs| {
            let records = joints
                .iter()
                .map(|j| ins.node::<JointRecord>(j))
                .collect::<Result<Vec<_>, _>>()?;
            let ctx = frames_from(ins)?;
            let out = joints_all(&ctx, &records).map_err(|e| BuildError::failed(e.to_string()))?;
            Ok(encode(&out)?)
        },
    ))
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;
    use std::sync::Arc;

    use graph::decode;
    use seoul_core::facts::joint::Joint;
    use seoul_core::facts::tower_key::TowerKey;
    use seoul_core::sources::FRAME_ITEMS;

    use super::*;
    use crate::joints::tests::{at, frame};

    #[test]
    fn the_node_reads_its_inputs_and_assigns_the_galleries() {
        let ids = [
            "seoul.towers.joint.Needle",
            "seoul.towers.joint.Gust",
            "seoul.towers.joint.SkyGate",
        ]
        .map(|id| NodeId::new(id).unwrap());
        let node = joints_all_node(ids.clone()).unwrap();
        let records = [
            at(TowerKey::Needle, "NEEDLE", 92.0),
            at(TowerKey::Gust, "GUST", 205.0),
            at(TowerKey::SkyGate, "SKY GATE", 335.0),
        ];
        let mut values: BTreeMap<InputId, Arc<[u8]>> = BTreeMap::new();
        for (id, record) in ids.iter().zip(&records) {
            values.insert(
                InputId::Node(id.clone()),
                Arc::from(encode(record).unwrap().into_bytes()),
            );
        }
        let f = frame();
        for (input, value) in frames_inputs()
            .unwrap()
            .into_iter()
            .zip([f.root.z, f.m_per_stud, f.fall_z])
        {
            values.insert(input, Arc::from(encode(&value).unwrap().into_bytes()));
        }
        let out = (node.build_fn())(&BuildInputs::new(values)).unwrap();
        let joints: Vec<Joint> = decode(out.as_bytes()).unwrap();
        let got: Vec<(&str, &str)> = joints
            .iter()
            .map(|j| (j.gallery.as_str(), j.tower_name.as_str()))
            .collect();
        assert_eq!(
            got,
            [("GalleryA", "NEEDLE"), ("GalleryB", "SKY GATE"), ("GalleryC", "GUST")]
        );
        assert_eq!(node.inputs().len(), 3 + FRAME_ITEMS.len());
    }
}
