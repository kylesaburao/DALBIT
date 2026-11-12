//! The section table's records that name a service lift, read and moved together with its rows: `Lifts`
//! (the shaft's centre), `LiftFields` (the door face the lift runtime builds the car from, a typed local: its face,
//! and its `a0` and `panel` along the face), `Heads` (the shaft and landing outlines), and `Rooms` and `Zones` (the B1
//! lobby). An R1 slide ([`apply`]) moves them along x and shortens the lobby from its shaft end. An R2 re-place
//! ([`apply_replace`]) moves them by (dx, dy), writes the fitted lobby's record (its centre, depth, omitted sides and
//! door), the passage's Corridor (`a`, `b` and its openings' sides and s, as `open_corridor` puts them) and Zone, and
//! the tower's raft slots ([`crate::slots`]). Moves are lattice deltas on the committed values; a record whose shape
//! changes takes the fit's figures.

use geom::Milli;
use luaupage::{Map, Number, Page, Value};

use crate::error::{Result, page};
use crate::fit::{Fits, Frame, side_point};
use crate::geo::{P, distance, heading, mid, project};
use crate::keep::Walls;
use crate::names::{Lift, keys};
use crate::place::{At, Place};
use crate::shell::room::{Room, RoomDoor, Side};

/// A record's field names.
pub(crate) mod field {
    /// A record's name.
    pub const NAME: &str = "name";
    /// A lift's id.
    pub const ID: &str = "id";
    /// A head's outline.
    pub const POINTS: &str = "points";
    /// A lift's shaft.
    pub const SHAFT: &str = "shaft";
    /// A bank's door geometry.
    pub const DOORS: &str = "doors";
    /// The landing face's plan x.
    pub const FACE: &str = "face";
    /// x of a centre.
    pub const CX: &str = "cx";
    /// y of a centre.
    pub const CY: &str = "cy";
    /// A record's yaw.
    pub const YAW: &str = "yaw";
    /// Clear along u.
    pub const W: &str = "w";
    /// Clear along v.
    pub const D: &str = "d";
    /// A floor.
    pub const Z: &str = "z";
    /// A clear height.
    pub const H: &str = "h";
    /// A Room's omitted sides.
    pub const OMIT: &str = "omit";
    /// A door's side.
    pub const SIDE: &str = "side";
    /// A door's s.
    pub const S: &str = "s";
    /// A door's width.
    pub const WIDTH: &str = "width";
    /// A door's kind.
    pub const KIND: &str = "kind";
    /// A bank's floors.
    pub const FLOORS: &str = "floors";
    /// A floor's landing path.
    pub const LOBBY: &str = "lobby";
    /// A bank's direction into the landing along plan x.
    pub const INWARD: &str = "inward";
    /// A bank's door wall's thickness.
    pub const WALL: &str = "wall";
    /// A bank's first shaft's low edge along its door wall.
    pub const A0: &str = "a0";
    /// A bank's shaft width along its door wall.
    pub const SIZE: &str = "size";
    /// A bank's door width.
    pub const DOOR: &str = "door";
    /// A bank's control panel along its door wall.
    pub const PANEL: &str = "panel";
    /// A corridor's openings.
    pub const OPENINGS: &str = "openings";
    /// An opening's or door's destination.
    pub const TO: &str = "to";
    /// A corridor's start.
    pub const A: &str = "a";
    /// Its end.
    pub const B: &str = "b";
}

/// A number's value on the lattice.
fn milli(v: Option<&Value>, what: &str) -> Result<Milli> {
    match v {
        Some(Value::Number(Number::Lattice(m))) => Ok(*m),
        _ => Err(page(format!("{what} isn't a lattice number"))),
    }
}

/// A map's number field.
fn num(m: &Map, key: &str, what: &str) -> Result<f64> {
    Ok(milli(m.get(key), &format!("{what}.{key}"))?.to_f64())
}

/// Adds `d` to a map's number field.
fn add(m: &mut Map, key: &str, d: Milli, what: &str) -> Result<()> {
    let v = m.get_mut(key).ok_or_else(|| page(format!("{what} has no {key}")))?;
    let old = milli(Some(v), what)?;
    *v = Value::Number(Number::Lattice(Milli(old.0 + d.0)));
    Ok(())
}

/// The records of a list value.
fn records<'v>(v: Option<&'v mut Value>, what: &str) -> Result<impl Iterator<Item = &'v mut Map>> {
    match v {
        Some(Value::List(items)) => Ok(items.iter_mut().filter_map(|i| match i {
            Value::Map(m) => Some(m),
            _ => None,
        })),
        _ => Err(page(format!("{what} isn't a list of records"))),
    }
}

/// The record of a list whose `key` is `value`.
fn record<'v>(v: Option<&'v mut Value>, key: &str, value: &str, what: &str) -> Result<&'v mut Map> {
    records(v, what)?
        .find(|m| matches!(m.get(key), Some(Value::Str(s)) if s == value))
        .ok_or_else(|| page(format!("{what} has no record {value}")))
}

/// A head's outline as plan points (its `points`, a list of flat x, y rows).
pub fn head_points(section: &mut Map, name: &str) -> Result<Vec<(f64, f64)>> {
    let r = record(section.get_mut(keys::HEADS), field::NAME, name, keys::HEADS)?;
    let rows = r
        .get(field::POINTS)
        .and_then(Value::to_rows)
        .ok_or_else(|| page(format!("head {name} has no points")))?;
    rows.iter()
        .map(|row| match row.as_slice() {
            [x, y] => Ok((x.value(), y.value())),
            _ => Err(page(format!("head {name}: a point isn't x, y"))),
        })
        .collect()
}

/// Lift `l`'s lobby's Room record.
pub fn lobby_room(section: &mut Map, l: &Lift) -> Result<Room> {
    let what = &l.lobby();
    let r = record(section.get_mut(keys::ROOMS), field::NAME, what, keys::ROOMS)?;
    let mut doors = Vec::new();
    for d in records(r.get_mut(field::DOORS), what)? {
        let side = match d.get(field::SIDE) {
            Some(Value::Str(s)) => Side::parse(s).ok_or_else(|| page(format!("{what}: a door's side {s}")))?,
            _ => return Err(page(format!("{what}: a door with no side"))),
        };
        let kind = match d.get(field::KIND) {
            Some(Value::Str(s)) => s.clone(),
            _ => String::new(),
        };
        doors.push(RoomDoor {
            side,
            s: num(d, field::S, what)?,
            width: num(d, field::WIDTH, what)?,
            kind,
        });
    }
    let omit = match r.get(field::OMIT) {
        Some(Value::List(items)) => items
            .iter()
            .map(|i| match i {
                Value::Str(s) => Side::parse(s).ok_or_else(|| page(format!("{what}: omit {s}"))),
                _ => Err(page(format!("{what}: an omit entry isn't a side"))),
            })
            .collect::<Result<Vec<_>>>()?,
        _ => Vec::new(),
    };
    Ok(Room {
        cx: num(r, field::CX, what)?,
        cy: num(r, field::CY, what)?,
        yaw: num(r, field::YAW, what)?,
        w: num(r, field::W, what)?,
        d: num(r, field::D, what)?,
        z: num(r, field::Z, what)?,
        h: num(r, field::H, what)?,
        doors,
        omit,
    })
}

/// The moves the tables take: the shaft's dx, and the lobby's centre shift and depth change and its u-side doors'
/// s change (all along plan x for the centre).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Moves {
    /// The shaft, landing and face: dx.
    pub dx: Milli,
    /// The lobby's centre: + dx / 2 in x.
    pub centre: Milli,
    /// Its depth: - dx.
    pub depth: Milli,
    /// Its u-side doors' s.
    pub door_s: Milli,
}

/// Moves lift `l`'s records (module doc) in the section module's page.
pub fn apply(section_page: &mut Page, l: &Lift, m: Moves) -> Result<()> {
    let (id, lobby) = (l.id(), l.lobby());
    let Value::Map(section) = &mut section_page.ret else {
        return Err(page("the Below module doesn't return a table"));
    };
    let lift_rec = record(section.get_mut(keys::LIFTS), field::ID, &id, keys::LIFTS)?;
    match lift_rec.get_mut(field::SHAFT) {
        Some(Value::Map(shaft)) => add(shaft, field::CX, m.dx, "the shaft")?,
        _ => return Err(page(format!("{id} has no shaft"))),
    }
    for name in [l.head_shaft(), l.head_landing()] {
        let r = record(section.get_mut(keys::HEADS), field::NAME, &name, keys::HEADS)?;
        move_points(r.get_mut(field::POINTS), (m.dx, Milli(0)), &name)?;
    }
    for key in [keys::ROOMS, keys::ZONES] {
        let r = record(section.get_mut(key), field::NAME, &lobby, key)?;
        add(r, field::CX, m.centre, &lobby)?;
        add(r, field::D, m.depth, &lobby)?;
        if key == keys::ROOMS {
            for d in records(r.get_mut(field::DOORS), &lobby)? {
                if matches!(d.get(field::SIDE), Some(Value::Str(s)) if s.starts_with('u')) {
                    add(d, field::S, m.door_s, &lobby)?;
                }
            }
        }
    }
    let local = section_page
        .typed
        .iter_mut()
        .find(|t| t.type_name == keys::LIFT_FIELDS)
        .ok_or_else(|| page("no LiftFields typed local"))?;
    let bank = record(Some(&mut local.value), field::ID, &id, keys::LIFT_FIELDS)?;
    match bank.get_mut(field::DOORS) {
        Some(Value::Map(doors)) => add(doors, field::FACE, m.dx, "LiftFields doors"),
        _ => Err(page(format!("{id}'s bank has no doors"))),
    }
}

/// Adds (dx, dy) to every point.
fn move_points(v: Option<&mut Value>, by: (Milli, Milli), what: &str) -> Result<()> {
    let v = v.ok_or_else(|| page(format!("{what} has no points")))?;
    let mut rows = v
        .to_rows()
        .ok_or_else(|| page(format!("{what}: its points aren't x, y rows")))?;
    for row in &mut rows {
        match row.as_mut_slice() {
            [Number::Lattice(x), Number::Lattice(y)] => {
                x.0 += by.0.0;
                y.0 += by.1.0;
            }
            _ => return Err(page(format!("{what}: a point isn't two lattice numbers"))),
        }
    }
    *v = Value::Rows(rows);
    Ok(())
}

/// Sets a map's number field to a lattice value.
fn set(m: &mut Map, key: &str, v: Milli, what: &str) -> Result<()> {
    let slot = m.get_mut(key).ok_or_else(|| page(format!("{what} has no {key}")))?;
    *slot = Value::Number(Number::Lattice(v));
    Ok(())
}

/// A lattice point as a page value `{ x, y }`.
fn point_value(p: At) -> Value {
    Value::List(vec![
        Value::Number(Number::Lattice(p.x)),
        Value::Number(Number::Lattice(p.y)),
    ])
}

/// A float on the lattice.
fn lat(v: f64) -> Result<Milli> {
    Milli::from_f64(v).map_err(|e| page(format!("{v} off the lattice: {e}")))
}

/// `open_corridor`'s side and s for an opening at p in a corridor from a to b of `width`: an end (A or B) when p lies
/// within its clear width of the axis, else a side wall (L or R).
fn opening_at(a: P, b: P, width: f64, p: P) -> (&'static str, f64) {
    let yaw = heading(a, b);
    let (s, t) = project(p, a, yaw);
    let side = if t.abs() < width / 2.0 - OPEN_TOL {
        if s < distance(a, b) / 2.0 { END_A } else { END_B }
    } else if t > 0.0 {
        SIDE_L
    } else {
        SIDE_R
    };
    (side, s)
}

/// `open_corridor`'s tolerance on the clear width.
const OPEN_TOL: f64 = 1e-6;
/// A corridor's start end.
const END_A: &str = "A";
/// Its far end.
const END_B: &str = "B";
/// Its left wall (a to b).
const SIDE_L: &str = "L";
/// Its right wall.
const SIDE_R: &str = "R";

/// Moves lift `l`'s records for an R2 re-place (module doc) in the section module's page: `place` its offsets and
/// fitted lobby and passage, `fits` the fits in floats (the raft slots' pieces), `walls` the walls.
pub fn apply_replace(section_page: &mut Page, l: &Lift, place: &Place, fits: &Fits, walls: &Walls) -> Result<()> {
    let fit = place
        .fit
        .ok_or_else(|| page(format!("{}: a re-place with no fit", l.id())))?;
    let (id, lobby, passage) = (l.id(), l.lobby(), l.passage());
    let by = (place.dx, place.dy);
    let Value::Map(section) = &mut section_page.ret else {
        return Err(page("the Below module doesn't return a table"));
    };
    let lift_rec = record(section.get_mut(keys::LIFTS), field::ID, &id, keys::LIFTS)?;
    match lift_rec.get_mut(field::SHAFT) {
        Some(Value::Map(shaft)) => {
            add(shaft, field::CX, by.0, "the shaft")?;
            add(shaft, field::CY, by.1, "the shaft")?;
        }
        _ => return Err(page(format!("{id} has no shaft"))),
    }
    for name in [l.head_shaft(), l.head_landing()] {
        let r = record(section.get_mut(keys::HEADS), field::NAME, &name, keys::HEADS)?;
        move_points(r.get_mut(field::POINTS), by, &name)?;
    }
    let (lob, pas) = (fit.lobby, fit.passage);
    let door_s = if pas.beside { Milli(0) } else { pas.s };
    {
        let room = record(section.get_mut(keys::ROOMS), field::NAME, &lobby, keys::ROOMS)?;
        set(room, field::CX, lob.c.x, &lobby)?;
        set(room, field::CY, lob.c.y, &lobby)?;
        set(room, field::D, lob.d, &lobby)?;
        let omit: Vec<Side> = if pas.beside {
            vec![lob.near, pas.side]
        } else {
            vec![lob.near]
        };
        *room
            .get_mut(field::OMIT)
            .ok_or_else(|| page(format!("{lobby} has no omit")))? =
            Value::List(omit.iter().map(|s| Value::Str(s.name().to_owned())).collect());
        let mut doors = records(room.get_mut(field::DOORS), &lobby)?;
        let door = match (doors.next(), doors.next()) {
            (Some(d), None) => d,
            _ => return Err(page(format!("{lobby} hasn't one door"))),
        };
        *door.get_mut(field::SIDE).ok_or_else(|| page("a door with no side"))? = Value::Str(pas.side.name().to_owned());
        set(door, field::S, door_s, &lobby)?;
    }
    let zone = record(section.get_mut(keys::ZONES), field::NAME, &lobby, keys::ZONES)?;
    set(zone, field::CX, lob.c.x, &lobby)?;
    set(zone, field::CY, lob.c.y, &lobby)?;
    set(zone, field::D, lob.d, &lobby)?;
    let (start, end) = (pas.start, pas.end);
    let (a, b) = ((start.x.to_f64(), start.y.to_f64()), (end.x.to_f64(), end.y.to_f64()));
    let cor = record(section.get_mut(keys::CORRIDORS), field::NAME, &passage, keys::CORRIDORS)?;
    let width = num(cor, field::WIDTH, &passage)?;
    let committed_end = match cor.get(field::B) {
        Some(Value::List(items)) => match items.as_slice() {
            [Value::Number(Number::Lattice(x)), Value::Number(Number::Lattice(y))] => At { x: *x, y: *y },
            _ => return Err(page(format!("{passage}'s b isn't a lattice point"))),
        },
        _ => return Err(page(format!("{passage} has no b"))),
    };
    if committed_end != end {
        return Err(page(format!(
            "{passage}'s gallery end moves: the gallery's opening and rows aren't ported"
        )));
    }
    *cor.get_mut(field::A)
        .ok_or_else(|| page(format!("{passage} has no a")))? = point_value(start);
    *cor.get_mut(field::B)
        .ok_or_else(|| page(format!("{passage} has no b")))? = point_value(end);
    let frame = Frame {
        c: (lob.c.x.to_f64(), lob.c.y.to_f64()),
        yaw: lob.yaw.to_f64(),
        w: lob.w.to_f64(),
        d: lob.d.to_f64(),
    };
    let door_at = side_point(&frame, pas.side, door_s.to_f64());
    for o in records(cor.get_mut(field::OPENINGS), &passage)? {
        let p = match o.get(field::TO) {
            Some(Value::Str(to)) if *to == lobby => door_at,
            Some(Value::Str(to)) if *to == l.gallery() => b,
            _ => continue,
        };
        let (side, s) = opening_at(a, b, width, p);
        *o.get_mut(field::SIDE).ok_or_else(|| page("an opening with no side"))? = Value::Str(side.to_owned());
        set(o, field::S, lat(s)?, &passage)?;
    }
    let zone = record(section.get_mut(keys::ZONES), field::NAME, &passage, keys::ZONES)?;
    let m = mid(a, b);
    set(zone, field::CX, lat(m.0)?, &passage)?;
    set(zone, field::CY, lat(m.1)?, &passage)?;
    set(zone, field::W, pas.length, &passage)?;
    crate::slots::apply(section, l, fits, walls)?;
    let local = section_page
        .typed
        .iter_mut()
        .find(|t| t.type_name == keys::LIFT_FIELDS)
        .ok_or_else(|| page("no LiftFields typed local"))?;
    let bank = record(Some(&mut local.value), field::ID, &id, keys::LIFT_FIELDS)?;
    match bank.get_mut(field::DOORS) {
        Some(Value::Map(doors)) => {
            add(doors, field::FACE, by.0, "LiftFields doors")?;
            add(doors, field::A0, by.1, "LiftFields doors")?;
            add(doors, field::PANEL, by.1, "LiftFields doors")
        }
        _ => Err(page(format!("{id}'s bank has no doors"))),
    }
}
