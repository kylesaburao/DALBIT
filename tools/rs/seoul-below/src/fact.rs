//! The heads fact the Towers read (`facts/below_heads.json`): per tower, what Below owns of today's `BelowHeads`
//! shape, under its names: `z`, `stair.open`, `shaft.poly`, `shaft.doorX`, `shaft.face`, `shaft.wallT`,
//! `shaft.doorW`, `shaft.doorMid` and `landing.poly`, every point `{x, y}`. Every value comes from Below's own tables
//! after the move: the outlines and z from `Heads`, and doorX, wallT, the face's x and the service door from each
//! service lift's `LiftFields` bank. The door is the one the lift runtime opens (`LiftGeometry.wallDoors`): `doorW` its
//! width (the bank's `door`), the span its landing leaves cover and slide by half of, and `doorMid` its middle along
//! the face, plan y (the bank's `a0 + size / 2`, the car's centre). The stair's cut, yaw, wall and arrival are the
//! Towers' and stay in b6's data.
//!
//! A tower is a bank's LOBBY stop's landing path (`<root>.<Towers>.<tower>.Lobby.Heads`); its letter is the bank's
//! id after [`LIFT_ID_HEAD`], and its heads are Below's `Heads` rows of that letter.

use std::collections::BTreeMap;

use geom::Milli;
use luaupage::{Map, Number, Page, Value};
use serde::Serialize;

use crate::error::{Result, page};
use crate::names::{Lift, keys};
use crate::rule::Rect;
use crate::tables::{field, head_points};

/// The fact's schema number.
pub const SCHEMA: u32 = 1;
/// The fact's path under the crate.
pub const PATH: &str = "facts/below_heads.json";
/// A service lift bank's id head (`ServiceLiftA`).
pub const LIFT_ID_HEAD: &str = "ServiceLift";
/// A LOBBY stop's landing path: its segments, the tower's at this index.
const PATH_TOWER: usize = 2;
/// The path's separator.
const PATH_SEP: char = '.';
/// The landing paths' last two segments under a tower (`Lobby.Heads`).
const PATH_TAIL: [&str; 2] = ["Lobby", "Heads"];

/// A plan point.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct Xy {
    /// x.
    pub x: f64,
    /// y.
    pub y: f64,
}

/// The stair's part.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Stair {
    /// The floor's opening.
    pub open: Vec<Xy>,
}

/// The shaft's part.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Shaft {
    /// Its outline, counter-clockwise from the low corner.
    pub poly: Vec<Xy>,
    /// +1 when its door faces plan +x, -1 when -x.
    #[serde(rename = "doorX")]
    pub door_x: i64,
    /// The door face, as the outline's edge (counter-clockwise).
    pub face: [Xy; 2],
    /// Its walls' thickness.
    #[serde(rename = "wallT")]
    pub wall_t: f64,
    /// The service door's width along the face.
    #[serde(rename = "doorW")]
    pub door_w: f64,
    /// The service door's middle along the face (plan y).
    #[serde(rename = "doorMid")]
    pub door_mid: f64,
}

/// The landing's part.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Landing {
    /// Its outline, counter-clockwise from the low corner.
    pub poly: Vec<Xy>,
}

/// One tower's heads.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Heads {
    /// The floor's z.
    pub z: f64,
    /// The stair.
    pub stair: Stair,
    /// The shaft.
    pub shaft: Shaft,
    /// The landing.
    pub landing: Landing,
}

/// The fact.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Fact {
    /// [`SCHEMA`].
    pub schema: u32,
    /// Per tower key (`Needle`, `Gust`, `SkyGate`).
    pub towers: BTreeMap<String, Heads>,
}

impl Fact {
    /// The JSON text, with a final line break.
    pub fn text(&self) -> Result<String> {
        let mut s = serde_json::to_string_pretty(self).map_err(|e| page(format!("the fact: {e}")))?;
        s.push('\n');
        Ok(s)
    }
}

/// A rect's outline counter-clockwise from its low corner.
fn ccw(r: &Rect) -> Vec<Xy> {
    let (x0, x1, y0, y1) = (r.x0.to_f64(), r.x1.to_f64(), r.y0.to_f64(), r.y1.to_f64());
    vec![
        Xy { x: x0, y: y0 },
        Xy { x: x1, y: y0 },
        Xy { x: x1, y: y1 },
        Xy { x: x0, y: y1 },
    ]
}

/// A map's number.
fn number(m: &Map, key: &str) -> Result<f64> {
    match m.get(key) {
        Some(Value::Number(n)) => Ok(n.value()),
        _ => Err(page(format!("no number {key}"))),
    }
}

/// A map's lattice number.
fn lattice(m: &Map, key: &str) -> Result<Milli> {
    match m.get(key) {
        Some(Value::Number(Number::Lattice(v))) => Ok(*v),
        _ => Err(page(format!("no lattice number {key}"))),
    }
}

/// A map's sub-map.
fn sub<'m>(m: &'m Map, key: &str) -> Result<&'m Map> {
    m.get(key)
        .and_then(Value::as_map)
        .ok_or_else(|| page(format!("no table {key}")))
}

/// A head's z.
fn head_z(section: &Map, name: &str) -> Result<f64> {
    let Some(Value::List(items)) = section.get(keys::HEADS) else {
        return Err(page("no Heads"));
    };
    let r = items
        .iter()
        .filter_map(Value::as_map)
        .find(|m| matches!(m.get(field::NAME), Some(Value::Str(s)) if s == name))
        .ok_or_else(|| page(format!("no head {name}")))?;
    number(r, field::Z)
}

/// The tower a bank's LOBBY stop lands in.
fn tower_of(bank: &Map) -> Result<Option<String>> {
    for floor in sub(bank, field::FLOORS)?.iter().filter_map(|(_, v)| v.as_map()) {
        if let Some(Value::Str(path)) = floor.get(field::LOBBY) {
            let segs: Vec<&str> = path.split(PATH_SEP).collect();
            if segs.len() == PATH_TOWER + 1 + PATH_TAIL.len() && segs[PATH_TOWER + 1..] == PATH_TAIL {
                return Ok(Some(segs[PATH_TOWER].to_owned()));
            }
        }
    }
    Ok(None)
}

/// Every service lift of the section module's page with its tower's key, in `LiftFields`' order.
pub fn service_lifts(section_page: &Page) -> Result<Vec<(Lift, String)>> {
    let banks = section_page
        .typed
        .iter()
        .find(|t| t.type_name == keys::LIFT_FIELDS)
        .ok_or_else(|| page("no LiftFields typed local"))?;
    let Value::List(banks) = &banks.value else {
        return Err(page("LiftFields isn't a list"));
    };
    let mut out = Vec::new();
    for bank in banks.iter().filter_map(Value::as_map) {
        let Some(Value::Str(id)) = bank.get(field::ID) else {
            continue;
        };
        if let (Some(l), Some(tower)) = (Lift::of_id(id), tower_of(bank)?) {
            out.push((l, tower));
        }
    }
    Ok(out)
}

/// The fact from the section module's page (module doc).
pub fn build(section_page: &Page) -> Result<Fact> {
    let Value::Map(section) = &section_page.ret else {
        return Err(page("the Below module doesn't return a table"));
    };
    let banks = section_page
        .typed
        .iter()
        .find(|t| t.type_name == keys::LIFT_FIELDS)
        .ok_or_else(|| page("no LiftFields typed local"))?;
    let Value::List(banks) = &banks.value else {
        return Err(page("LiftFields isn't a list"));
    };
    let mut towers = BTreeMap::new();
    let mut heads = section.clone();
    for bank in banks.iter().filter_map(Value::as_map) {
        let Some(Value::Str(id)) = bank.get(field::ID) else {
            continue;
        };
        let Some(l) = Lift::of_id(id) else {
            continue;
        };
        let Some(tower) = tower_of(bank)? else { continue };
        let doors = sub(bank, field::DOORS)?;
        let face_x = number(doors, field::FACE)?;
        let door_x = number(doors, field::INWARD)?;
        let shaft = Rect::of(&head_points(&mut heads, &l.head_shaft())?)?;
        let landing = Rect::of(&head_points(&mut heads, &l.head_landing())?)?;
        let poly = ccw(&shaft);
        let face = if door_x > 0.0 {
            [poly[1], poly[2]]
        } else {
            [poly[3], poly[0]]
        };
        if face[0].x != face_x {
            return Err(page(format!(
                "{id}: LiftFields' face {face_x} isn't the shaft's door side {}",
                face[0].x
            )));
        }
        let door_w = number(doors, field::DOOR)?;
        // twice the middle on the lattice, halved in f64 (exact)
        let door_mid = Milli(2 * lattice(doors, field::A0)?.0 + lattice(doors, field::SIZE)?.0).to_f64() / 2.0;
        let (y0, y1) = (poly[0].y, poly[2].y);
        if door_mid - door_w / 2.0 < y0 || door_mid + door_w / 2.0 > y1 {
            return Err(page(format!(
                "{id}: LiftFields' door {door_w} about {door_mid} isn't within the shaft's face {y0} to {y1}"
            )));
        }
        let open = head_points(&mut heads, &l.stair())?
            .into_iter()
            .map(|(x, y)| Xy { x, y })
            .collect();
        towers.insert(
            tower,
            Heads {
                z: head_z(section, &l.head_shaft())?,
                stair: Stair { open },
                shaft: Shaft {
                    poly,
                    door_x: if door_x > 0.0 { 1 } else { -1 },
                    face,
                    wall_t: number(doors, field::WALL)?,
                    door_w,
                    door_mid,
                },
                landing: Landing { poly: ccw(&landing) },
            },
        );
    }
    Ok(Fact { schema: SCHEMA, towers })
}
