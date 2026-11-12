//! [`LevelOfDetail`]: a model's level of detail (Roblox's `Model.LevelOfDetail`), the Models row's optional column
//! [`MODEL_COLUMN_LEVEL_OF_DETAIL`](crate::rows::names::MODEL_COLUMN_LEVEL_OF_DETAIL).

use serde::{Deserialize, Serialize};

use crate::rows::names::{LOD_AUTOMATIC, LOD_DISABLED, LOD_STREAMING_MESH};

/// A model's level of detail (`LOD_*`, Roblox's `ModelLevelOfDetail` items).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum LevelOfDetail {
    /// `Automatic`.
    Automatic,
    /// `StreamingMesh`.
    StreamingMesh,
    /// `Disabled`.
    Disabled,
}

impl LevelOfDetail {
    /// Every level, in `LEVELS_OF_DETAIL` order.
    pub const ALL: [Self; 3] = [Self::Automatic, Self::StreamingMesh, Self::Disabled];

    /// Its name.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::Automatic => LOD_AUTOMATIC,
            Self::StreamingMesh => LOD_STREAMING_MESH,
            Self::Disabled => LOD_DISABLED,
        }
    }

    /// The level of a name.
    #[must_use]
    pub fn parse(name: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|l| l.name() == name)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::rows::names::LEVELS_OF_DETAIL;

    #[test]
    fn names_are_levels_of_detail_in_order() {
        let names: Vec<&str> = LevelOfDetail::ALL.iter().map(|l| l.name()).collect();
        assert_eq!(names, LEVELS_OF_DETAIL);
        for l in LevelOfDetail::ALL {
            assert_eq!(LevelOfDetail::parse(l.name()), Some(l));
        }
        assert!(LevelOfDetail::parse("automatic").is_none());
    }
}
