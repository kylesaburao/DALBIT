//! Node and source ids: the Stadium's node ids by kind and key (`seoul.stadium.<kind>.<key>`), the key patterns of
//! section 5, the ids of the other sections' nodes Stadium nodes read with the layer each runs in ([`FOREIGN`]; this
//! crate depends on no other section crate), and [`link`] (its home `seoul_core::node`), how one node reads another
//! across the layers, by the Stadium's [`Layer`] as its `SectionLayer`. The shared source ids (`archive.<id>`,
//! `kit.<path>`, `datum.<NAME>`, `page.<Section>`) are `seoul_core::sources`'.

use graph::NodeId;
use seoul_core::ElementId;
use seoul_core::element::TOOL;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::node::SectionLayer;

use crate::error::StadiumError;
use crate::names::kinds::{self, Layer};

pub use seoul_core::node::link;

/// The Stadium's section segment.
pub const SECTION: &str = "stadium";
/// A singleton's key.
pub const MAIN: &str = "main";
/// A list node's key.
pub const ALL: &str = "all";
/// Starts a drum facet's key (`k<k:03>`).
pub const FACET: &str = "k";
/// Starts a sector's key (`s<k>`).
pub const SECTOR: &str = "s";
/// A fork line's counter-clockwise side (`FAMILY.CCW`, `seoul_stadium_wall_forks.py:134`).
pub const CCW: &str = "Ccw";
/// A fork line's clockwise side (`FAMILY.CW`).
pub const CW: &str = "Cw";
/// The floor inlays' keys (`stadium.floor_inlay.<key>`).
pub const INLAYS: [&str; 4] = ["bands", "joints", "lines", "slot"];

/// The Roof's section segment.
pub const ROOF: &str = "roof";
/// The Towers' section segment.
pub const TOWERS: &str = "towers";
/// Production's section segment.
pub const PRODUCTION: &str = "production";

/// The other sections' node kinds a Stadium node reads by id (their crates name them; this crate depends on none).
pub mod foreign {
    /// `roof.trusses.main`.
    pub const ROOF_TRUSSES: &str = "trusses";
    /// `roof.band.main`.
    pub const ROOF_BAND: &str = "band";
    /// `roof.shell.main`.
    pub const ROOF_SHELL: &str = "shell";
    /// `roof.spine_curve.<T>`.
    pub const ROOF_SPINE_CURVE: &str = "spine_curve";
    /// `roof.mouth.<AB>`.
    pub const ROOF_MOUTH: &str = "mouth";
    /// `towers.joint.<T>`.
    pub const TOWERS_JOINT: &str = "joint";
    /// `towers.stone_spec.<T>`.
    pub const TOWERS_STONE_SPEC: &str = "stone_spec";
    /// `towers.form.<T>`.
    pub const TOWERS_FORM: &str = "form";
    /// `production.risers.all`.
    pub const PRODUCTION_RISERS: &str = "risers";
    /// `production.rig_envelopes.all`.
    pub const PRODUCTION_RIG_ENVELOPES: &str = "rig_envelopes";
}

/// The other sections' node kinds with the layer each runs in (design section 5's rows; `roof.trusses` and
/// `roof.band` moved up to layer 1): the kinds a Stadium node reads, and Production's every kind.
pub const FOREIGN: [(&str, &str, Layer); 33] = [
    (ROOF, foreign::ROOF_TRUSSES, Layer::Interface),
    (ROOF, foreign::ROOF_BAND, Layer::Interface),
    (ROOF, foreign::ROOF_SHELL, Layer::Primary),
    (ROOF, foreign::ROOF_SPINE_CURVE, Layer::Primary),
    (ROOF, foreign::ROOF_MOUTH, Layer::Primary),
    (TOWERS, foreign::TOWERS_JOINT, Layer::Interface),
    (TOWERS, foreign::TOWERS_STONE_SPEC, Layer::Interface),
    (TOWERS, foreign::TOWERS_FORM, Layer::Interface),
    (PRODUCTION, "compound_index", Layer::Interface),
    (PRODUCTION, "compound_floor", Layer::Interface),
    (PRODUCTION, "riser", Layer::Interface),
    (PRODUCTION, foreign::PRODUCTION_RISERS, Layer::Interface),
    (PRODUCTION, "rig_envelope", Layer::Interface),
    (PRODUCTION, foreign::PRODUCTION_RIG_ENVELOPES, Layer::Interface),
    (PRODUCTION, "portal", Layer::Interface),
    (PRODUCTION, "ring", Layer::Interface),
    (PRODUCTION, "cross", Layer::Interface),
    (PRODUCTION, "pa", Layer::Interface),
    (PRODUCTION, "hangers", Layer::Primary),
    (PRODUCTION, "spots", Layer::Tables),
    (PRODUCTION, "detail", Layer::Tables),
    (PRODUCTION, "monitors", Layer::Tables),
    (PRODUCTION, "sound", Layer::Tables),
    (PRODUCTION, "laser_sets", Layer::Tables),
    (PRODUCTION, "fixture_rows", Layer::Tables),
    (PRODUCTION, "fixture", Layer::Tables),
    (PRODUCTION, "sensor", Layer::Tables),
    (PRODUCTION, "compound", Layer::Fill),
    (PRODUCTION, "laser_post", Layer::Fill),
    (PRODUCTION, "ring_lines", Layer::Fill),
    (PRODUCTION, "strips", Layer::Fill),
    (PRODUCTION, "anchors", Layer::Show),
    (PRODUCTION, "check", Layer::Check),
];

fn id_error(e: impl std::fmt::Display) -> StadiumError {
    StadiumError::Name(e.to_string())
}

/// `seoul.<section>.<kind>.<key>`.
pub fn of(section: &str, kind: &str, key: &str) -> Result<NodeId, StadiumError> {
    Ok(ElementId::of(section, kind, key)?.node_id().clone())
}

/// A Stadium node's id, `seoul.stadium.<kind>.<key>`.
pub fn stadium(kind: &str, key: &str) -> Result<NodeId, StadiumError> {
    of(SECTION, kind, key)
}

/// A singleton's id, `seoul.stadium.<kind>.main`.
pub fn main(kind: &str) -> Result<NodeId, StadiumError> {
    stadium(kind, MAIN)
}

/// A list node's id, `seoul.stadium.<kind>.all`.
pub fn all(kind: &str) -> Result<NodeId, StadiumError> {
    stadium(kind, ALL)
}

/// A tower's key segment: its Python key ([`TowerKey::key`]).
#[must_use]
pub fn tower_key(t: TowerKey) -> &'static str {
    t.key()
}

/// A mouth's key, its two towers' keys run together (`<A><B>`, as the Roof's `MODEL_MOUTH` joins them).
#[must_use]
pub fn mouth_key(a: TowerKey, b: TowerKey) -> String {
    format!("{}{}", a.key(), b.key())
}

/// A drum facet's key, `k<k:03>`.
#[must_use]
pub fn facet_key(k: u32) -> String {
    format!("{FACET}{k:03}")
}

/// A sector's key, `s<k>`.
#[must_use]
pub fn sector_key(k: u32) -> String {
    format!("{SECTOR}{k}")
}

/// A numbered key, `<n>`.
#[must_use]
pub fn number_key(n: u32) -> String {
    n.to_string()
}

/// A three-digit key, `<n:03>`.
#[must_use]
pub fn serial_key(n: u32) -> String {
    format!("{n:03}")
}

/// A fork line's key, `<AB>.<Ccw|Cw>` ([`CCW`] or [`CW`]).
#[must_use]
pub fn fork_lines_key(mouth: &str, side: &str) -> String {
    format!("{mouth}.{side}")
}

/// A fork glass cell's key, `<AB>.<cell>`.
#[must_use]
pub fn fork_glass_key(mouth: &str, cell: u32) -> String {
    format!("{mouth}.{cell}")
}

/// A wall line run's key, `<role>.<n>`.
#[must_use]
pub fn wall_line_key(role: &str, n: u32) -> String {
    format!("{role}.{n}")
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

/// `seoul.production.risers.all`.
pub fn risers() -> Result<NodeId, StadiumError> {
    of(PRODUCTION, foreign::PRODUCTION_RISERS, ALL)
}

/// `seoul.production.rig_envelopes.all`.
pub fn rig_envelopes() -> Result<NodeId, StadiumError> {
    of(PRODUCTION, foreign::PRODUCTION_RIG_ENVELOPES, ALL)
}

/// `seoul.roof.trusses.main`.
pub fn roof_trusses() -> Result<NodeId, StadiumError> {
    of(ROOF, foreign::ROOF_TRUSSES, MAIN)
}

/// `seoul.roof.band.main`.
pub fn roof_band() -> Result<NodeId, StadiumError> {
    of(ROOF, foreign::ROOF_BAND, MAIN)
}

/// `seoul.roof.shell.main`.
pub fn roof_shell() -> Result<NodeId, StadiumError> {
    of(ROOF, foreign::ROOF_SHELL, MAIN)
}

/// `seoul.roof.mouth.<AB>`.
pub fn roof_mouth(mouth: &str) -> Result<NodeId, StadiumError> {
    of(ROOF, foreign::ROOF_MOUTH, mouth)
}

/// `seoul.towers.joint.<T>`.
pub fn towers_joint(t: TowerKey) -> Result<NodeId, StadiumError> {
    of(TOWERS, foreign::TOWERS_JOINT, tower_key(t))
}

/// `seoul.towers.stone_spec.<T>`.
pub fn stone_spec(t: TowerKey) -> Result<NodeId, StadiumError> {
    of(TOWERS, foreign::TOWERS_STONE_SPEC, tower_key(t))
}

/// `seoul.towers.form.<T>`.
pub fn form(t: TowerKey) -> Result<NodeId, StadiumError> {
    of(TOWERS, foreign::TOWERS_FORM, tower_key(t))
}

/// The layer the node `id` runs in: a Stadium kind's, a keep-out tile's (`None`: the reader's own layer, where the
/// tiles of its keep-outs are built), or another section's ([`FOREIGN`]).
pub fn producer_layer(id: &NodeId) -> Result<Option<Layer>, StadiumError> {
    if id.tool() != TOOL {
        return Err(id_error(format!("{id} isn't a {TOOL} node")));
    }
    if id.kind() == keepout::TILE_KIND {
        return Ok(None);
    }
    if id.section() == SECTION {
        return kinds::kind_of(id.kind())
            .map(|k| Some(k.layer))
            .ok_or_else(|| id_error(format!("{id} has no Stadium kind")));
    }
    FOREIGN
        .iter()
        .find(|(section, kind, _)| *section == id.section() && *kind == id.kind())
        .map(|(_, _, layer)| Some(*layer))
        .ok_or_else(|| {
            id_error(format!(
                "{id}: the Stadium reads no {}.{} node",
                id.section(),
                id.kind()
            ))
        })
}

/// The Stadium's layers are its section's: its nodes are `seoul.stadium.<kind>.<key>`, a node's layer is
/// [`producer_layer`]'s, and reading a later layer is [`StadiumError::Layer`].
impl SectionLayer for Layer {
    const SECTION: &'static str = SECTION;
    type Error = StadiumError;

    fn producer_layer(id: &NodeId) -> Result<Option<Self>, StadiumError> {
        producer_layer(id)
    }

    fn later_layer(reader: Self, input: &NodeId, layer: Self) -> StadiumError {
        StadiumError::Layer {
            reader,
            input: input.clone(),
            layer,
        }
    }
}
