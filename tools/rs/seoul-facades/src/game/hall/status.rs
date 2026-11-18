//! Which of the table's rows are built now: the one place a class is switched on ([`status`]).
//!
//! A class's rows are built by one [`Package`], or not yet ([`Status::NotYet`]): declared in the table and loaded,
//! but making no part, no light and no Seat. The facade's sub-mullions at the balcony openings stand in the junction's
//! bay elements, so the junction package makes them (`game::junction::bays::hall_subs`, [`Status::Junction`]): one
//! writer an element. The user accepted v3 (brief 66 answer 21.29), so every class of it is
//! built but the cab's ceiling panel ([`ClassId::CabLight`]), which the lifts runtime's moving cab owns
//! ([`Status::RuntimeOwned`]); a class a
//! later version adds waits here until it is switched on. The corridor's deck classes stand both in the
//! tower and on the bridges and balconies, so the status reads a row's key as well as its class. A light or a Seat
//! takes its host piece's status.
//!
//! The match has no wildcard: a class added to [`ClassId`] must be given a status here.

use super::keys::{ClassId, Group, HallKey, PlantKind};

/// The part of the hall a built class belongs to (each its rows as the table has them, [`super::table_parts`]),
/// which decides the keep-outs its rows read (`keep::reads`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Package {
    /// The columns with their bands, rings, collars and stones, and the cross beams.
    Structure,
    /// The floor and its joins: slabs, courses, crossings, borders, kerb fills, corner stones, door courts and stones,
    /// and the corner beds on the courts.
    Floor,
    /// The bridges, their heads and the balconies: decks, boards, rods, guards, rails, guard posts, the doors' sills
    /// and jambs, and the bridges' hung lanterns.
    Corridor,
    /// The sub-mullions at the balcony openings, in the facade's elements: made by the junction package
    /// ([`Status::Junction`]), which asserts them clear of the keep-outs this package reads.
    Facade,
    /// The park's ground: lawns, beds and their edges, the pond and its stones.
    Ground,
    /// The benches, the maru, the pyeongsang and the cushions (their Seats are [`super::seats`]').
    Seats,
    /// The lanterns, bollards and uplights that carry the lights.
    Fittings,
    /// The glass lift tower and the stair round it.
    Tower,
}

/// Whether a row is built now.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Status {
    /// Built by the package.
    Built(Package),
    /// Declared but not built yet (module doc).
    NotYet,
    /// Built by the junction package in the facade's own elements, with the hall on (module doc); the hall makes none.
    Junction,
    /// Built at run time by the lifts runtime (brief 82's moving park lift cab); the hall makes no part or light for it.
    RuntimeOwned,
}

/// The status of a row of class `class` in the element `key` (module doc).
#[must_use]
pub fn status(class: ClassId, key: HallKey) -> Status {
    use ClassId as C;
    use Status::Built;
    match class {
        C::Column | C::ColumnDark | C::ColumnRing | C::Collar | C::ColumnPad | C::CrossBeam => {
            Built(Package::Structure)
        }
        C::Floor
        | C::Course
        | C::Crossing
        | C::Border
        | C::KerbFill
        | C::CornerStone
        | C::Court
        | C::Apron
        | C::CornerBed => Built(Package::Floor),
        C::Deck | C::Board | C::Rod | C::Guard | C::Rail => match key.group() {
            Some(Group::Tower) => Built(Package::Tower),
            _ => Built(Package::Corridor),
        },
        C::Jamb | C::Sill | C::HungLantern | C::HungCap | C::GuardPost => Built(Package::Corridor),
        C::FacadeSub => Status::Junction,
        C::Tread | C::Landing | C::ShaftPost | C::ShaftRing | C::ShaftGlass | C::Cab | C::LiftLeaf | C::TowerPad => {
            Built(Package::Tower)
        }
        // The moving cab's runtime builds its own ceiling panel and light (`docs/prompts/82-moving-park-lift.md` item 8).
        C::CabLight => Status::RuntimeOwned,
        C::Lawn | C::Moss | C::BedEdge | C::PondFloor | C::Water | C::PondRim | C::Island | C::Stone => {
            Built(Package::Ground)
        }
        C::Maru | C::Pyeongsang | C::Cushion | C::Bench => Built(Package::Seats),
        C::Lantern | C::LanternCap | C::Bollard | C::BollardHead | C::Uplight => Built(Package::Fittings),
    }
}

/// How a planting kind is built ([`super::planting`]): the kinds whose constructor `plantKinds[kind].as` names takes a
/// placement's foot, height and spread through it; the pine, the maple, the low maple and the bamboo clump, which the
/// crate lays only from the study's blobs, from the page's own drawing of them ([`super::plants`]).
#[must_use]
pub fn plant_status(kind: PlantKind) -> PlantStatus {
    use PlantKind as K;
    match kind {
        K::Azalea => PlantStatus::Built(PlantBuild::Lens),
        K::Hedge | K::Fern => PlantStatus::Built(PlantBuild::Shrub),
        K::Rock => PlantStatus::Built(PlantBuild::Rock),
        K::Zelkova => PlantStatus::Built(PlantBuild::Tree),
        K::Pine => PlantStatus::Built(PlantBuild::Pine),
        K::Maple | K::LowMaple => PlantStatus::Built(PlantBuild::Maple),
        K::Bamboo => PlantStatus::Built(PlantBuild::Bamboo),
    }
}

/// A planting kind's status ([`plant_status`]).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PlantStatus {
    /// Built by the constructor.
    Built(PlantBuild),
    /// Waits for a constructor (the function doc).
    NotYet,
}

/// The constructor a built planting kind goes through ([`super::planting`]).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum PlantBuild {
    /// `planting`'s lens of three discs (an azalea).
    Lens,
    /// `garden_fit`'s shrub of three discs (a hedge shrub, a fern).
    Shrub,
    /// `planting`'s rock of two, `rock_extras` and `garden_fit`'s moss pad.
    Rock,
    /// `planting::tree` with `tree_extras`, and `garden_fit`'s soil ring and understorey shrub.
    Tree,
    /// The drawn pine: three trunk lengths and four pads ([`super::plants::pine`]).
    Pine,
    /// The drawn maple: a trunk and two clumps ([`super::plants::maple`]).
    Maple,
    /// The drawn bamboo clump: three culms with crowns and node rings ([`super::plants::bamboo`]).
    Bamboo,
}
