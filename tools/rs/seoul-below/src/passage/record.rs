//! A Corridor record (contract "Layout records", the Below section's `Corridors` table): read from the section page,
//! written back to it, and built for a service lift's passage from its place (`seoul_below_base.corridor`,
//! `open_corridor`, `door_to_corridor` and `_build_lift`'s passage half, `seoul_below_base.py:630` to 678 and
//! `seoul_below_slots.py:412` to 440). Every number is on the page lattice, as the page holds it.

use geom::pymath::{degrees, hypot, radians};
use luaupage::{Map, Value};
use serde::{Deserialize, Serialize};

use crate::error::{Result, page, rule};
use crate::passage::page::{lat, maps, num, number, point, text};
use crate::passage::values::key;
use crate::place::{Lobby, Passage};
use crate::shell::record::Side;

/// `open_corridor`'s tolerance on a point inside the clear width (`seoul_below_base.py:651`).
const END_TOL: f64 = 1e-6;
/// A quarter turn: a frame's v off its u.
const QUARTER: f64 = 90.0;

/// The wall an opening is in: a side wall (L left of a to b, R right) or an end (A at a, B at b).
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Wall {
    /// `L`.
    L,
    /// `R`.
    R,
    /// `A`.
    A,
    /// `B`.
    B,
}

impl Wall {
    /// Every wall, in no order.
    pub const ALL: [Self; 4] = [Self::L, Self::R, Self::A, Self::B];

    /// The record's name for it.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::L => "L",
            Self::R => "R",
            Self::A => "A",
            Self::B => "B",
        }
    }

    /// The wall a record names.
    #[must_use]
    pub fn parse(text: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|w| w.name() == text)
    }
}

/// An opening in a corridor's wall.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Opening {
    /// Its wall.
    pub side: Wall,
    /// Its centre's s along the corridor from a.
    pub s: f64,
    /// Its width.
    pub width: f64,
    /// Its height over the floor.
    pub height: f64,
    /// What it leads to.
    pub to: String,
    /// Its plate's words (ko, en); empty where the corridor's names choose them.
    pub sign: (String, String),
}

/// A Corridor record.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Corridor {
    /// Its name.
    pub name: String,
    /// Its kind.
    pub kind: String,
    /// Its level.
    pub level: String,
    /// Its start.
    pub a: (f64, f64),
    /// Its end.
    pub b: (f64, f64),
    /// Its clear width.
    pub width: f64,
    /// Its finished floor.
    pub z: f64,
    /// Its floor to lining.
    pub h: f64,
    /// Its openings, in order.
    pub openings: Vec<Opening>,
    /// Its class.
    pub class: String,
}

impl Opening {
    /// An opening from its record.
    fn read(m: &Map, what: &str) -> Result<Self> {
        let side = text(m, key::SIDE, what)?;
        let sign = match m.get(key::SIGN) {
            Some(Value::Map(s)) => (text(s, key::KO, what)?, text(s, key::EN, what)?),
            _ => (String::new(), String::new()),
        };
        Ok(Self {
            side: Wall::parse(&side).ok_or_else(|| page(format!("{what}: an opening's side {side}")))?,
            s: num(m, key::S, what)?,
            width: num(m, key::WIDTH, what)?,
            height: num(m, key::HEIGHT, what)?,
            to: text(m, key::TO, what)?,
            sign,
        })
    }

    /// Its record, in the page's field order.
    fn value(&self) -> Result<Value> {
        let sign = Map::from_entries([
            (key::KO.to_owned(), Value::Str(self.sign.0.clone())),
            (key::EN.to_owned(), Value::Str(self.sign.1.clone())),
        ])?;
        Ok(Value::Map(Map::from_entries([
            (key::SIDE.to_owned(), Value::Str(self.side.name().to_owned())),
            (key::S.to_owned(), number(self.s)?),
            (key::WIDTH.to_owned(), number(self.width)?),
            (key::HEIGHT.to_owned(), number(self.height)?),
            (key::TO.to_owned(), Value::Str(self.to.clone())),
            (key::SIGN.to_owned(), Value::Map(sign)),
        ])?))
    }
}

impl Corridor {
    /// A corridor from its record.
    pub fn from_map(m: &Map) -> Result<Self> {
        let name = text(m, key::NAME, key::CORRIDORS)?;
        let what = name.as_str();
        Ok(Self {
            kind: text(m, key::KIND, what)?,
            level: text(m, key::LEVEL, what)?,
            a: point(m, key::A, what)?,
            b: point(m, key::B, what)?,
            width: num(m, key::WIDTH, what)?,
            z: num(m, key::Z, what)?,
            h: num(m, key::H, what)?,
            openings: maps(m, key::OPENINGS)
                .map(|o| Opening::read(o, what))
                .collect::<Result<_>>()?,
            class: text(m, key::CLASS, what)?,
            name,
        })
    }

    /// The corridor named `name` in the section's `Corridors`.
    pub fn read(section: &Map, name: &str) -> Result<Self> {
        let m = maps(section, key::CORRIDORS)
            .find(|m| matches!(m.get(key::NAME), Some(Value::Str(s)) if s == name))
            .ok_or_else(|| page(format!("Corridors has no {name}")))?;
        Self::from_map(m)
    }

    /// Writes its ends and openings over its record in the section's `Corridors` (its other fields stay).
    pub fn put(&self, section: &mut Map) -> Result<()> {
        let Some(Value::List(items)) = section.get_mut(key::CORRIDORS) else {
            return Err(page("the section has no Corridors list"));
        };
        let m = items
            .iter_mut()
            .find_map(|i| match i {
                Value::Map(m) if matches!(m.get(key::NAME), Some(Value::Str(s)) if *s == self.name) => Some(m),
                _ => None,
            })
            .ok_or_else(|| page(format!("Corridors has no {}", self.name)))?;
        for (k, (x, y)) in [(key::A, self.a), (key::B, self.b)] {
            *m.get_mut(k).ok_or_else(|| page(format!("{} has no {k}", self.name)))? =
                Value::List(vec![number(x)?, number(y)?]);
        }
        let openings = self.openings.iter().map(Opening::value).collect::<Result<_>>()?;
        *m.get_mut(key::OPENINGS)
            .ok_or_else(|| page(format!("{} has no openings", self.name)))? = Value::List(openings);
        Ok(())
    }

    /// The openings in `side`.
    pub fn side_openings(&self, side: Wall) -> impl Iterator<Item = &Opening> {
        self.openings.iter().filter(move |o| o.side == side)
    }

    /// `open_corridor(cor, p, width, to, height, sign)`: an opening at plan point p, in a side wall or an end.
    fn open(&mut self, p: (f64, f64), width: f64, to: &str, height: f64) {
        let yaw = heading(self.a, self.b);
        let (s, t) = project(p, self.a, yaw);
        let length = hypot(self.b.0 - self.a.0, self.b.1 - self.a.1);
        let side = if t.abs() < self.width / 2.0 - END_TOL {
            if s < length / 2.0 { Wall::A } else { Wall::B }
        } else if t > 0.0 {
            Wall::L
        } else {
            Wall::R
        };
        self.openings.push(Opening {
            side,
            s,
            width,
            height,
            to: to.to_owned(),
            sign: (String::new(), String::new()),
        });
    }

    /// The passage `committed` (a service lift's, its last opening the gallery's) rebuilt from the lift's lobby and
    /// passage (`_build_lift`): from `pas.start` to `pas.end`, the lobby's door (`lobby_name`, a door `door_w` wide in
    /// the lobby's wall) first, then the gallery's opening at its end, each `door_h` high; every number on the
    /// lattice. The lobby's kind signs no plate (`ROOM_SIGNS` has no lobby), so the corridor's names choose its words.
    pub fn passage(
        committed: &Self,
        (lobby, lobby_name, door_w): (&Lobby, &str, f64),
        pas: &Passage,
        door_h: f64,
    ) -> Result<Self> {
        let gallery = committed.openings.last().filter(|o| o.side == Wall::B).ok_or_else(|| {
            rule(format!(
                "{}'s last opening isn't the gallery's at its end",
                committed.name
            ))
        })?;
        let (start, end) = (
            (pas.start.x.to_f64(), pas.start.y.to_f64()),
            (pas.end.x.to_f64(), pas.end.y.to_f64()),
        );
        let mut out = Self {
            a: start,
            b: end,
            openings: Vec::new(),
            ..committed.clone()
        };
        let door = if pas.beside {
            side_point(lobby, pas.side, pas.s.to_f64())
        } else {
            start
        };
        out.open(door, door_w, lobby_name, door_h);
        out.open(end, committed.width, &gallery.to.clone(), door_h);
        for o in &mut out.openings {
            o.s = lat(o.s)?;
            o.width = lat(o.width)?;
            o.height = lat(o.height)?;
        }
        Ok(out)
    }
}

/// `dirv(deg)`.
fn dirv(deg: f64) -> (f64, f64) {
    let a = radians(deg);
    (a.cos(), a.sin())
}

/// `heading(a, b)`.
fn heading(a: (f64, f64), b: (f64, f64)) -> f64 {
    degrees((b.1 - a.1).atan2(b.0 - a.0))
}

/// `project(p, a, yaw)`: (s along yaw from a, t to its left).
fn project(p: (f64, f64), a: (f64, f64), yaw: f64) -> (f64, f64) {
    let (d, n) = (dirv(yaw), dirv(yaw + QUARTER));
    let q = (p.0 - a.0, p.1 - a.1);
    (q.0 * d.0 + q.1 * d.1, q.0 * n.0 + q.1 * n.1)
}

/// `side_point(r, side, s)`: the point s along a lobby's side from its middle, on its clear face.
fn side_point(r: &Lobby, side: Side, s: f64) -> (f64, f64) {
    let (w, d) = (r.w.to_f64(), r.d.to_f64());
    let (u, v) = match side {
        Side::UMinus => (-w / 2.0, s),
        Side::UPlus => (w / 2.0, s),
        Side::VMinus => (s, -d / 2.0),
        Side::VPlus => (s, d / 2.0),
    };
    let yaw = r.yaw.to_f64();
    let (dd, n) = (dirv(yaw), dirv(yaw + QUARTER));
    let c = (r.c.x.to_f64(), r.c.y.to_f64());
    (c.0 + u * dd.0 + v * n.0, c.1 + u * dd.1 + v * n.1)
}
