//! The page peers: what another section's checks read from the committed pages of sections not yet ported (Stadium,
//! Towers, Production), through the peer-page reader (`crate::peers`). [`PagePeers`] is one section's: its rows as
//! solids with their Meta names ([`PeerRow`]), and its tables (Towers' `Terraces`, Production's `Rig.Rings`,
//! `Rig.Hangers`, `Rig.Trusses` and `Fixtures`), and Production's portal ([`RigPortal`]).

use geom::{Solid, Vec2, Vec3};
use serde::{Deserialize, Serialize};

use crate::facts::tower_key::TowerKey;

/// The section a peer comes from.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum PeerSection {
    /// The Stadium's pages.
    Stadium,
    /// The Towers' pages.
    Towers,
    /// Production's pages.
    Production,
}

impl PeerSection {
    /// The section's name as `seoul_plan.SECTIONS` writes it (its page module is `SeoulPlan<key>`).
    #[must_use]
    pub const fn key(self) -> &'static str {
        match self {
            Self::Stadium => "Stadium",
            Self::Towers => "Towers",
            Self::Production => "Production",
        }
    }
}

/// A committed row as a solid, with the names the Roof's rules class it by.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PeerRow {
    /// Its section.
    pub section: PeerSection,
    /// Its solid.
    pub solid: Solid,
    /// Its Meta sourceId.
    pub source_id: String,
    /// Its Meta component.
    pub component: String,
    /// Its model's name.
    pub model: String,
    /// The class the Roof's rules give it (Towers: [`crate::peers::towers::tower_tag`]; the fork family by model prefix).
    pub class: String,
}

/// A terrace end: its inner and outer points, counter-clockwise about the drum.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct TerraceEnd {
    /// The inner point.
    pub inner: Vec2,
    /// The outer point.
    pub outer: Vec2,
}

/// A tower's terrace ledge (Towers' `Terraces[key]`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Terrace {
    /// The tower.
    pub key: TowerKey,
    /// The ledge's walkable plan polygon.
    pub outline: Vec<Vec2>,
    /// Its two ends.
    pub ends: [TerraceEnd; 2],
    /// Its floor, studs above the street.
    pub z: f64,
}

/// A rig ring: a Production `Rig.Rings` row (`seoul_production_rigtable._ring_row`,
/// `studio/context/seoul_production_rigtable.py:87`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RigRing {
    /// Its Id.
    pub id: String,
    /// Its Role (the archive role, or a house ring's); empty when the row carries none.
    #[serde(default)]
    pub role: String,
    /// Its Material; empty when the row carries none.
    #[serde(default)]
    pub material: String,
    /// Its plan centre, the root its radii are about.
    pub centre: Vec2,
    /// Its inner radius about the centre, studs.
    pub inner_r: f64,
    /// Its outer radius.
    pub outer_r: f64,
    /// Its bottom.
    pub z_min: f64,
    /// Its top.
    pub z_max: f64,
    /// Its band's straight pieces, the sides of a regular polygon on its mid radius (the first corner at
    /// `consts::production::RING_PHASE`).
    pub segments: u32,
}

/// A straight rig member: its axis ends and its section (a hanger's, or a truss's chord, vertical or diagonal).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RigBar {
    /// Its Id.
    pub id: String,
    /// One axis end.
    pub a: Vec3,
    /// The other.
    pub b: Vec3,
    /// Its width.
    pub w: f64,
    /// Its depth.
    pub h: f64,
}

/// A plumb box row of the rig's portal (`{Id, C, S, Yaw}`, a `Rig.Footings` or `Rig.Columns` row).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RigBox {
    /// Its Id.
    pub id: String,
    /// Its centre.
    pub c: Vec3,
    /// Its size along its own axes, x along `yaw`.
    pub s: Vec3,
    /// Its plan yaw, degrees.
    pub yaw: f64,
}

/// A portal column (a `Rig.Columns` row): its box, its built top and whether its cap plate stands on that top.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RigColumn {
    /// Its box.
    pub row: RigBox,
    /// Its built top (`Top`).
    pub top: f64,
    /// Whether its cap plate stands on the built top (`Cap`).
    pub cap: bool,
}

/// The rig's portal as Production's page writes it: `Rig.Footings`, `Rig.Columns` and `Rig.Beams`, each in the page's
/// order.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct RigPortal {
    /// The footings.
    pub footings: Vec<RigBox>,
    /// The columns.
    pub columns: Vec<RigColumn>,
    /// The kept collecting beams.
    pub beams: Vec<RigBar>,
}

/// A hanger's saddle (its `Saddle` row).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Saddle {
    /// Its Id.
    pub id: String,
    /// Where the hanger seats.
    pub seat: Vec3,
    /// Its centre.
    pub c: Vec3,
    /// Its size.
    pub size: Vec3,
    /// Its row angles, degrees.
    pub angles: Vec3,
}

/// A primary hanger (Production's `Rig.Hangers`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Hanger {
    /// The hanger's bar.
    pub bar: RigBar,
    /// Its saddle, when it seats on one (`seoul_production_spines`: a hanger whose spine gives no seat has none).
    pub saddle: Option<Saddle>,
}

/// A rig truss (Production's `Rig.Trusses`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct RigTruss {
    /// Its chords.
    pub chords: Vec<RigBar>,
    /// Its verticals.
    pub verticals: Vec<RigBar>,
    /// Its diagonals.
    pub diagonals: Vec<RigBar>,
}

/// A show fixture (Production's `Fixtures`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Fixture {
    /// Its Id.
    pub id: String,
    /// Its position.
    pub position: Vec3,
    /// Its size.
    pub size: Vec3,
}

/// One section's peers.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct PagePeers {
    /// The section.
    pub section: PeerSection,
    /// Its rows.
    pub rows: Vec<PeerRow>,
    /// Towers' terraces (empty for the other sections).
    pub terraces: Vec<Terrace>,
    /// Production's rings (empty for the other sections).
    pub rings: Vec<RigRing>,
    /// Production's hangers.
    pub hangers: Vec<Hanger>,
    /// Production's trusses.
    pub trusses: Vec<RigTruss>,
    /// Production's fixtures.
    pub fixtures: Vec<Fixture>,
}
