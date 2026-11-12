//! Production's node kinds (`docs/detail-notes/62/rust-production-stadium.md` section 5), one table: each kind's id
//! segment, the layer its nodes run in and its key pattern. Node ids are `seoul.production.<kind>.<key>`;
//! [`crate::names::ids`] builds them. The envelope kinds are [`crate::nodes`]'.

pub use crate::nodes::{ALL_KIND as RIG_ENVELOPES, ENVELOPE_KIND as RIG_ENVELOPE};

/// The layers, in run order (section 5's Layer column; one graph per layer, shared by every section). A node's input
/// from an earlier layer enters its graph as a source item of the same id text. The pages (section 5's P) are no
/// nodes: the binary assembles them.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Layer {
    /// Layer 1: the archive-only interface facts and keep-out producers other sections read.
    Interface,
    /// Layer 2: the members that read the Roof's primaries (the hangers).
    Primary,
    /// Layer 3: the show tables and the fixture models.
    Tables,
    /// Layer 4: the fills.
    Fill,
    /// Layer 5: the show data.
    Show,
    /// Layer 6: the checks.
    Check,
}

/// `production.compound_index.main`.
pub const COMPOUND_INDEX: &str = "compound_index";
/// `production.compound_floor.<n>`.
pub const COMPOUND_FLOOR: &str = "compound_floor";
/// `production.riser.<n>`.
pub const RISER: &str = "riser";
/// `production.risers.all`.
pub const RISERS: &str = "risers";
/// `production.portal.<id>`.
pub const PORTAL: &str = "portal";
/// `production.ring.<id>`.
pub const RING: &str = "ring";
/// `production.cross.main`.
pub const CROSS: &str = "cross";
/// `production.pa.<n>`.
pub const PA: &str = "pa";
/// `production.hangers.main`.
pub const HANGERS: &str = "hangers";
/// `production.spots.main`.
pub const SPOTS: &str = "spots";
/// `production.detail.main`.
pub const DETAIL: &str = "detail";
/// `production.monitors.main`.
pub const MONITORS: &str = "monitors";
/// `production.sound.main`.
pub const SOUND: &str = "sound";
/// `production.laser_sets.main`.
pub const LASER_SETS: &str = "laser_sets";
/// `production.fixture_rows.main`.
pub const FIXTURE_ROWS: &str = "fixture_rows";
/// `production.fixture.<BindingKey>`.
pub const FIXTURE: &str = "fixture";
/// `production.sensor.<id>`.
pub const SENSOR: &str = "sensor";
/// `production.compound.<n>`.
pub const COMPOUND: &str = "compound";
/// `production.laser_post.<n>`.
pub const LASER_POST: &str = "laser_post";
/// `production.ring_lines.<ring>`.
pub const RING_LINES: &str = "ring_lines";
/// `production.strips.<run>`.
pub const STRIPS: &str = "strips";
/// `production.anchors.main`.
pub const ANCHORS: &str = "anchors";
/// `production.check.<id>.<element>` and `production.check.<id>.main`.
pub const CHECK: &str = "check";

/// One kind: its id segment, layer and key pattern (as section 5 writes it).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Kind {
    /// The id segment.
    pub name: &'static str,
    /// The layer its nodes run in.
    pub layer: Layer,
    /// The key pattern.
    pub key: &'static str,
}

const fn kind(name: &'static str, layer: Layer, key: &'static str) -> Kind {
    Kind { name, layer, key }
}

/// Every Production kind, in section 5's order.
pub const KINDS: [Kind; 25] = [
    kind(COMPOUND_INDEX, Layer::Interface, "main"),
    kind(COMPOUND_FLOOR, Layer::Interface, "<n>"),
    kind(RISER, Layer::Interface, "<n>"),
    kind(RISERS, Layer::Interface, "all"),
    kind(RIG_ENVELOPE, Layer::Interface, "<archive id>"),
    kind(RIG_ENVELOPES, Layer::Interface, "all"),
    kind(PORTAL, Layer::Interface, "<archive id>"),
    kind(RING, Layer::Interface, "<ring id>"),
    kind(CROSS, Layer::Interface, "main"),
    kind(PA, Layer::Interface, "<n>"),
    kind(HANGERS, Layer::Primary, "main"),
    kind(SPOTS, Layer::Tables, "main"),
    kind(DETAIL, Layer::Tables, "main"),
    kind(MONITORS, Layer::Tables, "main"),
    kind(SOUND, Layer::Tables, "main"),
    kind(LASER_SETS, Layer::Tables, "main"),
    kind(FIXTURE_ROWS, Layer::Tables, "main"),
    kind(FIXTURE, Layer::Tables, "<BindingKey>"),
    kind(SENSOR, Layer::Tables, "<archive id>"),
    kind(COMPOUND, Layer::Fill, "<n>"),
    kind(LASER_POST, Layer::Fill, "<n>"),
    kind(RING_LINES, Layer::Fill, "<ring id>"),
    kind(STRIPS, Layer::Fill, "<run n>"),
    kind(ANCHORS, Layer::Show, "main"),
    kind(CHECK, Layer::Check, "<id>.<element kind>.<element key> | <id>.main"),
];

/// The kind named `name`.
#[must_use]
pub fn kind_of(name: &str) -> Option<&'static Kind> {
    KINDS.iter().find(|k| k.name == name)
}
