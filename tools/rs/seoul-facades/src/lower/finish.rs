//! L2: each study material's game finish (the plan's section 12): one `Kit.SeoulTowers.Finish` entry per material
//! key, and per tower for `sig`, the tower's signature metal. Every finish is a `K:SeoulTowers.<entry>` key; the
//! entries' values live in `studio/build/Kit.luau`.

use seoul_core::consts::towers::TOWERS_TABLE;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishKey, FinishSource};

use crate::names::Mat;

/// The `Kit.SeoulTowers.Finish` entries the lowering names, each with the study keys it takes.
pub mod entry {
    /// `stone`: piers, corner masses, blank panels, the collar, crowns, the lintel, fin wedges, planters.
    pub const CONCRETE: &str = "TowerConcrete";
    /// `oak`: tier eaves, brackets, spandrel rings, sills, the collar band, furniture, pergolas, the park deck.
    pub const OAK: &str = "TowerOak";
    /// `bronze` and `dark`: blades, lattice, mullions, frames, louvres, loggia slabs, legs, curbs.
    pub const STEEL: &str = "TowerSteel";
    /// `giwa`: band eaves, the junction roof, block 3's base, fin roof stones, the pavilion roof, the lobby cap.
    pub const GIWA: &str = "TowerGiwa";
    /// `glass`, `glass0` to `glass2` and `glassBox`: tier glass, insets, flank panels, the lintel's underside, doors.
    pub const GLASS: &str = "TowerGlass";
    /// `line`: lips, vlines, the collar's X lines, fin lines, the opening's outline, bollard caps, uplights.
    pub const LINE: &str = "TowerLine";
    /// `hanji`: lit screen backings, loggia blinds, crown and lintel screens, park doors.
    pub const HANJI: &str = "TowerHanji";
    /// `warm`: GUST's junction storey glow.
    pub const WARM: &str = "TowerWarm";
    /// `seal`: the seal blocks.
    pub const SEAL: &str = "TowerSeal";
    /// `white`: the seal's strokes.
    pub const SEAL_STROKE: &str = "TowerSealStroke";
    /// `sig` on GUST: titanium.
    pub const SIG_GUST: &str = "TowerAccentMetalGust";
    /// `sig` on NEEDLE: aged bronze.
    pub const SIG_NEEDLE: &str = "TowerAccentMetalNeedle";
    /// `sig` on SKY GATE: muted brass.
    pub const SIG_SKY_GATE: &str = "TowerAccentMetalSkyGate";
    /// `soffit`: band, segment-top and terrace slabs.
    pub const SOFFIT: &str = "TowerSoffit";
    /// `rail`: band and terrace rails, loggia rails, park scopes.
    pub const RAIL: &str = "TowerRail";
    /// `pave`: terrace decks, park paving, stairs, stepping stones.
    pub const PAVE: &str = "TowerPave";
    /// `green`: foliage.
    pub const LEAF: &str = "TowerLeaf";
    /// `lawn`.
    pub const LAWN: &str = "TowerLawn";
    /// `pine`.
    pub const PINE: &str = "TowerPine";
    /// `maple`.
    pub const MAPLE: &str = "TowerMaple";
    /// `bamboo`.
    pub const BAMBOO: &str = "TowerBamboo";
    /// `azalea`.
    pub const AZALEA: &str = "TowerAzalea";
    /// `trunk`.
    pub const TRUNK: &str = "TowerTrunk";
    /// `rock`: stacked terraces, rocks.
    pub const ROCK: &str = "TowerRock";
    /// `water`: the pool.
    pub const WATER: &str = "TowerWater";
    /// `bglass`: balustrades and guards.
    pub const GUARD_GLASS: &str = "TowerGuardGlass";
    /// `canopy`: umbrellas.
    pub const CANOPY: &str = "TowerCanopy";
}

/// The `Kit.SeoulTowers.Finish` entry of material `mat` on `tower`.
#[must_use]
pub const fn entry_of(mat: Mat, tower: TowerKey) -> &'static str {
    match mat {
        Mat::Stone => entry::CONCRETE,
        Mat::Oak => entry::OAK,
        Mat::Bronze | Mat::Dark => entry::STEEL,
        Mat::Giwa => entry::GIWA,
        Mat::Glass | Mat::Glass0 | Mat::Glass1 | Mat::Glass2 | Mat::GlassBox => entry::GLASS,
        Mat::Line => entry::LINE,
        Mat::Hanji => entry::HANJI,
        Mat::Warm => entry::WARM,
        Mat::Seal => entry::SEAL,
        Mat::White => entry::SEAL_STROKE,
        Mat::SigAbronze | Mat::SigBronze | Mat::SigDark | Mat::SigRail => sig(tower),
        Mat::Soffit => entry::SOFFIT,
        Mat::Rail => entry::RAIL,
        Mat::Pave => entry::PAVE,
        Mat::Green => entry::LEAF,
        Mat::Lawn => entry::LAWN,
        Mat::Pine => entry::PINE,
        Mat::Maple => entry::MAPLE,
        Mat::Bamboo => entry::BAMBOO,
        Mat::Azalea => entry::AZALEA,
        Mat::Trunk => entry::TRUNK,
        Mat::Rock => entry::ROCK,
        Mat::Water => entry::WATER,
        Mat::Bglass => entry::GUARD_GLASS,
        Mat::Canopy => entry::CANOPY,
    }
}

/// The tower's signature metal entry, `sig`.
const fn sig(tower: TowerKey) -> &'static str {
    match tower {
        TowerKey::Gust => entry::SIG_GUST,
        TowerKey::Needle => entry::SIG_NEEDLE,
        TowerKey::SkyGate => entry::SIG_SKY_GATE,
    }
}

/// The finish of material `mat` on `tower`: `K:SeoulTowers.<entry>` ([`entry_of`]).
#[must_use]
pub fn finish(mat: Mat, tower: TowerKey) -> FinishKey {
    entry_finish(entry_of(mat, tower))
}

/// The finish of the `Kit.SeoulTowers.Finish` entry `entry`: `K:SeoulTowers.<entry>`.
#[must_use]
pub fn entry_finish(entry: &str) -> FinishKey {
    FinishKey {
        source: FinishSource::Kit {
            table: TOWERS_TABLE.to_owned(),
            entry: entry.to_owned(),
        },
        tone: None,
    }
}
