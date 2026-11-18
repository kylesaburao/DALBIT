//! The hall table's names (`data/hall_pieces.json`, [`super::table`]): each class's id ([`ClassId`]), a plant's kind
//! ([`PlantKind`]), a light's kind ([`LightKind`]), a keep-out's name ([`KeepId`]) and a piece's element key
//! ([`HallKey`]: `hall.<group>` or `hall.<group>.<sub>` as the page's `perKey` gives them, or the facade's
//! `junction.<group>.<face>`; `docs/detail-notes/66/hall-park.md` section 9).
//!
//! Each name's text is defined once, here or in the module whose constant it is; the loader parses the table's text
//! into these types and nothing else reads the text. A piece's shape is the facade table's
//! ([`super::super::junction::keys::PieceShape`]) and a face is J's ([`Face`]).

use super::super::junction::keys::{Face, JunctionKey};
use super::super::junction::lights::{PARK_SOFFIT_KIND, SOFFIT_KIND};
use super::super::park::lights::{BOLLARD_KIND, UPLIGHT_KIND};
use super::lights::LIFT_CAR_KIND;
use super::pond::POND_KIND;
use crate::game::garden_fit::{LANTERN_KIND, STEP_KIND};
use crate::names::named_enum;
use crate::{FacadeError, Result};

named_enum! {
    /// A class of the table, in the table's order (`classes`).
    pub enum ClassId {
        /// A column's light board-marked band.
        Column => "column",
        /// A column's dark board-marked band.
        ColumnDark => "columnd",
        /// A column's metal ring.
        ColumnRing => "colring",
        /// A column's oak collar.
        Collar => "collar",
        /// A column's stone.
        ColumnPad => "colpad",
        /// A cross beam.
        CrossBeam => "xbeam",
        /// A hall floor slab.
        Floor => "floor",
        /// A floor course.
        Course => "course",
        /// A floor crossing.
        Crossing => "crossing",
        /// A floor border.
        Border => "border",
        /// A kerb fill.
        KerbFill => "kerbfill",
        /// A corner stone.
        CornerStone => "cornerstone",
        /// A door court.
        Court => "court",
        /// A door stone.
        Apron => "apron",
        /// A corner hedge bed.
        CornerBed => "cornerbed",
        /// A deck frame.
        Deck => "deck",
        /// Deck boards.
        Board => "board",
        /// A hanger rod.
        Rod => "rod",
        /// A guard pane.
        Guard => "guard",
        /// A guard rail.
        Rail => "rail",
        /// A steel guard post where a bridge meets its head.
        GuardPost => "guardpost",
        /// A stair tread.
        Tread => "tread",
        /// A stair landing.
        Landing => "landing",
        /// A lift shaft post.
        ShaftPost => "shaftpost",
        /// A lift shaft ring.
        ShaftRing => "shaftring",
        /// A lift shaft pane.
        ShaftGlass => "shaftglass",
        /// A lift cab piece.
        Cab => "cab",
        /// A lift cab's ceiling panel.
        CabLight => "cablight",
        /// A lift door leaf.
        LiftLeaf => "liftleaf",
        /// The tower's stone.
        TowerPad => "towerpad",
        /// A balcony door's jamb block.
        Jamb => "jamb",
        /// A balcony door's sill.
        Sill => "sill",
        /// A lantern hung under a bridge.
        HungLantern => "hunglantern",
        /// A hung lantern's cap or foot.
        HungCap => "hungcap",
        /// A sub-mullion at a balcony.
        FacadeSub => "fsub",
        /// A lawn.
        Lawn => "lawn",
        /// A planted bed.
        Moss => "moss",
        /// A bed edge.
        BedEdge => "bededge",
        /// The pond's floor.
        PondFloor => "pondfloor",
        /// The pond's water.
        Water => "water",
        /// The pond's rim.
        PondRim => "pondrim",
        /// The pond's island.
        Island => "island",
        /// A stepping stone.
        Stone => "stone",
        /// The maru deck.
        Maru => "maru",
        /// A pyeongsang.
        Pyeongsang => "pyeong",
        /// A cushion.
        Cushion => "cushion",
        /// A stone bench.
        Bench => "bench",
        /// A floor lantern.
        Lantern => "lantern",
        /// A lantern's cap or foot.
        LanternCap => "lanterncap",
        /// A bollard.
        Bollard => "bollard",
        /// A bollard's lamp.
        BollardHead => "bollardhead",
        /// An uplight.
        Uplight => "uplight",
    }
}

named_enum! {
    /// A planting placement's kind (`plantKinds`).
    pub enum PlantKind {
        /// A pine.
        Pine => "pine",
        /// A zelkova.
        Zelkova => "zelkova",
        /// A maple.
        Maple => "maple",
        /// A low maple.
        LowMaple => "lowmaple",
        /// A bamboo clump.
        Bamboo => "bamboo",
        /// An azalea.
        Azalea => "azalea",
        /// A hedge shrub.
        Hedge => "hedge",
        /// A rock group.
        Rock => "rock",
        /// A fern.
        Fern => "fern",
    }
}

named_enum! {
    /// A light's `Kit.Light` kind, each named by the module that emits it (the table writes `kit:<kind>`; a park
    /// Soffit is the table's Soffit built as `game::light_face::kit_kind` says, and the pond's lights are
    /// [`super::pond`]'s).
    pub enum LightKind {
        /// Under the cross beams.
        Soffit => SOFFIT_KIND,
        /// Under the cross beams over the park, on the beam's side.
        ParkSoffit => PARK_SOFFIT_KIND,
        /// At a column's foot and under a tall tree.
        GardenUplight => UPLIGHT_KIND,
        /// In a bollard's lamp.
        GardenBollard => BOLLARD_KIND,
        /// In a floor lantern and under a bridge.
        GardenLantern => LANTERN_KIND,
        /// Under a stair landing and at the pond's rim.
        GardenStep => STEP_KIND,
        /// In a lift cab's ceiling panel.
        LiftCar => LIFT_CAR_KIND,
        /// On the ring over the pond.
        GardenPond => POND_KIND,
    }
}

named_enum! {
    /// A keep-out of the table (`keep`, section 9).
    pub enum KeepId {
        /// MOONLIGHT's building.
        Plate => "plate",
        /// gust-room's steps on the west face.
        StepsW => "stepsW",
        /// gust-room's steps on the north face.
        StepsN => "stepsN",
        /// The 2.0 round the plate.
        Gap => "gap",
        /// The promenade, west.
        LaneW => "laneW",
        /// The promenade, north.
        LaneN => "laneN",
        /// The promenade, east.
        LaneE => "laneE",
        /// The promenade, south.
        LaneS => "laneS",
        /// The north bridge and its headroom.
        BridgeN => "bridgeN",
        /// The south bridge and its headroom.
        BridgeS => "bridgeS",
        /// The lift and the stair round it.
        Tower => "tower",
        /// The walk round the tower's foot.
        TowerFoot => "towerfoot",
    }
}

named_enum! {
    /// An element key's group.
    pub enum Group {
        /// The floor and its joins.
        Floor => "floor",
        /// The park's ground, seats and planting.
        Park => "park",
        /// The columns.
        Columns => "columns",
        /// The cross beams.
        Beams => "beams",
        /// A bridge.
        Bridge => "bridge",
        /// A balcony.
        Balcony => "balcony",
        /// The lift and its stair.
        Tower => "tower",
        /// The light fittings.
        Lights => "lights",
    }
}

named_enum! {
    /// A key's place that is not one of J's faces.
    pub enum Place {
        /// The pond.
        Pond => "pond",
        /// Round the columns.
        Columns => "columns",
        /// Under the trees.
        Trees => "trees",
        /// Along the promenade.
        Promenade => "promenade",
    }
}

/// A key's last name: one of J's faces or a [`Place`].
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Sub {
    /// A face.
    Face(Face),
    /// A place.
    Place(Place),
}

impl Sub {
    /// Every sub, faces first in their edge order.
    #[must_use]
    pub fn all() -> Vec<Self> {
        Face::ALL
            .iter()
            .map(|f| Self::Face(*f))
            .chain(Place::ALL.iter().map(|p| Self::Place(*p)))
            .collect()
    }

    fn parse(text: &str) -> Result<Self> {
        Face::from_key(text)
            .map(Self::Face)
            .or_else(|| Place::from_key(text).map(Self::Place))
            .ok_or_else(|| unknown(text))
    }
}

impl std::fmt::Display for Sub {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Face(face) => face.fmt(f),
            Self::Place(place) => place.fmt(f),
        }
    }
}

/// The hall's element keys' root.
const ROOT: &str = "hall";
/// The facade's element keys' root (`fsub`'s rows join the facade's elements).
const FACADE_ROOT: &str = "junction";
/// The separator between an element key's names.
const SEP: char = '.';

/// A piece's element key.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum HallKey {
    /// `hall.<group>` or `hall.<group>.<sub>`.
    Hall {
        /// The group.
        group: Group,
        /// The face or place, if any.
        sub: Option<Sub>,
    },
    /// One of the facade's elements, `junction.<group>.<face>`.
    Facade(JunctionKey),
}

fn unknown(text: &str) -> FacadeError {
    FacadeError::UnknownKey {
        table: stringify!(HallKey),
        key: text.to_owned(),
    }
}

impl HallKey {
    /// The key written `text`.
    pub fn parse(text: &str) -> Result<Self> {
        let mut names = text.split(SEP);
        match names.next() {
            Some(ROOT) => {}
            Some(FACADE_ROOT) => return Ok(Self::Facade(JunctionKey::parse(text)?)),
            _ => return Err(unknown(text)),
        }
        let group = Group::parse(names.next().ok_or_else(|| unknown(text))?)?;
        let sub = names.next().map(Sub::parse).transpose()?;
        if names.next().is_some() {
            return Err(unknown(text));
        }
        Ok(Self::Hall { group, sub })
    }

    /// Its group, `None` for a facade key.
    #[must_use]
    pub fn group(self) -> Option<Group> {
        match self {
            Self::Hall { group, .. } => Some(group),
            Self::Facade(_) => None,
        }
    }
}

impl std::fmt::Display for HallKey {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Hall { group, sub: None } => write!(f, "{ROOT}{SEP}{group}"),
            Self::Hall { group, sub: Some(sub) } => write!(f, "{ROOT}{SEP}{group}{SEP}{sub}"),
            Self::Facade(key) => key.fmt(f),
        }
    }
}
