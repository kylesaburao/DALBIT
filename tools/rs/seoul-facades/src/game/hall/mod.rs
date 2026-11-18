//! J's interior hall and park (brief 66; gust-hall's design, `docs/detail-notes/66/hall-park.md`): the junction
//! storey's whole inner volume between MOONLIGHT's plate and J's glass made one designed room, the park its floor. It
//! stands behind its own switch, [`HALL`], inside the move's (`game::junction::GLAZING`).
//!
//! **The spec** is the design artifact's table, piece for piece: [`table`] (`data/hall_pieces.json`, cut from the
//! artifact by `src/bin/hall_table.rs`). Every class, placement, Seat and light is driven by the table's rows; a new
//! design version replaces the data file and, where it adds classes, [`keys`] and [`status`].
//!
//! The shared surface:
//!
//! - [`table`]: the table parsed and checked ([`table::table`], [`table::HallTable`]);
//! - [`keys`]: its names: [`keys::ClassId`], [`keys::PlantKind`], [`keys::LightKind`], [`keys::KeepId`] and the
//!   element key [`keys::HallKey`] (`hall.<group>`, `hall.<group>.<sub>` or the facade's `junction.<group>.<face>`);
//! - [`classes`]: the class map, [`classes::ClassInfo`]: each class's finish, `DetailLayer` (the `Hall*` layers) and
//!   flags;
//! - [`status`]: the one place a class or a planting kind is switched on; the rest are [`status::Status::NotYet`], the
//!   facade's sub-mullions are the junction package's ([`status::Status::Junction`]) and the moving cab's ceiling panel
//!   is the lifts runtime's ([`status::Status::RuntimeOwned`]);
//! - [`frame`]: J's frame to the plan, the facade table's (`game::junction::frame`);
//! - [`keep`]: the keep-outs, reserved first, every built part asserted clear of the ones it reads;
//! - [`lights`], [`seats`], [`planting`]: the lights on their host pieces, the Seats on theirs, the planting through
//!   the crate's constructors;
//! - [`lift`]: the park lift's instance names for its runtime, on its door leaves and cab floors, and its five markers;
//! - [`pond`]: the ring of lights over the pond (brief 79 item 15) on carriers of its own;
//! - [`detail`]: the fine detail a close look needs beside the rows (joints, bed edging, guard shoes, rod plates,
//!   nosings), placed after them.
//!
//! **What [`hall`] makes:** the built rows of the table as the table has them ([`table_parts`]: the solid through
//! [`frame::solid`], its class's finish, layer and flags), the Seats on the built benches and cushions, the built
//! planting kinds' parts, each asserted clear of its keep-outs ([`keep::clear`]), the lights whose hosts are built, and
//! the pond's ring of lights on their carriers ([`pond`]).
//! The parts are placed once by their layers, in the hall's own ranking ([`classes::RANKING`]), against every row made
//! before the package and one another, standing on the slab and the ground's tops ([`seats_of`]), each planting part
//! joined to the one it stands on, so a step of either face moves both (`game::layers::place_joined`); nothing moves
//! twice.
//!
//! **Elements:** each key is its own `Kind::Detail` element of GUST's (the junction's kind), so one key's fingerprint
//! changes alone: `b` the group's ([`group_b`], in the hall's range of GUST's Detail `b`, `names::DETAIL_B`), `f` the
//! key's face or place ([`sub_f`]),
//! `t` the junction's; a facade key is the facade's own element (`junction::element_of_key`). This mapping is the
//! builder's to confirm (the note proposes the keys, not their ids). An element's rows are its table pieces in the
//! table's order, then its Seats, then its planting, then its markers, then its pond carriers, which the lights' part
//! indices read, then its detail. A part the park lift's runtime finds carries its name ([`lift::names`]).

pub mod classes;
pub mod detail;
pub mod frame;
pub mod keep;
pub mod keys;
pub mod lift;
pub mod lights;
pub mod planting;
pub mod plants;
pub mod pond;
pub mod seats;
pub mod status;
pub mod table;
#[cfg(test)]
mod tests;

use std::collections::BTreeMap;

use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;

use crate::game::garden_fit::{SEAT, seat_finish};
use crate::game::ground::check::is_junction_glow;
use crate::game::junction::{self, ELEMENT_KIND, ELEMENT_T, Switch};
use crate::game::layers::{self, DetailLayer, Seat};
use crate::game::light_face::{kit_face, kit_kind};
use crate::game::park::DECOR_DARK;
use crate::game::park::solids::Local;
use crate::game::skycar;
use crate::game::{GameLight, GameOut, GameRow, RowFlags};
use crate::lower::finish::entry_finish;
use crate::lower::solid::Solid;
use crate::lower::{Coplanar, PartRow, Placed, Placement};
use crate::names::{DetailOwner, ElementId, detail_b};
use crate::study::{PieceTag, Tower};
use crate::{FacadeError, Result};
use keep::Reader;
use keys::{Group, HallKey, Sub};
use lights::{Host, host, kit_light};
use status::{Status, status};
use table::HallTable;

/// The run's hall switch: whether the towers run builds the hall (with the move's glazing on).
pub const HALL: Switch = Switch::On;
/// A key's `f` with no face or place.
pub const NO_SUB: u32 = 0;
/// The table's constant for the slab's top.
pub const FOOT: &str = "FOOT";
/// The table's constant for the hall floor's top.
pub const FLOOR_TOP: &str = "FLOOR_Y1";
/// The table's constants for the planes the hall's parts stand on: the slab's top and the tops of the floor, the
/// courses, the lawns and the planted beds.
pub const GROUND_TOPS: [&str; 5] = [FOOT, FLOOR_TOP, "COURSE_Y1", "LAWN_Y1", "BED_Y1"];
/// Down, J's frame.
const DOWN: [f64; 3] = [0.0, -1.0, 0.0];

/// Why [`group_b`] or [`sub_f`] fails: a group or a sub their lists lack, or a group past the hall's range of `b`.
pub const UNLISTED_KEY: &str = "a hall key's group or sub is unlisted, or past the hall's range of element b";

/// A group's element `b`: the hall's range's first (`names::DETAIL_B`) and the group's place in [`Group::ALL`]; an
/// error ([`UNLISTED_KEY`]) for a group the list lacks or past the range.
pub fn group_b(group: Group) -> Result<u32> {
    Group::ALL
        .iter()
        .position(|g| *g == group)
        .and_then(|at| u32::try_from(at).ok())
        .and_then(|at| detail_b(DetailOwner::Hall, at))
        .ok_or(FacadeError::Junction(UNLISTED_KEY))
}

/// A key's element `f`: [`NO_SUB`], or one past the sub's place in [`Sub::all`]; an error ([`UNLISTED_KEY`]) for a
/// sub the list lacks.
pub fn sub_f(sub: Option<Sub>) -> Result<u32> {
    let Some(sub) = sub else {
        return Ok(NO_SUB);
    };
    Sub::all()
        .iter()
        .position(|x| *x == sub)
        .and_then(|at| u32::try_from(at).ok())
        .map(|at| NO_SUB + 1 + at)
        .ok_or(FacadeError::Junction(UNLISTED_KEY))
}

/// The element of the key `key` on `tower` (module doc).
pub fn element_of_key(tower: TowerKey, key: HallKey) -> Result<ElementId> {
    match key {
        HallKey::Hall { group, sub } => Ok(ElementId::new(
            tower,
            ELEMENT_KIND,
            group_b(group)?,
            sub_f(sub)?,
            ELEMENT_T,
        )),
        HallKey::Facade(k) => junction::element_of_key(tower, k),
    }
}

/// What the package reads: one tower after the game packages before it, the junction's among them.
#[derive(Clone, Copy)]
pub struct HallInputs<'a> {
    /// The move's switch.
    pub switch: Switch,
    /// The tower as the study built it.
    pub t: &'a Tower,
    /// The tower's placement.
    pub place: &'a Placement,
    /// Every study piece's element.
    pub element_of: &'a dyn Fn(&PieceTag) -> ElementId,
    /// Every row made before the package, which never moves.
    pub fixed: &'a [&'a PartRow],
    /// The coplanar set-back's Kit values; its tolerance is the one the hall's checks read.
    pub coplanar: Coplanar,
    /// `Kit.Detail.SEAT_T`: a Seat's thickness.
    pub seat_t: f64,
    /// The fine detail's Kit values ([`detail::HallDetailValues::read`]).
    pub detail: detail::HallDetailValues,
    /// The sky car's switch (`game::skycar::BAYS`): with it on, the element the bay replaces ([`skycar::hall_cut`])
    /// comes out after the hall is placed.
    pub bays: Switch,
}

/// Where a part comes from, in an element's order: a table piece, a Seat, a planting placement's part.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord)]
pub enum Source {
    /// The piece's row in [`HallTable::pieces`].
    Piece(usize),
    /// The Seat's row in [`HallTable::seats`].
    Seat(usize),
    /// The placement's row in [`HallTable::plants`] and the part's place among its parts.
    Plant(usize, usize),
    /// The park lift's marker's place in [`lift::marker_places`].
    Marker(usize),
    /// The pond light carrier's place on [`pond::ring`].
    Pond(usize),
    /// The detail part's place in [`detail::details`].
    Detail(usize),
}

/// One part the package makes, before its set-back.
#[derive(Clone, Debug, PartialEq)]
pub struct HallPart {
    /// Its element.
    pub element: ElementId,
    /// The part, J's frame.
    pub local: Local,
    /// The solid, plan space.
    pub solid: Solid,
    /// The finish.
    pub finish: FinishKey,
    /// Its layer.
    pub layer: DetailLayer,
    /// Its flags.
    pub flags: RowFlags,
    /// Where it comes from.
    pub source: Source,
}

/// Every built row of the table as a part (module doc), in the table's order, asserted clear of its keep-outs.
pub fn table_parts(t: &HallTable, place: &Placement, tower: TowerKey, tol: f64) -> Result<Vec<HallPart>> {
    let mut out = Vec::new();
    let floors = lift::floor_rows(t, tol)?;
    for (row, piece) in t.pieces.iter().enumerate() {
        let Status::Built(package) = status(piece.class, piece.key) else {
            continue;
        };
        let class = t.class(piece.class)?;
        // A cab floor plate is a marker the moving cab's runtime replaces: the Seats' invisible finish, no collision, no
        // shadow, in the plate's own place and layer.
        let (finish, flags) = if floors.contains(&row) {
            (seat_finish()?, DECOR_DARK)
        } else {
            (class.finish.clone(), class.flags)
        };
        let local = frame::piece_local(piece);
        keep::clear(&local, Reader::Class(package), &t.keep, tol)?;
        out.push(HallPart {
            element: element_of_key(tower, piece.key)?,
            local,
            solid: frame::solid(place, piece),
            finish,
            layer: class.layer,
            flags,
            source: Source::Piece(row),
        });
    }
    Ok(out)
}

/// The Seats on the built hosts, `seat_t` thick, as parts.
pub fn seat_parts(t: &HallTable, place: &Placement, tower: TowerKey, seat_t: f64, tol: f64) -> Result<Vec<HallPart>> {
    let finish = seat_finish()?;
    seats::seats(t, seat_t, tol)?
        .into_iter()
        .map(|s| {
            let package = match status(t.pieces[s.host].class, t.pieces[s.host].key) {
                Status::Built(p) => p,
                Status::NotYet | Status::Junction | Status::RuntimeOwned => {
                    return Err(FacadeError::Junction(seats::NO_SEAT_HOST));
                }
            };
            keep::clear(&s.local, Reader::Class(package), &t.keep, tol)?;
            Ok(HallPart {
                element: element_of_key(tower, t.seats[s.row].key)?,
                local: s.local,
                solid: frame::local(place, &s.local),
                finish: finish.clone(),
                layer: DetailLayer::HallSeat,
                flags: SEAT,
                source: Source::Seat(s.row),
            })
        })
        .collect()
}

/// The built planting kinds' parts, each tagged `tag`.
pub fn plant_parts(
    t: &HallTable,
    place: &Placement,
    tower: TowerKey,
    tag: PieceTag,
    coplanar: Coplanar,
) -> Result<Vec<HallPart>> {
    let mut out: Vec<HallPart> = Vec::new();
    for p in planting::planting(t, tag, coplanar)? {
        keep::clear(&p.local, Reader::Planting, &t.keep, coplanar.tol)?;
        let k = out
            .iter()
            .filter(|q| matches!(q.source, Source::Plant(r, _) if r == p.row))
            .count();
        out.push(HallPart {
            element: element_of_key(tower, t.plants[p.row].key)?,
            local: p.local,
            solid: frame::local(place, &p.local),
            finish: entry_finish(&p.entry),
            layer: p.layer,
            flags: RowFlags {
                collide: p.collide,
                seat: false,
                shadow: true,
            },
            source: Source::Plant(p.row, k),
        });
    }
    Ok(out)
}

/// Lights by element.
pub type Lights = BTreeMap<ElementId, Vec<GameLight>>;

/// Every part of the package (module doc) in each element's order, and its lights by element.
pub fn parts_and_lights(
    t: &HallTable,
    place: &Placement,
    tower: TowerKey,
    tag: PieceTag,
    seat_t: f64,
    coplanar: Coplanar,
) -> Result<(Vec<HallPart>, Lights)> {
    let tol = coplanar.tol;
    let mut parts = table_parts(t, place, tower, tol)?;
    parts.extend(seat_parts(t, place, tower, seat_t, tol)?);
    parts.extend(plant_parts(t, place, tower, tag, coplanar)?);
    parts.extend(lift::markers(t, place, tower, tol)?);
    parts.sort_by_key(|p| (p.element, p.source));
    let mut out = Lights::new();
    for light in &t.lights {
        let Host::Built(row) = host(t, light, tol)? else {
            continue;
        };
        let element = element_of_key(tower, light.key)?;
        let (index, part) = parts
            .iter()
            .filter(|p| p.element == element)
            .enumerate()
            .find(|(_, p)| p.source == Source::Piece(row))
            .ok_or(FacadeError::Junction(lights::NO_HOST))?;
        let at = junction::frame::point(place, light.at);
        // The hall's own lights stand only with the hall built.
        let kind = kit_kind(light.kind, Switch::On, light.at)?;
        let face = kit_face(kind, &part.solid, at)?;
        out.entry(element).or_default().push(kit_light(kind, index, at, face));
    }
    Ok((parts, out))
}

/// The hall of the inputs' tower as game rows, by element: none with the switch off or on a tower with no warm
/// junction prism; with it on, every part and light (module doc), placed against the fixed rows with the beds' edging,
/// then the rest of its fine detail ([`detail`]) placed against those and the hall's rows, after them in their
/// elements. With the sky car's switch on, the element its bay replaces ([`skycar::hall_cut`]) comes out last, its
/// rows, their detail and any light or sign, so every other element is placed exactly as with it off.
pub fn hall(inputs: &HallInputs<'_>) -> Result<GameOut> {
    if !inputs.switch.is_on() {
        return Ok(GameOut::default());
    }
    let Some(glow) = inputs.t.prims.iter().find(|p| is_junction_glow(p)) else {
        return Ok(GameOut::default());
    };
    let tag = glow.tag();
    hall_of((inputs.element_of)(&tag).tower, tag, inputs)
}

/// [`hall`] on `tower`, its rows tagged `tag`, once the switch and the warm prism are read: its parts and lights and the
/// pond's ring ([`pond::add`]), placed, then the rest of its fine detail.
fn hall_of(tower: TowerKey, tag: PieceTag, inputs: &HallInputs<'_>) -> Result<GameOut> {
    let t = table::table()?;
    let (mut parts, mut lights) = parts_and_lights(t, inputs.place, tower, tag, inputs.seat_t, inputs.coplanar)?;
    pond::add(t, inputs, tower, &mut parts, &mut lights)?;
    let detail = detail::detail_parts(t, inputs.place, tower, &inputs.detail, inputs.coplanar)?;
    let (with_rows, after) = detail::split(detail);
    parts.extend(with_rows);
    let mut out = rows(parts, tag, inputs)?;
    detail::add(&mut out, after, tag, inputs)?;
    out.lights = lights;
    if let Some(key) = skycar::hall_cut(inputs.bays) {
        let id = element_of_key(tower, key)?;
        out.rows.remove(&id);
        out.lights.remove(&id);
        out.signs.remove(&id);
    }
    Ok(out)
}

/// Every hall element of `tower` placed by `place`, each standing on the hall's floors ([`seats_of`]): the seats
/// `towers.coplanar` reads (`checks::coplanar::coplanar_seated`), as the junction's (`junction::seats`).
pub fn seats(tower: TowerKey, place: &Placement) -> Result<BTreeMap<ElementId, Vec<Seat>>> {
    let t = table::table()?;
    let floors = seats_of(t, place)?;
    t.pieces
        .iter()
        .filter(|p| matches!(status(p.class, p.key), Status::Built(_)))
        .map(|p| p.key)
        .chain(t.plants.iter().map(|p| p.key))
        .map(|k| Ok((element_of_key(tower, k)?, floors.clone())))
        .collect()
}

/// The planes the hall's parts stand on, each a declared seat (`game::layers::Seat`): the slab's top and the ground's
/// tops on it ([`GROUND_TOPS`]), from the table's constants. A face lying in one, facing down into it, stands on that
/// ground, hidden.
pub fn seats_of(t: &HallTable, place: &Placement) -> Result<Vec<Seat>> {
    let normal = junction::frame::vector(place, DOWN);
    GROUND_TOPS
        .into_iter()
        .map(|k| {
            let y = t.k(k)?;
            Ok(Seat {
                normal,
                offset: normal.dot(junction::frame::point(place, [0.0, y, 0.0])),
            })
        })
        .collect()
}

/// The part each planting part stands on, as `game::layers::place_joined` reads it: the first part before it of its
/// own placement whose face its face butts (`game::layers::butts`: a lens's or a shrub's cap on its disc), so a
/// planting body stays one body through its placing; none for any other part.
fn stands_on(parts: &[HallPart], tol: f64) -> Vec<Option<usize>> {
    parts
        .iter()
        .enumerate()
        .map(|(i, p)| {
            let Source::Plant(row, _) = p.source else {
                return None;
            };
            parts[..i].iter().position(|q| {
                matches!(q.source, Source::Plant(r, _) if r == row) && layers::butts(&p.solid, &q.solid, tol)
            })
        })
        .collect()
}

/// The parts as game rows in their elements, placed against the inputs' fixed rows and one another by their layers in
/// the hall's ranking ([`classes::RANKING`]), standing on its floors ([`seats_of`]), each planting part joined to the
/// part it stands on ([`stands_on`]), then checked against the part
/// limits of GUST's interior fit-out (`PartRow::of_min` at `Kit.Detail.COPLANAR_SET`, the inputs' set): the
/// accepted design draws the floor, courses and bed edges 0.1 thick, under the study's thinnest part.
fn rows(parts: Vec<HallPart>, tag: PieceTag, inputs: &HallInputs<'_>) -> Result<GameOut> {
    let mut out = GameOut::default();
    if parts.is_empty() {
        return Ok(out);
    }
    let mut placed: Vec<Placed> = parts
        .iter()
        .map(|p| Placed {
            element: p.element,
            solid: p.solid,
            finish: p.finish.clone(),
            tag,
        })
        .collect();
    let layers: Vec<DetailLayer> = parts.iter().map(|p| p.layer).collect();
    let t = table::table()?;
    let seats = seats_of(t, inputs.place)?;
    let names = lift::names(t, inputs.coplanar.tol)?;
    let (v, min) = (inputs.coplanar, inputs.coplanar.set);
    let joints = stands_on(&parts, v.tol);
    layers::place_joined(
        &mut placed,
        &layers,
        inputs.fixed,
        v,
        &seats,
        &classes::RANKING,
        min,
        &joints,
    )?;
    for (stepped, part) in placed.iter().zip(&parts) {
        out.rows.entry(stepped.element).or_default().push(GameRow {
            part: PartRow::of_min(&stepped.solid, &stepped.finish, stepped.tag, inputs.coplanar.set)?,
            flags: part.flags,
            name: names.get(&part.source).copied(),
        });
    }
    Ok(out)
}
