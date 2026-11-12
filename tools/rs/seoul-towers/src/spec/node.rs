//! `seoul.towers.stone_spec.<Tower>` ([`stone_spec_node`]): inputs, in order: the tower's form node, the rig's list
//! node (`seoul.production.rig_envelopes.all`, Production's, named by the design's section 5 pattern: this crate
//! depends on no other section crate) and the tower's values source ([`values_source`]). Output: [`TowerStoneSpec`].
//!
//! The values source (`seoul.towers.stone_spec_values.<Tower>`) is the towers' own derived source, like `LOBBY_TOP`'s:
//! its value is [`SpecValues::from_kit`]'s and its fingerprint covers exactly the Kit paths that reads
//! ([`crate::spec::values::fingerprint`]).

use graph::{BuildInputs, InputId, Node, NodeId, SourceId, encode};
use seoul_core::ElementId;
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::rig::RigEnvelope;
use seoul_core::facts::stone::TowerStoneSpec;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::Result;
use crate::nodes::{code, form_id, params};
use crate::spec::stone_spec_with;
use crate::spec::values::SpecValues;

/// The towers' section segment.
pub const TOWERS: &str = "towers";
/// The stone spec node's build function and kind segment (`seoul.towers.stone_spec.<Tower>`).
pub const STONE_SPEC_KIND: &str = "stone_spec";
/// A tower's values source prefix (`seoul.towers.stone_spec_values.<Tower>`).
pub const VALUES_PREFIX: &str = "seoul.towers.stone_spec_values";
/// Production's section segment.
pub const PRODUCTION: &str = "production";
/// Production's rig list's kind (`seoul.production.rig_envelopes.all`).
pub const RIG_ENVELOPES: &str = "rig_envelopes";
/// A list node's key.
pub const ALL: &str = "all";

/// `seoul.towers.stone_spec.<Tower>`, the design's section 5 pattern the Roof reads.
pub fn stone_spec_id(key: TowerKey) -> Result<NodeId> {
    Ok(ElementId::of(TOWERS, STONE_SPEC_KIND, key.key())?.node_id().clone())
}

/// `seoul.towers.stone_spec_values.<Tower>`.
pub fn values_source(key: TowerKey) -> Result<SourceId> {
    Ok(SourceId::new(format!("{VALUES_PREFIX}.{}", key.key()))?)
}

/// `seoul.production.rig_envelopes.all`.
pub fn rig_envelopes_id() -> Result<NodeId> {
    Ok(ElementId::of(PRODUCTION, RIG_ENVELOPES, ALL)?.node_id().clone())
}

/// `seoul.towers.stone_spec.<Tower>` (module doc).
pub fn stone_spec_node(key: TowerKey) -> Result<Node> {
    let form = form_id(key)?;
    let rig = rig_envelopes_id()?;
    let source = values_source(key)?;
    let inputs = vec![
        InputId::Node(form.clone()),
        InputId::Node(rig.clone()),
        InputId::Source(source.clone()),
    ];
    Ok(Node::new(
        stone_spec_id(key)?,
        STONE_SPEC_KIND,
        code()?,
        params(STONE_SPEC_KIND, key),
        inputs,
        move |ins: &BuildInputs| {
            let placed: PlacedForm = ins.node(&form)?;
            let envelopes: Vec<RigEnvelope> = ins.node(&rig)?;
            let v: SpecValues = ins.source(&source)?;
            let spec: TowerStoneSpec = stone_spec_with(key, &placed, &envelopes, &v)?;
            Ok(encode(&spec)?)
        },
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_ids_are_the_design_patterns() {
        // The design's section 5 node ids, as seoul-roof's `names::ids` spells them.
        assert_eq!(
            stone_spec_id(TowerKey::SkyGate).unwrap().as_str(),
            "seoul.towers.stone_spec.SkyGate"
        );
        assert_eq!(
            rig_envelopes_id().unwrap().as_str(),
            "seoul.production.rig_envelopes.all"
        );
    }
}
