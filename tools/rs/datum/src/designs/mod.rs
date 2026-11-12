//! The signature towers' designs (context_plan.py `DESIGNS`): one typed struct per design, field names the Python
//! keys. Plan sizes are shares of the slot's half sides and heights shares of the slot's top unless a field says
//! studs; `target` is the design's part estimate.

mod far;
mod piers;
mod signature;
mod twist;

use std::sync::LazyLock;

use serde::{Deserialize, Serialize};

use crate::scalars::GROUND_Z;

pub use far::{ConservatoryRing, ConservatoryTower, HallRing, SkyPark, Slab, Terraces};
pub use piers::{BambooPrism, Break, Cut, GardenBreaks, GardenCrown, InkCap, InkStone, Louvre, Pier, PierEnding};
pub use signature::{
    DancheongFrame, DancheongJunction, Eave, Finial, Gongpo, HanjiLantern, JadePagoda, Lantern, RingBeam,
};
pub use twist::{DragonCrown, DragonGarden, Fin, LotusCap, LotusStar, Petal};

/// A design's key in `DESIGNS` (a tower's `design`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DesignName {
    /// NW's Korean craft-paper house.
    HanjiLantern,
    /// The NE twins' engineering house.
    DancheongFrame,
    /// E's southern trading house.
    JadePagoda,
    /// SE's twisting dragon.
    DragonGarden,
    /// SW's octagram becoming a sixteen-pointed star.
    LotusStar,
    /// ESE-mid's bamboo culms.
    BambooPrism,
    /// WNW-mid's stone-and-ink house.
    InkStone,
    /// WSW-mid's three sky-forest breaks.
    GardenBreaks,
    /// N-far's resort house.
    SkyPark,
    /// S-far's group with a conservatory ring.
    ConservatoryRing,
}

impl DesignName {
    /// Every design, in `DESIGNS`'s order.
    pub const ALL: [Self; 10] = [
        Self::HanjiLantern,
        Self::DancheongFrame,
        Self::JadePagoda,
        Self::DragonGarden,
        Self::LotusStar,
        Self::BambooPrism,
        Self::InkStone,
        Self::GardenBreaks,
        Self::SkyPark,
        Self::ConservatoryRing,
    ];

    /// The `DESIGNS` key.
    pub fn key(self) -> &'static str {
        match self {
            Self::HanjiLantern => "hanji_lantern",
            Self::DancheongFrame => "dancheong_frame",
            Self::JadePagoda => "jade_pagoda",
            Self::DragonGarden => "dragon_garden",
            Self::LotusStar => "lotus_star",
            Self::BambooPrism => "bamboo_prism",
            Self::InkStone => "ink_stone",
            Self::GardenBreaks => "garden_breaks",
            Self::SkyPark => "sky_park",
            Self::ConservatoryRing => "conservatory_ring",
        }
    }
}

/// A far-tier crown (a slab's or tower's `crown`, by its `kind`; [`crate::flatten`] writes the variant name under
/// `kind`, as the Python dict holds it).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum FarCrown {
    /// Posts and rings round a core.
    Frame {
        /// Height, studs.
        h: f64,
        /// The core, a share.
        core: f64,
        /// The post section, studs.
        post: f64,
    },
    /// A wedge roof rising toward a plan direction.
    Slope {
        /// Height, studs.
        h: f64,
        /// The plan direction it rises toward.
        rise: [f64; 2],
    },
    /// Caps, each a share of the one below.
    Stepped {
        /// Height, studs.
        h: f64,
        /// Each cap's share of the one below.
        steps: Vec<f64>,
    },
}

/// Every design (context_plan.py `DESIGNS`), one field per key.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Designs {
    /// `hanji_lantern`.
    pub hanji_lantern: HanjiLantern,
    /// `dancheong_frame`.
    pub dancheong_frame: DancheongFrame,
    /// `jade_pagoda`.
    pub jade_pagoda: JadePagoda,
    /// `dragon_garden`.
    pub dragon_garden: DragonGarden,
    /// `lotus_star`.
    pub lotus_star: LotusStar,
    /// `bamboo_prism`.
    pub bamboo_prism: BambooPrism,
    /// `ink_stone`.
    pub ink_stone: InkStone,
    /// `garden_breaks`.
    pub garden_breaks: GardenBreaks,
    /// `sky_park`.
    pub sky_park: SkyPark,
    /// `conservatory_ring`.
    pub conservatory_ring: ConservatoryRing,
}

/// context_plan.py `DESIGNS`, after its module code runs (Dragon Garden's gardens extended to the ground).
pub static DESIGNS: LazyLock<Designs> = LazyLock::new(|| {
    let mut dragon_garden = twist::dragon_garden();
    dragon_garden.gardens = gardens_to_ground(&dragon_garden.gardens);
    Designs {
        hanji_lantern: signature::hanji_lantern(),
        dancheong_frame: signature::dancheong_frame(),
        jade_pagoda: signature::jade_pagoda(),
        dragon_garden,
        lotus_star: twist::lotus_star(),
        bamboo_prism: piers::bamboo_prism(),
        ink_stone: piers::ink_stone(),
        garden_breaks: piers::garden_breaks(),
        sky_park: far::sky_park(),
        conservatory_ring: far::conservatory_ring(),
    }
});

/// Dragon Garden's open garden breaks continued below the lowest placed one down to the ground, at the spacing of
/// the top pair (context_plan.py: `list(range(gardens[0] - every, int(GROUND_Z), -every))[::-1] + gardens`). The
/// placed gardens are whole studs, as `range` needs.
fn gardens_to_ground(placed: &[f64]) -> Vec<f64> {
    let [.., below_top, top] = placed else {
        return placed.to_vec();
    };
    let every = top - below_top;
    let Some(&lowest) = placed.first() else {
        return placed.to_vec();
    };
    let stop = GROUND_Z.trunc();
    let mut below = Vec::new();
    let mut z = lowest - every;
    while every > 0.0 && z > stop {
        below.push(z);
        z -= every;
    }
    below.reverse();
    below.extend_from_slice(placed);
    below
}

impl Designs {
    /// The design named `name`'s part estimate (`DESIGNS[name]["target"]`).
    pub fn target(&self, name: DesignName) -> u32 {
        match name {
            DesignName::HanjiLantern => self.hanji_lantern.target,
            DesignName::DancheongFrame => self.dancheong_frame.target,
            DesignName::JadePagoda => self.jade_pagoda.target,
            DesignName::DragonGarden => self.dragon_garden.target,
            DesignName::LotusStar => self.lotus_star.target,
            DesignName::BambooPrism => self.bamboo_prism.target,
            DesignName::InkStone => self.ink_stone.target,
            DesignName::GardenBreaks => self.garden_breaks.target,
            DesignName::SkyPark => self.sky_park.target,
            DesignName::ConservatoryRing => self.conservatory_ring.target,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn gardens_reach_down_to_the_ground_at_the_top_pair_spacing() {
        let g = &DESIGNS.dragon_garden.gardens;
        assert_eq!(g.first(), Some(&-1800.0));
        assert_eq!(&g[g.len() - 4..], &[-300.0, 140.0, 880.0, 1180.0]);
        assert!(g.windows(2).all(|w| w[0] < w[1]));
    }
}
