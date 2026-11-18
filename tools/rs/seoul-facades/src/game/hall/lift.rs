//! The park lift's instance names for gust-sky's runtime (`docs/detail-notes/66/hall-park-lift.md` "Names"): plain
//! named parts in the `hall.tower` key's element, each name unique in the place, all from one table ([`NAMES`]). The
//! names' home is `Kit.Lifts.Park.Names` (gust-sky's); until it reaches this branch the table holds the same strings and
//! the hall's tests hold it to the lift note.
//!
//! The two stops are read from the table's rows ([`stops`]): a stop is a cab floor plate (a `cab` row thinner up than
//! across), the two `liftleaf` rows standing on its top (its door) and the `cab` row resting on the leaves' heads (its
//! door head). The 151 stop is the one whose floor's top is the table's `MAIN_FLOOR`; the other is the park's. A door
//! faces its landing: across its leaves, away from its cab.
//!
//! - **Named rows** ([`names`]): every door leaf [`ParkLiftNames::door`] and each cab floor its stop's
//!   [`StopNames::floor`], whose top face is the rider's floor. The table draws no seam between the leaves, so
//!   [`ParkLiftNames::seam`] names no row.
//! - **Markers** ([`markers`]): five small parts, each centred on the face of the wall it mounts on (half in it), its
//!   front face (its LookVector, a Seat's look in [`Local::facing`]) toward the user: a stop's call point on the
//!   landing face of the shaft post beside its door that stands nearer the other stop's door, a stop's display on its
//!   door head's landing face, and the panel inside the 151 cab on that corner post's face along the 151 door's wall,
//!   centred between the post's inner edge and the door's inner face. A call point and the panel stand at their door's
//!   mid height, a display at its head's; the runtime reads only their place across the ground and their facing. They
//!   are decor without a shadow ([`DECOR_DARK`]) in the Seats' invisible finish; gust-sky's runtime sets their
//!   Transparency, CanQuery and CanTouch at server start.
//!
//! Each cab floor's and marker's name is on that one part; the leaves share theirs, which no other part takes.

use std::collections::BTreeMap;

use geom::Vec3;

use super::keep::{self, Reader};
use super::keys::{ClassId, Group, HallKey};
use super::status::{Status, status};
use super::table::{HallTable, Piece};
use super::{HallPart, Source, element_of_key, frame};
use crate::game::garden_fit::seat_finish;
use crate::game::layers::DetailLayer;
use crate::game::park::DECOR_DARK;
use crate::game::park::solids::Local;
use crate::lower::Placement;
use crate::{FacadeError, Result};
use seoul_core::facts::tower_key::TowerKey;

/// One stop's names.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct StopNames {
    /// Its cab floor plate.
    pub floor: &'static str,
    /// Its call point's marker.
    pub call: &'static str,
    /// Its display's marker.
    pub display: &'static str,
}

/// The park lift's names (module doc).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct ParkLiftNames {
    /// Every door leaf.
    pub door: &'static str,
    /// A seam between a door's leaves.
    pub seam: &'static str,
    /// The panel's marker, in the 151 cab.
    pub panel: &'static str,
    /// The 151 stop's.
    pub upper: StopNames,
    /// The park stop's.
    pub park: StopNames,
}

/// The names (gust-sky's, `Kit.Lifts.Park.Names`).
pub const NAMES: ParkLiftNames = ParkLiftNames {
    door: "ParkLiftDoor",
    seam: "ParkLiftSeam",
    panel: "ParkPanel",
    upper: StopNames {
        floor: "ParkCabFloor151",
        call: "ParkCall151",
        display: "ParkDisplay151",
    },
    park: StopNames {
        floor: "ParkCabFloorPark",
        call: "ParkCallPark",
        display: "ParkDisplayPark",
    },
};

/// A marker's size each way (the builder's call): small enough to sit inside its narrowest mount, the panel's share of
/// the corner post's face inside the cab, and over the fit-out's thinnest part.
pub const MARKER: f64 = 0.2;

/// The table's constant for the 151 stop's floor.
pub const MAIN_FLOOR: &str = "MAIN_FLOOR";

/// The lift's element key.
const KEY: HallKey = HallKey::Hall {
    group: Group::Tower,
    sub: None,
};

/// Why [`stops`] fails: the table's lift is not two stops, each a floor plate, a door of two leaves and a door head.
pub const NO_STOPS: &str = "the park lift's rows are not two stops, each a cab floor, two door leaves and a door head";
/// Why [`markers`] fails: a marker has no post to stand on.
pub const NO_POST: &str = "a park lift door has no shaft post beside it";

/// One stop as the table builds it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Stop {
    /// The cab floor plate's row.
    pub floor: usize,
    /// The door leaves' rows.
    pub leaves: [usize; 2],
    /// The door head's row.
    pub head: usize,
    /// Whether it is the 151 stop.
    pub upper: bool,
    /// The door's centre, J's frame.
    pub door: Vec3,
    /// The ground direction from the door to its landing, J's frame.
    pub landing: Vec3,
    /// Half the leaves' thickness across the door.
    pub half_leaf: f64,
}

impl Stop {
    /// Its names.
    #[must_use]
    pub fn names(&self) -> StopNames {
        if self.upper { NAMES.upper } else { NAMES.park }
    }
}

fn centre(p: &Piece) -> Vec3 {
    Vec3::new(p.centre[0], p.centre[1], p.centre[2])
}

/// Half `p`'s reach along the direction `d` (unit), J's frame.
fn half_along(p: &Piece, d: Vec3) -> f64 {
    frame::axes(p)
        .iter()
        .zip(p.size)
        .map(|(a, s)| a.dot(d).abs() * s / 2.0)
        .sum()
}

/// `p`'s bottom and top.
fn span_up(p: &Piece) -> [f64; 2] {
    let h = half_along(p, Vec3::Y);
    [p.centre[1] - h, p.centre[1] + h]
}

fn rows_of(t: &HallTable, class: ClassId) -> impl Iterator<Item = (usize, &Piece)> {
    t.pieces
        .iter()
        .enumerate()
        .filter(move |(_, p)| p.key == KEY && p.class == class)
}

/// The two stops (module doc), park first.
pub fn stops(t: &HallTable, tol: f64) -> Result<Vec<Stop>> {
    let none = || FacadeError::Junction(NO_STOPS);
    let main = t.k(MAIN_FLOOR)?;
    let floors: Vec<usize> = rows_of(t, ClassId::Cab)
        .filter(|(_, p)| p.size[1] < p.size[0] && p.size[1] < p.size[2])
        .map(|(r, _)| r)
        .collect();
    let mut out = Vec::new();
    for floor in floors {
        let fp = &t.pieces[floor];
        let top = span_up(fp)[1];
        let leaves: Vec<usize> = rows_of(t, ClassId::LiftLeaf)
            .filter(|(_, p)| (span_up(p)[0] - top).abs() <= tol)
            .map(|(r, _)| r)
            .collect();
        let leaves: [usize; 2] = leaves.try_into().map_err(|_| none())?;
        let [a, b] = leaves.map(|r| &t.pieces[r]);
        let door = (centre(a) + centre(b)) * 0.5;
        let axes = frame::axes(a);
        let thin = if a.size[0] < a.size[2] { 0 } else { 2 };
        let side = (door - centre(fp)).dot(axes[thin]);
        let landing = if side >= 0.0 { axes[thin] } else { axes[thin] * -1.0 };
        let head_foot = span_up(a)[1];
        let mut heads = rows_of(t, ClassId::Cab).filter(|(r, p)| {
            *r != floor
                && (span_up(p)[0] - head_foot).abs() <= tol
                && frame::holds(&frame::piece_local(p), Vec3::new(door.x, p.centre[1], door.z), tol)
        });
        let (Some((head, _)), None) = (heads.next(), heads.next()) else {
            return Err(none());
        };
        out.push(Stop {
            floor,
            leaves,
            head,
            upper: (top - main).abs() <= tol,
            door,
            landing,
            half_leaf: a.size[thin] / 2.0,
        });
    }
    out.sort_by_key(|s| s.upper);
    match out.as_slice() {
        [park, upper] if !park.upper && upper.upper => Ok(out),
        _ => Err(none()),
    }
}

/// The rows of the two cab floor plates, which the hall builds as markers (module doc).
pub fn floor_rows(t: &HallTable, tol: f64) -> Result<[usize; 2]> {
    let [park, upper] = <[Stop; 2]>::try_from(stops(t, tol)?).map_err(|_| FacadeError::Junction(NO_STOPS))?;
    Ok([park.floor, upper.floor])
}

/// One marker: its name, its centre on its wall and the ground direction its front faces, J's frame.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Marker {
    /// Its name.
    pub name: &'static str,
    /// The point on its wall it is centred on.
    pub on: Vec3,
    /// The direction its front faces, out of the wall.
    pub facing: Vec3,
}

impl Marker {
    /// Its part: [`MARKER`] each way, centred on its wall's face.
    #[must_use]
    pub fn local(&self) -> Local {
        Local::facing(self.on, self.facing, [MARKER; 3])
    }
}

/// The five markers (module doc), in [`NAMES`]' order: the park stop's call and display, the 151 stop's, the panel.
pub fn marker_places(t: &HallTable, tol: f64) -> Result<Vec<Marker>> {
    let stops = stops(t, tol)?;
    let mut out = Vec::new();
    let mut corner = None;
    for (k, stop) in stops.iter().enumerate() {
        let other = stops[1 - k].door;
        let mid = centre(&t.pieces[stop.leaves[0]]).y;
        let post = rows_of(t, ClassId::ShaftPost)
            .filter(|(_, p)| (centre(p) - stop.door).dot(stop.landing).abs() <= half_along(p, stop.landing) + tol)
            .map(|(_, p)| p)
            .min_by(|a, b| {
                let d = |p: &Piece| (p.centre[0] - other.x).hypot(p.centre[2] - other.z);
                d(a).total_cmp(&d(b))
            })
            .ok_or(FacadeError::Junction(NO_POST))?;
        let at = |c: Vec3, y: f64| Vec3::new(c.x, y, c.z);
        let face = centre(post) + stop.landing * half_along(post, stop.landing);
        out.push(Marker {
            name: stop.names().call,
            on: at(face, mid),
            facing: stop.landing,
        });
        let head = &t.pieces[stop.head];
        let face = centre(head) + stop.landing * half_along(head, stop.landing);
        out.push(Marker {
            name: stop.names().display,
            on: face,
            facing: stop.landing,
        });
        if stop.upper {
            corner = Some((post, *stop, mid));
        }
    }
    let (post, stop, mid) = corner.ok_or(FacadeError::Junction(NO_STOPS))?;
    // Along the 151 door's wall, from the corner post toward the door; across, between the post's inner edge and the
    // door's inner face.
    let wall = Vec3::Y.cross(stop.landing);
    let into = if (stop.door - centre(post)).dot(wall) >= 0.0 {
        wall
    } else {
        wall * -1.0
    };
    let c = centre(post);
    let face = c + into * half_along(post, into);
    let inner_edge = (c - stop.landing * half_along(post, stop.landing)).dot(stop.landing);
    let inner_door = (stop.door - stop.landing * stop.half_leaf).dot(stop.landing);
    let across = (inner_edge + inner_door) / 2.0 - face.dot(stop.landing);
    out.push(Marker {
        name: NAMES.panel,
        on: Vec3::new(face.x, mid, face.z) + stop.landing * across,
        facing: into,
    });
    Ok(out)
}

/// The five markers as parts of the lift's element (module doc), each [`Source::Marker`] by its place in
/// [`marker_places`].
pub fn markers(t: &HallTable, place: &Placement, tower: TowerKey, tol: f64) -> Result<Vec<HallPart>> {
    let finish = seat_finish()?;
    let element = element_of_key(tower, KEY)?;
    let Status::Built(package) = status(ClassId::Cab, KEY) else {
        return Err(FacadeError::Junction(NO_STOPS));
    };
    marker_places(t, tol)?
        .into_iter()
        .enumerate()
        .map(|(k, m)| {
            let local = m.local();
            keep::clear(&local, Reader::Class(package), &t.keep, tol)?;
            Ok(HallPart {
                element,
                local,
                solid: frame::local(place, &local),
                finish: finish.clone(),
                layer: DetailLayer::HallSeat,
                flags: DECOR_DARK,
                source: Source::Marker(k),
            })
        })
        .collect()
}

/// The name the runtime finds each named part by (module doc), by the part's source: the door leaves and cab floors
/// among the table's rows, and the markers.
pub fn names(t: &HallTable, tol: f64) -> Result<BTreeMap<Source, &'static str>> {
    let mut out = BTreeMap::new();
    for stop in stops(t, tol)? {
        for leaf in stop.leaves {
            out.insert(Source::Piece(leaf), NAMES.door);
        }
        out.insert(Source::Piece(stop.floor), stop.names().floor);
    }
    for (k, m) in marker_places(t, tol)?.into_iter().enumerate() {
        out.insert(Source::Marker(k), m.name);
    }
    Ok(out)
}
