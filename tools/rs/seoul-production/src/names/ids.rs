//! Node ids: Production's by kind and key (`seoul.production.<kind>.<key>`), the ids of the other sections' nodes that
//! Production's nodes read (by their section 5 patterns; this crate depends on no other section crate), and
//! [`producer_layer`], each node's layer in section 5's shared layers, which [`link`] (its home `seoul_core::node`)
//! reads to make an earlier layer's node a source item. The shared source ids (`archive.<id>`, `kit.<path>`,
//! `page.<Section>`) are `seoul_core::sources`'.

use graph::NodeId;
use seoul_core::ElementId;
use seoul_core::element::TOOL;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::node::SectionLayer;

use crate::error::ProductionError;
use crate::names::kinds::{self, Layer};

pub use crate::nodes::{ALL_KEY as ALL, SECTION};
pub use seoul_core::node::link;

/// A singleton's key.
pub const MAIN: &str = "main";
/// The Roof's section segment.
pub const ROOF: &str = "roof";
/// The Stadium's section segment.
pub const STADIUM: &str = "stadium";

/// The Roof's kinds Production reads, each with its layer here: the trusses and band run in layer 1 (moved up from
/// the Roof's layer 2), the shell and spine curves in layer 2 (section 5's "Roof 2").
pub mod roof {
    use super::Layer;

    /// `roof.trusses.main`.
    pub const TRUSSES: &str = "trusses";
    /// `roof.band.main`.
    pub const BAND: &str = "band";
    /// `roof.shell.main`.
    pub const SHELL: &str = "shell";
    /// `roof.spine_curve.<T>`.
    pub const SPINE_CURVE: &str = "spine_curve";
    /// `roof.mouth.<AB>`.
    pub const MOUTH: &str = "mouth";
    /// Each kind with its layer.
    pub const LAYERS: [(&str, Layer); 5] = [
        (TRUSSES, Layer::Interface),
        (BAND, Layer::Interface),
        (SHELL, Layer::Primary),
        (SPINE_CURVE, Layer::Primary),
        (MOUTH, Layer::Primary),
    ];
}

/// The Stadium's kinds Production reads, each with its section 5 layer.
pub mod stadium {
    use super::Layer;

    /// `stadium.openings.main`: the wells, head reach and lanes (section 8).
    pub const OPENINGS: &str = "openings";
    /// `stadium.entrance_specs.main`: the `entrances` table.
    pub const ENTRANCE_SPECS: &str = "entrance_specs";
    /// `stadium.well_head.<n>`.
    pub const WELL_HEAD: &str = "well_head";
    /// `stadium.dj_sets.main`.
    pub const DJ_SETS: &str = "dj_sets";
    /// `stadium.stage.main`.
    pub const STAGE: &str = "stage";
    /// `stadium.interfaces.main`.
    pub const INTERFACES: &str = "interfaces";
    /// Each kind with its layer.
    pub const LAYERS: [(&str, Layer); 6] = [
        (OPENINGS, Layer::Interface),
        (ENTRANCE_SPECS, Layer::Interface),
        (WELL_HEAD, Layer::Primary),
        (DJ_SETS, Layer::Primary),
        (STAGE, Layer::Primary),
        (INTERFACES, Layer::Primary),
    ];
}

fn id_error(e: impl std::fmt::Display) -> ProductionError {
    ProductionError::Name(e.to_string())
}

/// `seoul.<section>.<kind>.<key>`.
pub fn of(section: &str, kind: &str, key: &str) -> Result<NodeId, ProductionError> {
    Ok(ElementId::of(section, kind, key)?.node_id().clone())
}

/// A Production node's id, `seoul.production.<kind>.<key>`.
pub fn production(kind: &str, key: &str) -> Result<NodeId, ProductionError> {
    of(SECTION, kind, key)
}

/// A numbered kind's key (`<n>`: a compound, a PA hang, a laser post, an LED strip run).
#[must_use]
pub fn number_key(n: u32) -> String {
    n.to_string()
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

/// `seoul.roof.<kind>.main` for one of the Roof's singletons.
pub fn roof_main(kind: &str) -> Result<NodeId, ProductionError> {
    of(ROOF, kind, MAIN)
}

/// `seoul.roof.spine_curve.<T>`.
pub fn spine_curve(t: TowerKey) -> Result<NodeId, ProductionError> {
    of(ROOF, roof::SPINE_CURVE, t.key())
}

/// `seoul.stadium.<kind>.main` for one of the Stadium's singletons.
pub fn stadium_main(kind: &str) -> Result<NodeId, ProductionError> {
    of(STADIUM, kind, MAIN)
}

/// The layer the node `id` runs in: a Production kind's, a keep-out tile's (`None`: the reader's own layer, where the
/// tiles of its keep-outs are built), or the section 5 layer of a Roof or Stadium kind Production reads.
pub fn producer_layer(id: &NodeId) -> Result<Option<Layer>, ProductionError> {
    if id.tool() != TOOL {
        return Err(id_error(format!("{id} isn't a {TOOL} node")));
    }
    let listed = |table: &[(&str, Layer)]| table.iter().find(|(k, _)| *k == id.kind()).map(|&(_, l)| Some(l));
    let found = match id.section() {
        SECTION if id.kind() == keepout::TILE_KIND => Some(None),
        SECTION => kinds::kind_of(id.kind()).map(|k| Some(k.layer)),
        ROOF => listed(&roof::LAYERS),
        STADIUM => listed(&stadium::LAYERS),
        _ => None,
    };
    found.ok_or_else(|| id_error(format!("{id}: Production reads no such node")))
}

/// Production's layers are its section's: its nodes are `seoul.production.<kind>.<key>`, a node's layer is
/// [`producer_layer`]'s, and reading a later layer is [`ProductionError::Layer`].
impl SectionLayer for Layer {
    const SECTION: &'static str = SECTION;
    type Error = ProductionError;

    fn producer_layer(id: &NodeId) -> Result<Option<Self>, ProductionError> {
        producer_layer(id)
    }

    fn later_layer(reader: Self, input: &NodeId, layer: Self) -> ProductionError {
        ProductionError::Layer {
            reader,
            input: input.clone(),
            layer,
        }
    }
}
