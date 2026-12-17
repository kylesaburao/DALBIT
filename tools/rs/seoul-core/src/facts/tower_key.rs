//! [`TowerKey`]: the three kit towers' keys, the first column of `seoul_towers_values.TOWERS`
//! (`studio/context/seoul_towers_values.py`; `seoul_towerkit_values.TOWER_KEYS`), in its order (A, B, C). A key is the
//! Python's dict key (`"SkyGate"`), not the tower's display name (`"SKY GATE"`, `TOWERS`' name column, which the joint
//! records and the Roof's towers carry as `name`).

use serde::{Deserialize, Serialize};

/// The Towers publication read by Site and Below, relative to the repository.
pub const FACTS_PATH: &str = "tools/rs/seoul-facades/facts/towers.json";
/// Version of the published tower geometry.
pub const SCHEMA: u32 = 3;

/// NEEDLE's key (`seoul_towers_values.py:71`, `TOWERS[0][0]`; `seoul_production_rigtable.TOWER_NEEDLE`).
pub const NEEDLE: &str = "Needle";
/// GUST's key (`seoul_towers_values.py:73`, `TOWERS[1][0]`).
pub const GUST: &str = "Gust";
/// SKY GATE's key (`seoul_towers_values.py:75`, `TOWERS[2][0]`; `seoul_production_rigtable.TOWER_SKY_GATE`).
pub const SKY_GATE: &str = "SkyGate";

/// A kit tower, by its key. Orders as `TOWERS` does.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum TowerKey {
    /// NEEDLE (바늘), tower A.
    Needle,
    /// GUST (바람), tower B.
    Gust,
    /// SKY GATE (하늘문), tower C.
    SkyGate,
}

impl TowerKey {
    /// Every tower, in `TOWERS` order.
    pub const ALL: [Self; 3] = [Self::Needle, Self::Gust, Self::SkyGate];

    /// The key as the Python writes it (`"Needle"`, `"Gust"`, `"SkyGate"`).
    #[must_use]
    pub const fn key(self) -> &'static str {
        match self {
            Self::Needle => NEEDLE,
            Self::Gust => GUST,
            Self::SkyGate => SKY_GATE,
        }
    }

    /// The tower whose Python key is `key`, or `None`.
    #[must_use]
    pub fn from_key(key: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|k| k.key() == key)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_round_trip_in_towers_order() {
        let names: Vec<&str> = TowerKey::ALL.iter().map(|k| k.key()).collect();
        assert_eq!(names, ["Needle", "Gust", "SkyGate"]);
        assert_eq!(TowerKey::from_key("SkyGate"), Some(TowerKey::SkyGate));
        assert_eq!(TowerKey::from_key("SKY GATE"), None);
        assert!(TowerKey::Needle < TowerKey::SkyGate);
    }

    #[test]
    fn keys_round_trip_in_python_order() {
        let keys: Vec<&str> = TowerKey::ALL.iter().map(|t| t.key()).collect();
        assert_eq!(keys, [NEEDLE, GUST, SKY_GATE]);
        for t in TowerKey::ALL {
            assert_eq!(TowerKey::from_key(t.key()), Some(t));
        }
        assert_eq!(TowerKey::from_key("needle"), None);
        assert!(TowerKey::Needle < TowerKey::Gust && TowerKey::Gust < TowerKey::SkyGate);
    }
}
