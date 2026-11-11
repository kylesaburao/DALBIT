//! Node and source ids: the Roof's node ids by kind and key (`seoul.roof.<kind>.<key>`), the ids of the interface nodes
//! other sections own that Roof nodes read (by their design section 5 patterns; this crate depends on no other section
//! crate), the Roof's own source id (`page.<Section>`, [`page_source`]) and [`link`], how one node reads another
//! across the layers. The shared source ids (`archive.<id>`, `kit.<path>`, `datum.<NAME>`) are `seoul_core::sources`';
//! the `seoul_core::consts` constants are code, never sources.

use graph::{InputId, NodeId, SourceId};
use seoul_core::ElementId;
use seoul_core::element::TOOL;
use seoul_core::facts::PeerSection;
use seoul_core::facts::tower_key::TowerKey;

use crate::error::RoofError;
use crate::names::kinds::{self, Layer};

/// The Roof's section segment.
pub const SECTION: &str = "roof";
/// A singleton's key.
pub const MAIN: &str = "main";
/// A list node's key (Production's and Stadium's lists).
pub const ALL: &str = "all";
/// Starts a lobe's key segment (`l<k>`).
pub const LOBE: &str = "l";
/// Starts a rib family's key segment (`f<fam>`).
pub const FAMILY: &str = "f";
/// Starts a bay's key segment (`b<bay>`).
pub const BAY: &str = "b";
/// Starts a deck pass's key segment (`p<pass>`).
pub const PASS: &str = "p";
/// The Stadium's section segment.
pub const STADIUM: &str = "stadium";
/// The Towers' section segment.
pub const TOWERS: &str = "towers";
/// Production's section segment.
pub const PRODUCTION: &str = "production";
/// `production.rig_envelope.<id>`.
pub const RIG_ENVELOPE: &str = "rig_envelope";
/// `production.rig_envelopes.all`.
pub const RIG_ENVELOPES: &str = "rig_envelopes";
/// `towers.form.<T>`.
pub const FORM: &str = "form";
/// `towers.joint.<T>`.
pub const JOINT: &str = "joint";
/// `stadium.joints.all`.
pub const JOINTS: &str = "joints";
/// `towers.stone_spec.<T>`.
pub const STONE_SPEC: &str = "stone_spec";
/// `towers.housed.all`.
pub const HOUSED: &str = "housed";
/// `towers.shoes.all`.
pub const SHOES: &str = "shoes";
/// A section's committed page files' source namespace (`page.<Section>`).
pub const PAGE: &str = "page";

fn id_error(e: impl std::fmt::Display) -> RoofError {
    RoofError::Name(e.to_string())
}

/// `seoul.<section>.<kind>.<key>`.
pub fn of(section: &str, kind: &str, key: &str) -> Result<NodeId, RoofError> {
    Ok(ElementId::of(section, kind, key)?.node_id().clone())
}

/// A Roof node's id, `seoul.roof.<kind>.<key>`.
pub fn roof(kind: &str, key: &str) -> Result<NodeId, RoofError> {
    of(SECTION, kind, key)
}

/// A tower's key segment: its Python key ([`TowerKey::key`]).
#[must_use]
pub fn tower_key(t: TowerKey) -> &'static str {
    t.key()
}

/// A mouth's key, its two towers' keys run together (`<A><B>`, as `MODEL_MOUTH` joins them).
#[must_use]
pub fn mouth_key(a: TowerKey, b: TowerKey) -> String {
    format!("{}{}", a.key(), b.key())
}

/// A lobe's key, `l<k>`.
#[must_use]
pub fn lobe_key(k: u32) -> String {
    format!("{LOBE}{k}")
}

/// A rib's or rib frame's key, `l<k>.f<fam>.<idx:03>`.
#[must_use]
pub fn rib_key(k: u32, family: u32, index: u32) -> String {
    format!("{LOBE}{k}.{FAMILY}{family}.{index:03}")
}

/// A node group's key, `l<k>.<first idx>` (the FIRST rib it sits on).
#[must_use]
pub fn nodes_key(k: u32, first: u32) -> String {
    format!("{LOBE}{k}.{first}")
}

/// A skin bay's key, `l<k>.b<bay>`.
#[must_use]
pub fn bay_key(k: u32, bay: u32) -> String {
    format!("{LOBE}{k}.{BAY}{bay}")
}

/// A deck run's key, `l<k>.p<pass>.b<bay:03>`.
#[must_use]
pub fn run_key(k: u32, pass: u32, bay: u32) -> String {
    format!("{LOBE}{k}.{PASS}{pass}.{BAY}{bay:03}")
}

/// A check node's key on one element, `<check>.<element kind>.<element key>`.
#[must_use]
pub fn check_key(check: &str, element: &NodeId) -> String {
    format!("{check}.{}.{}", element.kind(), element.key())
}

/// A whole-section check node's key, `<check>.main`.
#[must_use]
pub fn check_main_key(check: &str) -> String {
    format!("{check}.{MAIN}")
}

/// A peers node's key: the section's name as `seoul_plan.SECTIONS` writes it.
#[must_use]
pub fn peer_key(section: PeerSection) -> &'static str {
    match section {
        PeerSection::Stadium => "Stadium",
        PeerSection::Towers => "Towers",
        PeerSection::Production => "Production",
    }
}

/// `seoul.production.rig_envelopes.all`.
pub fn rig_envelopes() -> Result<NodeId, RoofError> {
    of(PRODUCTION, RIG_ENVELOPES, ALL)
}

/// `seoul.stadium.joints.all`.
pub fn joints() -> Result<NodeId, RoofError> {
    of(STADIUM, JOINTS, ALL)
}

/// `seoul.towers.stone_spec.<T>`.
pub fn stone_spec(t: TowerKey) -> Result<NodeId, RoofError> {
    of(TOWERS, STONE_SPEC, tower_key(t))
}

/// `seoul.towers.housed.all`.
pub fn housed() -> Result<NodeId, RoofError> {
    of(TOWERS, HOUSED, ALL)
}

/// `seoul.towers.shoes.all`.
pub fn shoes() -> Result<NodeId, RoofError> {
    of(TOWERS, SHOES, ALL)
}

/// The layer the node `id` runs in: a Roof kind's, a keep-out tile's (`None`: the reader's own layer, where the
/// tiles of its keep-outs are built), or an interface node's (Towers' shoes their own layer, the rest layer 1).
pub fn producer_layer(id: &NodeId) -> Result<Option<Layer>, RoofError> {
    if id.tool() != TOOL {
        return Err(id_error(format!("{id} isn't a {TOOL} node")));
    }
    match id.section() {
        SECTION if id.kind() == keepout::TILE_KIND => Ok(None),
        SECTION => kinds::kind_of(id.kind())
            .map(|k| Some(k.layer))
            .ok_or_else(|| id_error(format!("{id} has no Roof kind"))),
        TOWERS if id.kind() == SHOES => Ok(Some(Layer::Shoes)),
        TOWERS | STADIUM | PRODUCTION => Ok(Some(Layer::Interface)),
        other => Err(id_error(format!("{id}: the Roof reads no {other} node"))),
    }
}

/// How a node of layer `reader` reads `id`: a node input in its own layer, a source item of the same id text from an
/// earlier layer (the binary adds it with the producer's output hash as its fingerprint), and an error from a later
/// layer.
pub fn link(reader: Layer, id: &NodeId) -> Result<InputId, RoofError> {
    match producer_layer(id)? {
        None => Ok(InputId::Node(id.clone())),
        Some(layer) if layer == reader => Ok(InputId::Node(id.clone())),
        Some(layer) if layer < reader => Ok(InputId::Source(SourceId::new(id.as_str()).map_err(id_error)?)),
        Some(layer) => Err(RoofError::Layer {
            reader,
            input: id.clone(),
            layer,
        }),
    }
}

/// A section's committed page files' source id, `page.<Section>` (the section as [`peer_key`] writes it).
pub fn page_source(section: PeerSection) -> Result<SourceId, RoofError> {
    SourceId::new(format!("{PAGE}.{}", peer_key(section))).map_err(id_error)
}
