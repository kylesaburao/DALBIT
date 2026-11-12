//! Element ids (the plan's section 3): an element is one tower's slice (block or segment `b`, face `f`, tier `t`) or one
//! named assembly, with the id `towers.<tower>.<kind>.<b>.<f>.<t>`, `<tower>` being the tower's [`TowerKey::key`]. The
//! id keys the element's fingerprint and its cache entry, so it is stable across runs.

use std::fmt;
use std::str::FromStr;

use seoul_core::facts::tower_key::TowerKey;

use super::named_enum;
use crate::FacadeError;

/// Every element id's first part.
pub const ELEMENT_ROOT: &str = "towers";
/// The separator between an id's parts.
pub const ELEMENT_SEP: char = '.';
/// The parts of an id: the root, the tower, the kind and the three indices.
const ELEMENT_PARTS: usize = 6;

named_enum! {
    /// What an element is: a facade slice or one of the named assemblies.
    pub enum ElementKind {
        /// One block's or segment's face over one tier.
        Slice => "slice",
        /// One side of the base collar (0 to 130).
        Collar => "collar",
        /// One band ring.
        Band => "band",
        /// One crown tier.
        Crown => "crown",
        /// One terrace.
        Terrace => "terrace",
        /// One zone of SKY GATE's park.
        Park => "park",
        /// One panel of the ceiling painting.
        Ceiling => "ceiling",
        /// One lift lobby.
        Lobby => "lobby",
    }
}

/// An element's id: `towers.<tower>.<kind>.<b>.<f>.<t>`, its `Display` form; `FromStr` reads it back.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
pub struct ElementId {
    /// The tower.
    pub tower: TowerKey,
    /// The kind.
    pub kind: ElementKind,
    /// The block or segment (or the assembly's index).
    pub b: u32,
    /// The face.
    pub f: u32,
    /// The tier.
    pub t: u32,
}

impl fmt::Display for ElementId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let sep = ELEMENT_SEP;
        write!(
            f,
            "{ELEMENT_ROOT}{sep}{}{sep}{}{sep}{}{sep}{}{sep}{}",
            self.tower.key(),
            self.kind,
            self.b,
            self.f,
            self.t
        )
    }
}

impl FromStr for ElementId {
    type Err = FacadeError;

    fn from_str(text: &str) -> Result<Self, Self::Err> {
        let bad = || FacadeError::ElementId(text.to_owned());
        let parts: Vec<&str> = text.split(ELEMENT_SEP).collect();
        let [root, tower, kind, b, f, t] = <[&str; ELEMENT_PARTS]>::try_from(parts).map_err(|_| bad())?;
        if root != ELEMENT_ROOT {
            return Err(bad());
        }
        let index = |part: &str| -> Result<u32, FacadeError> {
            // Only the canonical decimal form, so every id has one text.
            let value: u32 = part.parse().map_err(|_| bad())?;
            if value.to_string() == part {
                Ok(value)
            } else {
                Err(bad())
            }
        };
        Ok(Self {
            tower: TowerKey::from_key(tower).ok_or_else(bad)?,
            kind: ElementKind::from_key(kind).ok_or_else(bad)?,
            b: index(b)?,
            f: index(f)?,
            t: index(t)?,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_id_reads_back() {
        let id = ElementId {
            tower: TowerKey::Gust,
            kind: ElementKind::Slice,
            b: 2,
            f: 5,
            t: 11,
        };
        assert_eq!(id.to_string(), "towers.Gust.slice.2.5.11");
        assert_eq!(id.to_string().parse::<ElementId>(), Ok(id));
    }

    #[test]
    fn a_malformed_id_is_an_error() {
        for text in [
            "",
            "towers.Gust.slice.2.5",
            "tower.Gust.slice.2.5.1",
            "towers.generic.slice.0.0.0",
            "towers.gust.slice.0.0.0",
            "towers.Gust.wall.0.0.0",
            "towers.Gust.slice.01.0.0",
            "towers.Gust.slice.0.0.0.0",
            "towers.Gust.slice.-1.0.0",
        ] {
            assert_eq!(
                text.parse::<ElementId>(),
                Err(FacadeError::ElementId(text.to_owned())),
                "{text}"
            );
        }
    }
}
