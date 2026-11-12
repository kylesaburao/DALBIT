//! Element ids (the plan's section 3): an element is one tower's slice (block or segment `b`, face `f`, tier `t`) or one
//! named assembly, with the id `towers.<tower>.<kind>.<b>.<f>.<t>`, `<tower>` being the tower's [`TowerKey::key`]; the
//! tower's container Model, which every other element's Model sits in, is the element `towers.<tower>`, with no kind;
//! one show run (its played line pieces, in its own Model) is the element `towers.<tower>.show.<role>.<n>`.
//! The id keys the element's fingerprint and its cache entry, so it is stable across runs, and each id has one text.
//!
//! Page assembly (`seoul_core::assemble`) writes elements in the order of their `seoul_core` ids, which order as
//! strings, and a parent Model must come before its children; [`ElementId::rows_id`] keeps an id's text whole after a
//! fixed prefix, so a tower's container, whose text is a prefix of each of its elements', comes first.

use std::fmt;
use std::str::FromStr;

use seoul_core::facts::tower_key::TowerKey;

use super::named_enum;
use crate::FacadeError;

/// Every element id's first part.
pub const ELEMENT_ROOT: &str = "towers";
/// The separator between an id's parts.
pub const ELEMENT_SEP: char = '.';
/// The parts of an element's id: the root, the tower, the kind and the three indices.
const ELEMENT_PARTS: usize = 6;
/// The parts of a container's id: the root and the tower.
const CONTAINER_PARTS: usize = 2;
/// The parts of a show run's id: the root, the tower, [`SHOW_KIND`], the role and the run's number.
const SHOW_PARTS: usize = 5;
/// A show run's id's third part, where an element's kind stands.
pub const SHOW_KIND: &str = "show";
/// The string attribute on each element's Model holding its Elements table id ([`ElementId::rows_id`]'s text), by which
/// the deploy driver finds the element's Model in the place.
pub const ATTR_ELEMENT_ID: &str = "ElementId";

named_enum! {
    /// A show line's role (`seoul_towerkit_values.py`'s `SHOW_ROLES`, in its order).
    pub enum ShowRole {
        /// The cool line along an eave's lifted lip (`SHOW_EAVE`).
        Eave => "eave_line",
        /// The cool line up a chamfer (`SHOW_CHAMFER`).
        Chamfer => "chamfer_line",
    }
}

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
        /// One block of 60 by 60 tiles of the ceiling painting, or its seams.
        Ceiling => "ceiling",
        /// One lift lobby.
        Lobby => "lobby",
        /// The decor rows of an envelope element's face and tier.
        Detail => "detail",
        /// NEEDLE's fins and the drum-side fin's foot.
        Fin => "fin",
        /// GUST's junction storey and its roof.
        Junction => "junction",
        /// A seal.
        Seal => "seal",
        /// The lit rooms behind one glass face.
        Rooms => "rooms",
        /// The garden rows the game adds to SKY GATE's park (treads, cheeks, guard ends, Seats, light carriers).
        Garden => "garden",
        /// One class of the drum-side interface band's rows (`ground::interface`, the plan's section 8 item 4).
        Interface => "interface",
        /// The window detail the game adds on a glass face (`game::glazing`).
        Glazing => "glazing",
        /// The garden detail the game adds to a park or a terrace (`game::garden_fit`).
        GardenFit => "garden_fit",
        /// The physical trims the game adds on the envelope (`game::trim`).
        Trim => "trim",
        /// One zone of a lift stop's fit-out (`game::fitout`): `b` the stop, `f` the zone, `t` the zone's element.
        Fitout => "fitout",
    }
}

/// What within its tower an element is.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
pub enum ElementPart {
    /// The tower's container: `towers.<tower>`. It orders before every element of its tower.
    Container,
    /// An element of a kind: `towers.<tower>.<kind>.<b>.<f>.<t>`.
    Element {
        /// The kind.
        kind: ElementKind,
        /// The block or segment (or the assembly's index).
        b: u32,
        /// The face.
        f: u32,
        /// The tier.
        t: u32,
    },
    /// A show run: `towers.<tower>.show.<role>.<n>`, `n` its number within its tower and role (its run id's).
    ShowRun {
        /// The role.
        role: ShowRole,
        /// The run's number.
        n: u32,
    },
}

/// An element's id, its `Display` form one of the module's two shapes; `FromStr` reads it back.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
pub struct ElementId {
    /// The tower.
    pub tower: TowerKey,
    /// The container or an element of a kind.
    pub part: ElementPart,
}

impl ElementId {
    /// The id of `tower`'s container.
    pub const fn container(tower: TowerKey) -> Self {
        Self {
            tower,
            part: ElementPart::Container,
        }
    }

    /// The id of `tower`'s element of `kind` at `b`, `f` and `t`.
    pub const fn new(tower: TowerKey, kind: ElementKind, b: u32, f: u32, t: u32) -> Self {
        Self {
            tower,
            part: ElementPart::Element { kind, b, f, t },
        }
    }

    /// The id of `tower`'s show run `n` of `role`.
    pub const fn show_run(tower: TowerKey, role: ShowRole, n: u32) -> Self {
        Self {
            tower,
            part: ElementPart::ShowRun { role, n },
        }
    }

    /// Its kind; `None` for a container or a show run.
    pub const fn kind(&self) -> Option<ElementKind> {
        match self.part {
            ElementPart::Container | ElementPart::ShowRun { .. } => None,
            ElementPart::Element { kind, .. } => Some(kind),
        }
    }

    /// Its `seoul_core` element id, `seoul.<section>.<node_kind>.<text>`, `<text>` this id's own text whole: the run
    /// names the section and the node kind its elements are written under.
    pub fn rows_id(&self, section: &str, node_kind: &str) -> seoul_core::error::Result<seoul_core::ElementId> {
        seoul_core::ElementId::of(section, node_kind, &self.to_string())
    }
}

impl fmt::Display for ElementId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let sep = ELEMENT_SEP;
        write!(f, "{ELEMENT_ROOT}{sep}{}", self.tower.key())?;
        match self.part {
            ElementPart::Container => Ok(()),
            ElementPart::Element { kind, b, f: face, t } => write!(f, "{sep}{kind}{sep}{b}{sep}{face}{sep}{t}"),
            ElementPart::ShowRun { role, n } => write!(f, "{sep}{SHOW_KIND}{sep}{role}{sep}{n}"),
        }
    }
}

impl FromStr for ElementId {
    type Err = FacadeError;

    fn from_str(text: &str) -> Result<Self, Self::Err> {
        let bad = || FacadeError::ElementId(text.to_owned());
        let parts: Vec<&str> = text.split(ELEMENT_SEP).collect();
        let (root, tower) = match parts.as_slice() {
            [root, tower, ..] => (*root, TowerKey::from_key(tower).ok_or_else(bad)?),
            _ => return Err(bad()),
        };
        if root != ELEMENT_ROOT {
            return Err(bad());
        }
        if parts.len() == CONTAINER_PARTS {
            return Ok(Self::container(tower));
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
        if parts.len() == SHOW_PARTS {
            let [_, _, show, role, n] = <[&str; SHOW_PARTS]>::try_from(parts).map_err(|_| bad())?;
            if show != SHOW_KIND {
                return Err(bad());
            }
            return Ok(Self::show_run(
                tower,
                ShowRole::from_key(role).ok_or_else(bad)?,
                index(n)?,
            ));
        }
        let [_, _, kind, b, f, t] = <[&str; ELEMENT_PARTS]>::try_from(parts).map_err(|_| bad())?;
        let kind = ElementKind::from_key(kind).ok_or_else(bad)?;
        Ok(Self::new(tower, kind, index(b)?, index(f)?, index(t)?))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_id_reads_back() {
        let id = ElementId::new(TowerKey::Gust, ElementKind::Slice, 2, 5, 11);
        assert_eq!(id.to_string(), "towers.Gust.slice.2.5.11");
        assert_eq!(id.to_string().parse::<ElementId>(), Ok(id));
        let container = ElementId::container(TowerKey::SkyGate);
        assert_eq!(container.to_string(), "towers.SkyGate");
        assert_eq!(container.to_string().parse::<ElementId>(), Ok(container));
        let run = ElementId::show_run(TowerKey::Needle, ShowRole::Chamfer, 12);
        assert_eq!(run.to_string(), "towers.Needle.show.chamfer_line.12");
        assert_eq!(run.to_string().parse::<ElementId>(), Ok(run));
    }

    #[test]
    fn a_container_orders_before_its_towers_elements() {
        for tower in [TowerKey::Gust, TowerKey::Needle, TowerKey::SkyGate] {
            let container = ElementId::container(tower);
            let runs = ShowRole::ALL.iter().map(|role| ElementId::show_run(tower, *role, 1));
            for id in ElementKind::ALL
                .iter()
                .map(|kind| ElementId::new(tower, *kind, 0, 0, 0))
                .chain(runs)
            {
                assert!(container < id, "{container} after {id}");
                assert!(container.to_string() < id.to_string(), "{container} after {id} as text");
            }
        }
    }

    #[test]
    fn a_malformed_id_is_an_error() {
        for text in [
            "",
            "towers",
            "towers.Gust.slice",
            "towers.Gust.slice.2.5",
            "tower.Gust.slice.2.5.1",
            "towers.generic.slice.0.0.0",
            "towers.gust.slice.0.0.0",
            "towers.Gust.wall.0.0.0",
            "towers.Gust.slice.01.0.0",
            "towers.Gust.slice.0.0.0.0",
            "towers.Gust.slice.-1.0.0",
            "towers.Gust.show.eave_line",
            "towers.Gust.show.eave_line.01",
            "towers.Gust.show.rim_line.1",
            "towers.Gust.slice.eave_line.1",
        ] {
            assert_eq!(
                text.parse::<ElementId>(),
                Err(FacadeError::ElementId(text.to_owned())),
                "{text}"
            );
        }
    }
}
