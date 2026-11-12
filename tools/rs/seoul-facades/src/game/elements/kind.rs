//! What an element is ([`Kind`]), where it sits ([`Slot`]: tower, kind, block or segment, face, tier), how it streams
//! ([`Streaming`]) and its [`ElementId`].
//!
//! The kinds are the plan's section 3 assemblies plus the split its section 6 items 5 and 6 need: the envelope kinds
//! stream Persistent and their decor rows go to [`Kind::Detail`] (Atomic) at the same place, so no element mixes the
//! two streams. Each kind but the tower's container is its own [`ElementKind`]; the container is the tower's
//! [`ElementId::container`] ([`Slot::id`], and back by [`Slot::of_id`]).

use seoul_core::facts::tower_key::TowerKey;

use super::error::ElementError;
use crate::Result;
use crate::names::{ElementId, ElementKind, ElementPart, named_enum};

named_enum! {
    /// What an element is.
    pub enum Kind {
        /// The tower's container Model, which every other element's Model sits in.
        Tower => "tower",
        /// A block's or segment's face over one tier: its envelope (glass, piers, eaves, slabs).
        Slice => "slice",
        /// The decor of a Persistent kind's face and tier (lattice, mullions, louvres, brackets, blades, hanji, lines).
        Detail => "detail",
        /// The base collar (0 to 130).
        Collar => "collar",
        /// A joint band (eave, lip, rail).
        Band => "band",
        /// A crown: GUST's attic, NEEDLE's pagoda tiers and finial, SKY GATE's lintel.
        Crown => "crown",
        /// NEEDLE's fins and the drum-side fin's foot.
        Fin => "fin",
        /// GUST's junction storey and its roof.
        Junction => "junction",
        /// A terrace: GUST's setback gardens, SKY GATE's sky terraces.
        Terrace => "terrace",
        /// One section of SKY GATE's park.
        Park => "park",
        /// One block of 60 by 60 tiles of the ceiling painting, or its seams.
        Ceiling => "ceiling",
        /// The seal.
        Seal => "seal",
        /// The lit rooms behind one glass face.
        Rooms => "rooms",
        /// A lift stop's lobby.
        Lobby => "lobby",
        /// The garden rows the game adds to SKY GATE's park (treads, cheeks, guard ends, Seats, light carriers).
        Garden => "garden",
        /// One class of the drum-side interface band (`ground::interface`): today's landing geometry, stone and glass.
        Interface => "interface",
        /// The window detail the game adds on a glass face (`game::glazing`): decor.
        Glazing => "glazing",
        /// The garden detail the game adds to a park or a terrace (`game::garden_fit`): decor.
        GardenFit => "garden_fit",
        /// The physical trims the game adds on the envelope (`game::trim`): decor.
        Trim => "trim",
        /// One zone of a lift stop's fit-out (`game::fitout`): furniture, fittings and lights.
        Fitout => "fitout",
    }
}

/// A Model's streaming as the plan's section 6 item 6 sets it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum StreamMode {
    /// Always streamed in: the silhouette.
    Persistent,
    /// Streamed in and out whole.
    Atomic,
    /// Its children stream on their own: the tower's container.
    Nonatomic,
}

/// A Model's `LevelOfDetail`.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum LevelOfDetail {
    /// `StreamingMesh`: a low-detail mesh stands in while the model is streamed out.
    StreamingMesh,
}

/// A Model's streaming and level of detail.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Streaming {
    /// `ModelStreamingMode`.
    pub mode: StreamMode,
    /// `LevelOfDetail`, when set.
    pub lod: Option<LevelOfDetail>,
}

impl Kind {
    /// Its [`ElementKind`], or `None` for the tower's container.
    pub const fn element_kind(self) -> Option<ElementKind> {
        match self {
            Self::Slice => Some(ElementKind::Slice),
            Self::Collar => Some(ElementKind::Collar),
            Self::Band => Some(ElementKind::Band),
            Self::Crown => Some(ElementKind::Crown),
            Self::Terrace => Some(ElementKind::Terrace),
            Self::Park => Some(ElementKind::Park),
            Self::Ceiling => Some(ElementKind::Ceiling),
            Self::Lobby => Some(ElementKind::Lobby),
            Self::Detail => Some(ElementKind::Detail),
            Self::Fin => Some(ElementKind::Fin),
            Self::Junction => Some(ElementKind::Junction),
            Self::Seal => Some(ElementKind::Seal),
            Self::Rooms => Some(ElementKind::Rooms),
            Self::Garden => Some(ElementKind::Garden),
            Self::Interface => Some(ElementKind::Interface),
            Self::Glazing => Some(ElementKind::Glazing),
            Self::GardenFit => Some(ElementKind::GardenFit),
            Self::Trim => Some(ElementKind::Trim),
            Self::Fitout => Some(ElementKind::Fitout),
            Self::Tower => None,
        }
    }

    /// Its streaming (the plan's section 6 item 6): the container Nonatomic; the envelope Persistent, so the silhouette
    /// never streams out (slices, collar, bands, crowns, fins, junction, seal, the interface band), and the lobbies,
    /// whose paths the lifts read; the detail, rooms, terraces, park, garden, ceiling, glazing, garden fit, trim and
    /// fit-out Atomic with a StreamingMesh.
    pub const fn streaming(self) -> Streaming {
        let mode = match self {
            Self::Tower => StreamMode::Nonatomic,
            Self::Slice
            | Self::Collar
            | Self::Band
            | Self::Crown
            | Self::Fin
            | Self::Junction
            | Self::Seal
            | Self::Lobby
            | Self::Interface => StreamMode::Persistent,
            Self::Detail
            | Self::Rooms
            | Self::Terrace
            | Self::Park
            | Self::Garden
            | Self::Ceiling
            | Self::Glazing
            | Self::GardenFit
            | Self::Trim
            | Self::Fitout => StreamMode::Atomic,
        };
        let lod = match mode {
            StreamMode::Atomic => Some(LevelOfDetail::StreamingMesh),
            StreamMode::Persistent | StreamMode::Nonatomic => None,
        };
        Streaming { mode, lod }
    }
}

/// Where an element sits: its tower, kind and three indices (`b` the block, segment, course or assembly index, `f` the
/// face, `t` the tier; what each means per kind is in [`super`]).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Slot {
    /// The tower.
    pub tower: TowerKey,
    /// The kind.
    pub kind: Kind,
    /// The block, segment, course or assembly index.
    pub b: u32,
    /// The face.
    pub f: u32,
    /// The tier.
    pub t: u32,
}

impl Slot {
    /// The tower's container slot.
    pub const fn container(tower: TowerKey) -> Self {
        Self {
            tower,
            kind: Kind::Tower,
            b: 0,
            f: 0,
            t: 0,
        }
    }

    /// The element id: the kind's own [`ElementKind`] with the slot's indices, or the tower's container. A container
    /// slot with an index other than 0 is an error (the container has one id).
    pub fn id(&self) -> Result<ElementId> {
        match self.kind.element_kind() {
            Some(kind) => Ok(ElementId::new(self.tower, kind, self.b, self.f, self.t)),
            None if *self == Self::container(self.tower) => Ok(ElementId::container(self.tower)),
            None => Err(ElementError::Container(*self).into()),
        }
    }

    /// The slot an id stands for, the inverse of [`Slot::id`].
    pub fn of_id(id: &ElementId) -> Self {
        let ElementPart::Element { kind, b, f, t } = id.part else {
            return Self::container(id.tower);
        };
        let kind = match kind {
            ElementKind::Slice => Kind::Slice,
            ElementKind::Collar => Kind::Collar,
            ElementKind::Band => Kind::Band,
            ElementKind::Crown => Kind::Crown,
            ElementKind::Terrace => Kind::Terrace,
            ElementKind::Park => Kind::Park,
            ElementKind::Ceiling => Kind::Ceiling,
            ElementKind::Lobby => Kind::Lobby,
            ElementKind::Detail => Kind::Detail,
            ElementKind::Fin => Kind::Fin,
            ElementKind::Junction => Kind::Junction,
            ElementKind::Seal => Kind::Seal,
            ElementKind::Rooms => Kind::Rooms,
            ElementKind::Garden => Kind::Garden,
            ElementKind::Interface => Kind::Interface,
            ElementKind::Glazing => Kind::Glazing,
            ElementKind::GardenFit => Kind::GardenFit,
            ElementKind::Trim => Kind::Trim,
            ElementKind::Fitout => Kind::Fitout,
        };
        Self {
            tower: id.tower,
            kind,
            b,
            f,
            t,
        }
    }
}
