//! The towers' table (`studio/context/seoul_towers_values.py` `TOWERS`, the columns these nodes read) and the pads
//! (`seoul_towers_loft.py` `PADS`, answer 109): which archive tower's bearing each design tower stands on.

use seoul_core::consts::stadium::{GALLERY_A, GALLERY_B, GALLERY_C};
use seoul_core::facts::tower_key::TowerKey;

/// One `TOWERS` row's columns read here.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct TowerRow {
    /// Column 0, the key.
    pub key: TowerKey,
    /// Column 3, the English name (`seoul_stadium.TOWER_NAMES`' names).
    pub name: &'static str,
    /// Column 4, the archive's loft (`tower_mass_*`).
    pub mass: &'static str,
    /// Column 7, the gallery's key (s2's entrance key).
    pub gallery: &'static str,
}

/// `TOWERS`, in the Python's order (A, B, C).
/// Python: `seoul_towers_values.py:70`.
pub const TOWERS: [TowerRow; 3] = [
    TowerRow {
        key: TowerKey::Needle,
        name: "NEEDLE",
        mass: "skyscrapers.tower_mass_A.001",
        gallery: GALLERY_A,
    },
    TowerRow {
        key: TowerKey::Gust,
        name: "GUST",
        mass: "skyscrapers.tower_mass_B.001",
        gallery: GALLERY_B,
    },
    TowerRow {
        key: TowerKey::SkyGate,
        name: "SKY GATE",
        mass: "skyscrapers.tower_mass_C.001",
        gallery: GALLERY_C,
    },
];

/// The towers in `TOWERS`' order (`seoul_stadium.TOWER_NAMES`' order too).
/// Python: `seoul_stadium.py:187`.
pub const ALL: [TowerKey; 3] = [TowerKey::Needle, TowerKey::Gust, TowerKey::SkyGate];

/// `TOWERS`' row of `key`.
#[must_use]
pub fn row(key: TowerKey) -> &'static TowerRow {
    match key {
        TowerKey::Needle => &TOWERS[0],
        TowerKey::Gust => &TOWERS[1],
        TowerKey::SkyGate => &TOWERS[2],
    }
}

/// `PADS[key]`: the archive tower whose bearing `key` stands on (answer 109 swaps GUST's and SKY GATE's).
#[must_use]
pub fn pad(key: TowerKey) -> TowerKey {
    match key {
        TowerKey::Needle => TowerKey::Needle,
        TowerKey::Gust => TowerKey::SkyGate,
        TowerKey::SkyGate => TowerKey::Gust,
    }
}

/// The archive mass of `key`'s pad (`_row(PADS[key])[4]`): NEEDLE `tower_mass_A`, GUST `tower_mass_C`, SKY GATE
/// `tower_mass_B`.
#[must_use]
pub fn pad_mass(key: TowerKey) -> &'static str {
    row(pad(key)).mass
}

/// `seoul_towers_joint._pad_gallery(key)`: the gallery of the archive tower `key`'s pad is.
#[must_use]
pub fn pad_gallery(key: TowerKey) -> &'static str {
    row(pad(key)).gallery
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_pads_and_their_galleries() {
        for key in ALL {
            assert_eq!(row(key).key, key);
        }
        assert_eq!(pad_mass(TowerKey::Needle), "skyscrapers.tower_mass_A.001");
        assert_eq!(pad_mass(TowerKey::Gust), "skyscrapers.tower_mass_C.001");
        assert_eq!(pad_mass(TowerKey::SkyGate), "skyscrapers.tower_mass_B.001");
        assert_eq!(pad_gallery(TowerKey::Gust), GALLERY_C);
        assert_eq!(pad_gallery(TowerKey::SkyGate), GALLERY_B);
    }
}
