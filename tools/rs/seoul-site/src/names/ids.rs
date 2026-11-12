//! Node and source ids: the Site's node ids by kind and key (`seoul.site.<kind>.<key>`), the key tables (towers,
//! Below's openings by their Python names, the service heads, the plaza's courses, the entry's parts, the footpaths),
//! the ids of the other sections' nodes the Site reads, the page source ids (`page.<Page>`) and [`link`] (its home
//! `seoul_core::node`), how one node reads another across the layers, by the Site's [`Layer`] as its `SectionLayer`.

use graph::{NodeId, SourceId};
use seoul_core::ElementId;
use seoul_core::element::TOOL;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::node::SectionLayer;
use seoul_core::sources::PAGE_SOURCE;

use crate::error::SiteError;
use crate::names::kinds::{self, Layer};

pub use seoul_core::node::link;

/// The Site's section segment.
pub const SECTION: &str = "site";
/// A singleton's key.
pub const MAIN: &str = "main";
/// The Towers' section segment.
pub const TOWERS: &str = "towers";
/// `towers.form.<T>`: a tower's placed form (Stage A's footprint reads its collar outline).
pub const FORM: &str = "form";

/// The DistrictPlan page's source name (`page.DistrictPlan`, `studio/context/DistrictPlan.luau`).
pub const PAGE_DISTRICT: &str = "DistrictPlan";
/// The Below pages' source name (`page.Below`).
pub const PAGE_BELOW: &str = "Below";
/// The Site page's source name (`page.Site`: the held Python page, `oracle::STAGE_A_PAGE`), read for the held District
/// block.
pub const PAGE_SITE: &str = "Site";

/// A Below opening's key and its name as `seoul_below.plate_openings` writes it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct OpeningName {
    /// The key segment.
    pub key: &'static str,
    /// The Python name (the page's `name`).
    pub name: &'static str,
}

/// `North-east service stair`.
pub const NE_STAIR: OpeningName = OpeningName {
    key: "ne_stair",
    name: "North-east service stair",
};
/// `TruckRamp` (`seoul_site.RAMP_OPENING`).
pub const RAMP: OpeningName = OpeningName {
    key: "ramp",
    name: crate::consts::site::RAMP_OPENING,
};
/// `Yard service stair` (`seoul_site.YARD_STAIR`).
pub const YARD_STAIR: OpeningName = OpeningName {
    key: "yard_stair",
    name: crate::consts::site::YARD_STAIR,
};
/// `GoodsLiftPlaza`.
pub const GOODS_LIFT: OpeningName = OpeningName {
    key: "goods_lift",
    name: "GoodsLiftPlaza",
};
/// Below's openings, in the page's order.
pub const OPENINGS: [OpeningName; 4] = [NE_STAIR, RAMP, YARD_STAIR, GOODS_LIFT];
/// The openings the Site builds a service head over (`seoul_site.HEADS`, `seoul_site.py:108`).
pub const HEADS: [OpeningName; 2] = [NE_STAIR, YARD_STAIR];

/// The plaza's courses, one per Meta role (`plaza_paving` is the slabs and bands).
pub const PLAZA_COURSES: [&str; 5] = ["paving", "kerb", "bed", "foot", "collar"];
/// The entry plaza's parts, one per Meta role.
pub const ENTRY_PARTS: [&str; 5] = ["paving", "border", "axis", "inlay", "totem"];
/// The yard's footpath group's key (it reads the walks; the service heads read it).
pub const YARD_PATH: &str = "yard";
/// The footpath groups (`seoul_landscape.footpaths`): the south primary, the north promenade with its links, each
/// boulevard link with its leg and tower link, and the yard's link.
pub const FOOTPATHS: [&str; 5] = ["south", "north", "link1", "link2", YARD_PATH];
/// The forecourt's strips (`Site.forecourt`: the south walk's, the north walk's).
pub const FORECOURTS: [u32; 2] = [1, 2];

fn id_error(e: impl std::fmt::Display) -> SiteError {
    SiteError::Name(e.to_string())
}

/// `seoul.<section>.<kind>.<key>`.
pub fn of(section: &str, kind: &str, key: &str) -> Result<NodeId, SiteError> {
    Ok(ElementId::of(section, kind, key)?.node_id().clone())
}

/// A Site node's id, `seoul.site.<kind>.<key>`.
pub fn site(kind: &str, key: &str) -> Result<NodeId, SiteError> {
    of(SECTION, kind, key)
}

/// A singleton's id, `seoul.site.<kind>.main`.
pub fn main(kind: &str) -> Result<NodeId, SiteError> {
    site(kind, MAIN)
}

/// A tower's key segment: its Python key ([`TowerKey::key`]).
#[must_use]
pub fn tower_key(t: TowerKey) -> &'static str {
    t.key()
}

/// An exit's key, its archive serial as three digits (`operations.exit_route.007` is `007`).
#[must_use]
pub fn exit_key(n: u32) -> String {
    format!("{n:03}")
}

/// A forecourt strip's key.
#[must_use]
pub fn forecourt_key(n: u32) -> String {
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

/// `seoul.towers.form.<T>`.
pub fn towers_form(t: TowerKey) -> Result<NodeId, SiteError> {
    of(TOWERS, FORM, tower_key(t))
}

/// A committed page's source id, `page.<name>` ([`PAGE_DISTRICT`], [`PAGE_BELOW`], [`PAGE_SITE`]).
pub fn page_source(name: &str) -> Result<SourceId, SiteError> {
    SourceId::new(format!("{PAGE_SOURCE}.{name}")).map_err(id_error)
}

/// The layer the node `id` runs in: a Site kind's, a keep-out tile's (`None`: the reader's own layer, where the tiles
/// of its keep-outs are built), or a Towers node's (layer 1).
pub fn producer_layer(id: &NodeId) -> Result<Option<Layer>, SiteError> {
    if id.tool() != TOOL {
        return Err(id_error(format!("{id} isn't a {TOOL} node")));
    }
    match id.section() {
        SECTION if id.kind() == keepout::TILE_KIND => Ok(None),
        SECTION => kinds::kind_of(id.kind())
            .map(|k| Some(k.layer))
            .ok_or_else(|| id_error(format!("{id} has no Site kind"))),
        TOWERS => Ok(Some(Layer::Interface)),
        other => Err(id_error(format!("{id}: the Site reads no {other} node"))),
    }
}

/// The Site's layers are its section's: its nodes are `seoul.site.<kind>.<key>`, a node's layer is
/// [`producer_layer`]'s, and reading a later layer is [`SiteError::Layer`].
impl SectionLayer for Layer {
    const SECTION: &'static str = SECTION;
    type Error = SiteError;

    fn producer_layer(id: &NodeId) -> Result<Option<Self>, SiteError> {
        producer_layer(id)
    }

    fn later_layer(reader: Self, input: &NodeId, layer: Self) -> SiteError {
        SiteError::Layer {
            reader,
            input: input.clone(),
            layer,
        }
    }
}
