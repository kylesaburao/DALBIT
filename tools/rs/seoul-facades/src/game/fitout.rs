//! The fit-out (brief 64 items 32 and 36): each tower floor's furniture, fittings, lights and signs, one package per
//! floor, each in its own file and folder. Its contract:
//!
//! - **Packages:** [`gust_lobby`] (GUST's Lobby), [`needle_lobby`] (NEEDLE's Lobby), [`needle_sky`] (NEEDLE's
//!   SkyFloor), [`skygate_lobby`] (SKY GATE's Lobby) and [`skygate_sky`] (SKY GATE's SkyFloor, LegPark1 and 2 and
//!   LegTerrace1 to 6). GUST's sky storey is MOONLIGHT's, so no package fits it out. Each package is one [`Package`]
//!   in [`PACKAGES`]: its tower, its stops, its hall walk's waypoints and its build. After the skeleton a package edits
//!   only its own file and folder; [`fitout`] is the one merge point (`run::tower`, after the detail pass).
//! - **Elements:** a package's rows, lights and signs go only in `Fitout` elements of its own tower at its own stops,
//!   `towers.<Tower>.fitout.<stop>.<zone>.<n>` ([`Stop::element`]): `stop` a [`Stop`]'s index, `zone` and `n` the
//!   package's (a zone, and an element within it). [`fitout`] refuses any other element. Each element is its own
//!   Atomic Model in the tower's container, named by [`model_name`] (`Fitout-SkyFloor-7-3`). The stop's own Model is a
//!   lobby element, which the pages write after every fit-out element (ids order as text, and a parent Model must be
//!   an earlier row), so no fit-out Model sits inside it.
//! - **Inputs** ([`FitoutInputs`]): the tower, its placement, the ground level (read-only: its stop volumes and walks
//!   as keep-outs, reserved first, `docs/ops/rules.md` "Construction architecture"; its door leaves, heads and ways)
//!   and the places it keeps, the shared pieces' house values, and every package's own Kit values.
//! - **Package values:** each package reads its own Kit values ([`Package::read`]) into a values struct in its own
//!   file; the run reads every package's once ([`PackageValues::read`]) and folds their fingerprint into its Kit
//!   fingerprint, and a package takes its own back by its name ([`PackageValues::of`]). A package that reads none
//!   registers [`no_values`].
//! - **Hall walks:** the street lobby's primary walk runs from the street entrance through its lobby package's
//!   [`Package::hall_via`] waypoints to the lift hall's mouth (`game::ground`'s hall, [`hall_via`]); with none it is
//!   the straight line. Each waypoint is a point of the tower's study frame (x, z), placed as the hall's own points
//!   are.
//! - **Pieces:** shared furniture comes from [`pieces`]; a piece one package alone uses stays in that package.

pub mod gust_lobby;
pub mod needle_lobby;
pub mod needle_sky;
pub mod pieces;
pub mod skygate_lobby;
pub mod skygate_sky;

use std::any::Any;
use std::collections::BTreeMap;

use cache::{Fingerprint, FingerprintBuilder};
use kit::{Kit, KitError};
use seoul_core::facts::tower_key::TowerKey;

use crate::game::GameOut;
use crate::game::elements::{ElementError, Floor, Kind, Slot};
use crate::game::ground::places::Places;
use crate::game::ground::{Ground, StopVolume, Walk};
use crate::lower::Placement;
use crate::names::{ElementId, ElementKind, ElementPart};
use crate::study::Tower;
use crate::{FacadeError, Result};
use pieces::PieceValues;

/// A fit-out Model's name's first part ([`model_name`]).
pub const MODEL_PREFIX: &str = "Fitout";
/// The separator of a fit-out Model's name's parts (the element Models' `NAME_SEP`).
const NAME_SEP: char = crate::game::elements::models::NAME_SEP;
/// The table a package's values are looked up in ([`PackageValues::own`]'s error).
const VALUES_TABLE: &str = "PackageValues";
/// The fingerprint domain of the packages' Kit values.
const VALUES_DOMAIN: &str = "seoul-facades.game.fitout.values";

/// One package's Kit values: its own values struct, which only it downcasts ([`PackageValues::of`]).
pub type Values = Box<dyn Any + Send + Sync>;

/// A package's Kit values with the fingerprint of the text they were read from.
pub type ReadValues = std::result::Result<(Values, Fingerprint), KitError>;

/// A lift stop a package fits out: its index is a fit-out element's `b`.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Stop {
    /// The street lobby.
    Lobby = 0,
    /// The sky floor.
    SkyFloor = 1,
    /// SKY GATE's -x leg's door onto the park.
    LegPark1 = 2,
    /// SKY GATE's +x leg's door onto the park.
    LegPark2 = 3,
    /// SKY GATE's leg terraces, lowest first.
    LegTerrace1 = 4,
    /// See [`Stop::LegTerrace1`].
    LegTerrace2 = 5,
    /// See [`Stop::LegTerrace1`].
    LegTerrace3 = 6,
    /// See [`Stop::LegTerrace1`].
    LegTerrace4 = 7,
    /// See [`Stop::LegTerrace1`].
    LegTerrace5 = 8,
    /// See [`Stop::LegTerrace1`].
    LegTerrace6 = 9,
}

impl Stop {
    /// Every stop, in index order.
    pub const ALL: [Self; 10] = [
        Self::Lobby,
        Self::SkyFloor,
        Self::LegPark1,
        Self::LegPark2,
        Self::LegTerrace1,
        Self::LegTerrace2,
        Self::LegTerrace3,
        Self::LegTerrace4,
        Self::LegTerrace5,
        Self::LegTerrace6,
    ];

    /// Its index: a fit-out element's `b`.
    pub const fn index(self) -> u32 {
        self as u32
    }

    /// The stop of index `b`, if any.
    pub fn of_index(b: u32) -> Option<Self> {
        usize::try_from(b).ok().and_then(|i| Self::ALL.get(i)).copied()
    }

    /// Its lift stop's floor, whose key names its Model.
    pub const fn floor(self) -> Floor {
        match self {
            Self::Lobby => Floor::Lobby,
            Self::SkyFloor => Floor::SkyFloor,
            Self::LegPark1 => Floor::LegPark1,
            Self::LegPark2 => Floor::LegPark2,
            Self::LegTerrace1 => Floor::LegTerrace1,
            Self::LegTerrace2 => Floor::LegTerrace2,
            Self::LegTerrace3 => Floor::LegTerrace3,
            Self::LegTerrace4 => Floor::LegTerrace4,
            Self::LegTerrace5 => Floor::LegTerrace5,
            Self::LegTerrace6 => Floor::LegTerrace6,
        }
    }

    /// The fit-out element of `tower` at this stop, zone `zone` and element `n` within it.
    pub const fn element(self, tower: TowerKey, zone: u32, n: u32) -> ElementId {
        ElementId::new(tower, ElementKind::Fitout, self.index(), zone, n)
    }
}

/// What a fit-out package reads: one tower after its ground level and its earlier game packages.
#[derive(Clone, Copy)]
pub struct FitoutInputs<'a> {
    /// The tower as the study built it.
    pub t: &'a Tower,
    /// The tower's placement: the study's frame in plan.
    pub place: &'a Placement,
    /// Each stop's reserved volume (`game::ground`): what the package furnishes around, never inside.
    pub stops: &'a [StopVolume],
    /// The ground level's walks, each at its clear width (the street lobby's primary walk through its waypoints,
    /// [`hall_via`]): kept clear first.
    pub walks: &'a [Walk],
    /// The shared pieces' house values.
    pub pieces: &'a PieceValues,
    /// The ground level, read-only: its door leaves, heads, ways and the rest the walks and keep-outs need.
    pub ground: &'a Ground,
    /// The places the ground level keeps from today's tower (the heads Below lands).
    pub places: &'a Places,
    /// Every package's Kit values; a package takes its own ([`PackageValues::of`]).
    pub values: &'a PackageValues,
}

/// Every package's Kit values by its name, read once a run ([`PackageValues::read`]).
pub struct PackageValues {
    /// Each package's values, by its name.
    by_name: BTreeMap<&'static str, Values>,
}

impl PackageValues {
    /// Every package's values, read from `kit`, with the fingerprint of all their text.
    pub fn read(kit: &Kit) -> std::result::Result<(Self, Fingerprint), KitError> {
        let mut by_name = BTreeMap::new();
        let mut print = FingerprintBuilder::new(VALUES_DOMAIN);
        for package in &PACKAGES {
            let (values, fp) = (package.read)(kit)?;
            print = print.str(package.name).fingerprint(&fp);
            by_name.insert(package.name, values);
        }
        Ok((Self { by_name }, print.finish()))
    }

    /// The values of the package named `package`, if it has values of type `T`.
    pub fn of<T: Any>(&self, package: &str) -> Option<&T> {
        self.by_name.get(package).and_then(|v| (**v).downcast_ref::<T>())
    }

    /// The values of the package named `package`, of type `T`; [`FacadeError::UnknownKey`] when it has none of that
    /// type.
    pub fn own<T: Any>(&self, package: &str) -> Result<&T> {
        self.of(package).ok_or_else(|| FacadeError::UnknownKey {
            table: VALUES_TABLE,
            key: package.to_owned(),
        })
    }
}

/// The values of a package that reads none from Kit.
pub fn no_values(_kit: &Kit) -> ReadValues {
    Ok((Box::new(()), FingerprintBuilder::new(VALUES_DOMAIN).finish()))
}

/// One package's registration.
#[derive(Clone, Copy)]
pub struct Package {
    /// Its name (its file's).
    pub name: &'static str,
    /// Its tower.
    pub tower: TowerKey,
    /// The stops it fits out.
    pub stops: &'static [Stop],
    /// The street lobby's primary walk's waypoints between the entrance and the lift hall's mouth, in the tower's study
    /// frame (x, z); empty for the straight line, and for a package without the street lobby.
    pub hall_via: &'static [[f64; 2]],
    /// Reads its Kit values ([`no_values`] for none).
    pub read: fn(&Kit) -> ReadValues,
    /// Its rows, lights and signs by element.
    pub build: fn(&FitoutInputs<'_>) -> Result<GameOut>,
}

/// Every package.
pub const PACKAGES: [Package; 5] = [
    gust_lobby::PACKAGE,
    needle_lobby::PACKAGE,
    needle_sky::PACKAGE,
    skygate_lobby::PACKAGE,
    skygate_sky::PACKAGE,
];

/// The fit-out of the inputs' tower: each of its packages' output, in [`PACKAGES`] order, each checked to lie in its
/// own stops' `Fitout` elements.
pub fn fitout(inputs: &FitoutInputs<'_>) -> Result<GameOut> {
    let mut out = GameOut::default();
    for package in PACKAGES.iter().filter(|p| p.tower == inputs.place.tower) {
        let made = (package.build)(inputs)?;
        let ids = made.rows.keys().chain(made.lights.keys()).chain(made.signs.keys());
        for id in ids {
            if !owns(package, id) {
                return Err(ElementError::FitoutElement {
                    package: package.name,
                    element: *id,
                }
                .into());
            }
        }
        out.merge(made);
    }
    Ok(out)
}

/// Whether `id` is a `Fitout` element of `package`'s tower at one of its stops.
fn owns(package: &Package, id: &ElementId) -> bool {
    let ElementPart::Element { kind, b, .. } = id.part else {
        return false;
    };
    id.tower == package.tower
        && kind == ElementKind::Fitout
        && Stop::of_index(b).is_some_and(|stop| package.stops.contains(&stop))
}

/// The street lobby's primary walk's waypoints in `tower` (its lobby package's [`Package::hall_via`]).
pub fn hall_via(tower: TowerKey) -> &'static [[f64; 2]] {
    PACKAGES
        .iter()
        .find(|p| p.tower == tower && p.stops.contains(&Stop::Lobby))
        .map_or(&[], |p| p.hall_via)
}

/// The Model name of fit-out slot `slot`: [`MODEL_PREFIX`], its stop's floor, its zone and its element within the zone,
/// joined by the element Models' separator (`Fitout-SkyFloor-7-3`). A slot of another kind, or whose `b` is no
/// [`Stop`], is an error.
pub fn model_name(slot: &Slot) -> Result<String> {
    let stop = Stop::of_index(slot.b)
        .filter(|_| slot.kind == Kind::Fitout)
        .ok_or(ElementError::FitoutStop(*slot))?;
    let sep = NAME_SEP;
    Ok(format!(
        "{MODEL_PREFIX}{sep}{}{sep}{}{sep}{}",
        stop.floor().as_str(),
        slot.f,
        slot.t
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_stops_index_is_its_place_and_reads_back() {
        for (i, stop) in Stop::ALL.iter().enumerate() {
            assert_eq!(usize::try_from(stop.index()).ok(), Some(i));
            assert_eq!(Stop::of_index(stop.index()), Some(*stop));
        }
        assert_eq!(Stop::of_index(u32::try_from(Stop::ALL.len()).unwrap_or(u32::MAX)), None);
    }

    #[test]
    fn a_fitout_model_is_named_by_its_stop_zone_and_element() {
        let id = Stop::SkyFloor.element(TowerKey::Needle, 7, 3);
        assert_eq!(id.to_string(), "towers.Needle.fitout.1.7.3");
        assert_eq!(id.to_string().parse::<ElementId>(), Ok(id));
        assert_eq!(model_name(&Slot::of_id(&id)).as_deref(), Ok("Fitout-SkyFloor-7-3"));
        let bad = Slot {
            b: u32::try_from(Stop::ALL.len()).unwrap_or(u32::MAX),
            ..Slot::of_id(&id)
        };
        assert!(model_name(&bad).is_err());
    }

    #[test]
    fn each_tower_has_one_street_lobby_package_and_no_stop_twice() {
        for tower in TowerKey::ALL {
            let mine: Vec<&Package> = PACKAGES.iter().filter(|p| p.tower == tower).collect();
            let mut stops: Vec<Stop> = mine.iter().flat_map(|p| p.stops.iter().copied()).collect();
            let all = stops.len();
            stops.sort();
            stops.dedup();
            assert_eq!(stops.len(), all, "{tower:?}: a stop in two packages");
            assert_eq!(
                mine.iter().filter(|p| p.stops.contains(&Stop::Lobby)).count(),
                1,
                "{tower:?}'s street lobby"
            );
        }
    }

    #[test]
    fn a_package_owns_only_its_own_stops_fitout_elements() {
        let gust = &gust_lobby::PACKAGE;
        assert!(owns(gust, &Stop::Lobby.element(TowerKey::Gust, 0, 0)));
        assert!(!owns(gust, &Stop::SkyFloor.element(TowerKey::Gust, 0, 0)));
        assert!(!owns(gust, &Stop::Lobby.element(TowerKey::Needle, 0, 0)));
        assert!(!owns(
            gust,
            &ElementId::new(TowerKey::Gust, ElementKind::Lobby, 0, 0, 0)
        ));
        assert!(!owns(gust, &ElementId::container(TowerKey::Gust)));
    }
}
