//! The section table's records that name a service lift, read and moved together with its rows: `Lifts`
//! (the shaft's centre), `LiftFields` (the door face the lift runtime builds the car from, a typed local), `Heads`
//! (the shaft and landing outlines), and `Rooms` and `Zones` (the B1 lobby, shortened from its shaft end).

use geom::Milli;
use luaupage::{Map, Number, Page, Value};

use crate::error::{Result, page};
use crate::names::{Lift, keys};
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
        move_points(r.get_mut(field::POINTS), m.dx, &name)?;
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

/// Adds dx to every point's x.
fn move_points(v: Option<&mut Value>, dx: Milli, what: &str) -> Result<()> {
    let v = v.ok_or_else(|| page(format!("{what} has no points")))?;
    let mut rows = v
        .to_rows()
        .ok_or_else(|| page(format!("{what}: its points aren't x, y rows")))?;
    for row in &mut rows {
        match row.as_mut_slice() {
            [Number::Lattice(x), _] => x.0 += dx.0,
            _ => return Err(page(format!("{what}: a point's x isn't a lattice number"))),
        }
    }
    *v = Value::Rows(rows);
    Ok(())
}
