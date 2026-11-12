//! What a re-placed lift's B1 lobby and passage keep clear of, read from the committed Below section
//! (`seoul_below_clear.blocks(L, "L1", skip=(gallery,))` on the page's records): every L1 room grown by the room wall,
//! corridor grown by the corridor wall, stair well grown by the room wall, lift shaft standing at L1, riser well and
//! vestibule, the stage pit, and the other towers' raft slots. The lift's own records (its lobby, passage and shaft)
//! and its gallery are skipped: the Python fitted the lift before it built them. The walls and the gallery's width come
//! from their homes ([`Walls::read`]).

use std::path::Path;

use kit::Kit;
use luaupage::{Map, Value};
use seoul_core::{Archive, Frames};

use crate::error::{Result, page};
use crate::geo::{Blocker, P, grow, ngon, rect_poly, seg_poly};
use crate::house::House;
use crate::names::{Lift, keys};
use crate::tables::field;

/// The level the lobby and passage stand on.
pub const L1: &str = "L1";
/// The archive's corridor wall (`Layout.WT`'s source, `seoul_below_base.py:587`).
const TUNNEL_WALL: &str = "basement.service_tunnel_wall.001";
/// The archive's gallery route (`Layout.GW`'s source).
const ROUTE: &str = "basement.underground_route.001";
/// The section's level table.
const LEVELS: &str = "Levels";
/// The galleries' table.
const GALLERIES: &str = "Galleries";
/// The risers' table.
const RISERS: &str = "Risers";
/// The pit's table.
const PIT: &str = "Pit";
/// The raft slots' table.
const RAFT_SLOTS: &str = "RaftSlots";
/// The Stairs table.
const STAIRS: &str = "Stairs";
/// The Corridors table.
const CORRIDORS: &str = "Corridors";
/// A record's level.
const LEVEL: &str = "level";
/// A level span's separator (`"L1-L2"`: a stair through both).
const LEVEL_SPAN: char = '-';
/// A stair's well.
const WELL: &str = "well";
/// A riser's vestibule.
const VESTIBULE: &str = "vestibule";
/// A corridor's ends.
const ENDS: [&str; 2] = ["a", "b"];
/// A record's width.
const WIDTH: &str = "width";
/// A stop list.
const STOPS: &str = "stops";
/// A gallery's key and tower.
const KEY: &str = "key";
/// A gallery's or raft slot's tower.
const TOWER: &str = "tower";
/// A raft slot's outline.
const POLY: &str = "poly";
/// The pit's radius, wall and sides.
const PIT_FIELDS: [&str; 3] = ["r", "t", "sides"];
/// The pit's first vertex's yaw.
const VERTEX_YAW: &str = "vertex_yaw";
/// The pit's block name.
const PIT_NAME: &str = "pit";
/// A riser well's block name, `{}` its compound.
const RISER_WELL: &str = "Riser well T0{}";
/// A riser's compound.
const COMPOUND: &str = "compound";
/// A raft slot's block name, `{}` its tower.
const SLOT_NAME: &str = "raft slot {}";
/// `blocks`' tolerance on a lift's stop z (`TOL`).
const Z_TOL: f64 = 1e-6;

/// The walls the fit reads: `Layout.WT` (a corridor's), `Layout.RWT` (a room's, a well's and a shaft's) and
/// `Layout.GW` (a gallery's clear width).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Walls {
    /// WT.
    pub wt: f64,
    /// RWT.
    pub rwt: f64,
    /// GW.
    pub gw: f64,
}

impl Walls {
    /// The walls from the archive under `repo` and the house's `PARTITION_T` (`Layout.__init__`).
    pub fn read(repo: &Path, house: &House) -> Result<Self> {
        let archive = Archive::load(repo)?;
        let frames = Frames::load(repo)?;
        let wall = match &archive.object(TUNNEL_WALL)?.geometry {
            seoul_core::archive::Geometry::Beam { section_width_m, .. } => *section_width_m,
            _ => return Err(page(format!("{TUNNEL_WALL} isn't a beam"))),
        };
        let route = match &archive.object(ROUTE)?.geometry {
            seoul_core::archive::Geometry::Polyline { width_m, .. } => *width_m,
            _ => return Err(page(format!("{ROUTE} isn't a polyline"))),
        };
        Ok(Self {
            wt: frames.studs(wall),
            rwt: house.wall_t,
            gw: frames.studs(route - wall),
        })
    }

    /// The walls as [`Walls::read`] gives them, the archive and Kit loaded from `repo`.
    pub fn load(repo: &Path) -> Result<Self> {
        Self::read(repo, &House::read(&Kit::load(repo)?)?)
    }
}

/// A gallery (`L.gallery[key]`): its axis's origin and yaw, and its clear width.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Gallery {
    /// A point on its axis (its corridor's `a`).
    pub o: P,
    /// Its axis's yaw, plan degrees.
    pub yaw: f64,
    /// Its clear width.
    pub width: f64,
}

/// A map's number.
pub fn num(m: &Map, key: &str) -> Result<f64> {
    match m.get(key) {
        Some(Value::Number(n)) => Ok(n.value()),
        _ => Err(page(format!("no number {key}"))),
    }
}

/// A map's string.
pub fn text<'m>(m: &'m Map, key: &str) -> Option<&'m str> {
    match m.get(key) {
        Some(Value::Str(s)) => Some(s),
        _ => None,
    }
}

/// A point value `{ x, y }`.
pub fn point(v: Option<&Value>) -> Result<P> {
    let rows = v.and_then(|v| match v {
        Value::List(items) => Some(Value::List(vec![Value::List(items.clone())]).to_rows()?),
        _ => None,
    });
    match rows.as_deref() {
        Some([row]) if row.len() == 2 => Ok((row[0].value(), row[1].value())),
        _ => Err(page("a point isn't x, y")),
    }
}

/// A list of points `{ { x, y }, ... }`.
pub fn points(v: Option<&Value>) -> Result<Vec<P>> {
    let rows = v
        .and_then(Value::to_rows)
        .ok_or_else(|| page("an outline isn't x, y rows"))?;
    rows.iter()
        .map(|r| match r.as_slice() {
            [x, y] => Ok((x.value(), y.value())),
            _ => Err(page("an outline point isn't x, y")),
        })
        .collect()
}

/// The records of a section list.
pub fn list<'m>(section: &'m Map, key: &str) -> Result<Vec<&'m Map>> {
    match section.get(key) {
        Some(Value::List(items)) => Ok(items.iter().filter_map(Value::as_map).collect()),
        _ => Err(page(format!("no list {key}"))),
    }
}

/// The record of a section list whose `field` is `value`.
pub fn find<'m>(section: &'m Map, key: &str, field: &str, value: &str) -> Result<&'m Map> {
    list(section, key)?
        .into_iter()
        .find(|m| text(m, field) == Some(value))
        .ok_or_else(|| page(format!("{key} has no record {value}")))
}

/// A box record `{cx, cy, yaw, w, d}` as its outline.
pub fn box_poly(m: &Map) -> Result<Vec<P>> {
    Ok(rect_poly(
        (num(m, field::CX)?, num(m, field::CY)?),
        num(m, field::YAW)?,
        num(m, field::W)?,
        num(m, field::D)?,
    ))
}

/// The boxes of a value that is a box record or a list of them.
fn boxes(v: Option<&Value>) -> Vec<&Map> {
    match v {
        Some(Value::Map(m)) if !m.is_empty() => vec![m],
        Some(Value::List(items)) => items.iter().filter_map(Value::as_map).collect(),
        _ => Vec::new(),
    }
}

/// Lift `l`'s gallery (its Corridor record's axis, the archive's clear width).
pub fn gallery(section: &Map, l: &Lift, walls: &Walls) -> Result<Gallery> {
    let g = find(section, CORRIDORS, field::NAME, &l.gallery())?;
    let (a, b) = (point(g.get(ENDS[0]))?, point(g.get(ENDS[1]))?);
    Ok(Gallery {
        o: a,
        yaw: crate::geo::heading(a, b),
        width: walls.gw,
    })
}

/// The tower name lift `l`'s gallery serves (`Galleries[key].tower`, as RaftSlots name it).
pub fn tower_name<'m>(section: &'m Map, l: &Lift) -> Result<&'m str> {
    let g = find(section, GALLERIES, KEY, &l.letter)?;
    text(g, TOWER).ok_or_else(|| page(format!("gallery {} has no tower", l.letter)))
}

/// The blocks (module doc) lift `l`'s lobby and passage keep clear of.
pub fn blocks(section: &Map, l: &Lift, walls: &Walls) -> Result<Vec<Blocker>> {
    let skip = [l.lobby(), l.passage(), l.gallery(), l.id()];
    let mut out = Vec::new();
    let mut push = |name: &str, poly: Vec<P>| {
        if !skip.iter().any(|s| s == name) {
            out.push(Blocker {
                name: name.to_owned(),
                poly,
            });
        }
    };
    let on_l1 = |m: &Map| text(m, LEVEL) == Some(L1);
    for r in list(section, keys::ROOMS)?.into_iter().filter(|m| on_l1(m)) {
        push(text(r, field::NAME).unwrap_or_default(), grow(&box_poly(r)?, walls.rwt));
    }
    for c in list(section, CORRIDORS)?.into_iter().filter(|m| on_l1(m)) {
        let poly = seg_poly(point(c.get(ENDS[0]))?, point(c.get(ENDS[1]))?, num(c, WIDTH)?);
        push(text(c, field::NAME).unwrap_or_default(), grow(&poly, walls.wt));
    }
    for st in list(section, STAIRS)? {
        let level = text(st, LEVEL).unwrap_or_default();
        if level == L1 || level.contains(LEVEL_SPAN) {
            for w in boxes(st.get(WELL)) {
                push(
                    text(st, field::NAME).unwrap_or_default(),
                    grow(&box_poly(w)?, walls.rwt),
                );
            }
        }
    }
    let levels = section
        .get(LEVELS)
        .and_then(Value::as_map)
        .ok_or_else(|| page("no Levels"))?;
    let floor = num(levels, L1)?;
    for lf in list(section, keys::LIFTS)? {
        let zs = list(lf, STOPS)?
            .into_iter()
            .map(|s| num(s, field::Z))
            .collect::<Result<Vec<_>>>()?;
        let (lo, hi) = zs
            .iter()
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), &z| (a.min(z), b.max(z)));
        if lo - Z_TOL <= floor && floor <= hi + Z_TOL {
            let shaft = lf
                .get(field::SHAFT)
                .and_then(Value::as_map)
                .ok_or_else(|| page("a lift with no shaft"))?;
            push(text(lf, field::ID).unwrap_or_default(), box_poly(shaft)?);
        }
    }
    for rz in list(section, RISERS)? {
        let name = RISER_WELL.replace("{}", &num(rz, COMPOUND)?.to_string());
        for w in boxes(rz.get(WELL)) {
            push(&name, grow(&box_poly(w)?, walls.wt));
        }
        for v in boxes(rz.get(VESTIBULE)) {
            push(text(v, field::NAME).unwrap_or_default(), grow(&box_poly(v)?, walls.rwt));
        }
    }
    if let Some(pit) = section.get(PIT).and_then(Value::as_map) {
        let [r, t, sides] = PIT_FIELDS.map(|k| num(pit, k));
        let n = sides?;
        let half = std::f64::consts::PI / n;
        let r_vertex = r? + t? / 2.0 / half.cos();
        let sides = u32::try_from(n as i64).map_err(|_| page("the pit's sides"))?;
        push(
            PIT_NAME,
            ngon(
                (num(pit, field::CX)?, num(pit, field::CY)?),
                r_vertex,
                sides,
                num(pit, VERTEX_YAW)?,
            ),
        );
    }
    let own = tower_name(section, l)?;
    for slot in list(section, RAFT_SLOTS)? {
        let tower = text(slot, TOWER).unwrap_or_default();
        if tower != own {
            push(&SLOT_NAME.replace("{}", tower), points(slot.get(POLY))?);
        }
    }
    Ok(out)
}
