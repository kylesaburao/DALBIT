//! The corridor's Meta rows (`seoul_below_corridor.Ids`, `_collinear` and `Run._metas`, `seoul_below_corridor.py:330`
//! to 399): a side wall, the slab and the tray keep the id of an archive object they lie along; every other piece is a
//! house id, `house.basement.<role>.<nnn>`, numbered per role from the corridor module's counter. The counters' values
//! at a corridor are its seeds, read from its committed Meta rows ([`seeds`]).

use std::collections::BTreeMap;

use geom::Vec2;
use seoul_core::Archive;
use seoul_core::Frames;
use seoul_core::rows::Meta;
use seoul_core::rows::house::house_id;

use crate::error::{Result, rule};
use crate::names::kit::GROUP;
use crate::passage::chord::Chord;
use crate::passage::dims::Dims;
use crate::passage::values::{archive, role};
use crate::shell::frame::Sink;

/// A house id's parts: `house`, the group, the role, the number.
const ID_PARTS: usize = 4;

/// An archive role's objects as plan lines (each outline's first and last point), in id order.
#[derive(Clone, Debug, Default)]
pub struct Lines {
    /// (id, first point, last point) per role.
    by_role: BTreeMap<&'static str, Vec<(String, Vec2, Vec2)>>,
}

impl Lines {
    /// The lines of the roles the corridor matches (`ROLE_WALL`, `ROLE_FLOOR`, `ROLE_CABLE`).
    #[must_use]
    pub fn of(arc: &Archive, frames: &Frames) -> Self {
        let mut by_role = BTreeMap::new();
        for r in [archive::WALL, archive::FLOOR, archive::CABLE] {
            let lines = arc
                .role(r)
                .into_iter()
                .filter_map(|o| {
                    let pts = frames.outline(o);
                    Some((o.id.clone(), *pts.first()?, *pts.last()?))
                })
                .collect();
            by_role.insert(r, lines);
        }
        Self { by_role }
    }

    /// `_collinear(ctx, role, p0, p1, tol)`: the id of an object of `role` along the plan line p0 to p1 within tol.
    #[must_use]
    pub fn collinear(&self, r: &str, p0: (f64, f64), p1: (f64, f64), tol: f64) -> Option<&str> {
        let dv = (p1.0 - p0.0, p1.1 - p0.1);
        let length = geom::pymath::hypot(dv.0, dv.1);
        self.by_role.get(r)?.iter().find_map(|(id, a, b)| {
            let rel = |q: &Vec2| (q.x - p0.0, q.y - p0.1);
            let (qa, qb) = (rel(a), rel(b));
            let off = |q: (f64, f64)| (dv.0 * q.1 - dv.1 * q.0).abs() / length;
            let mut along = [
                (qa.0 * dv.0 + qa.1 * dv.1) / length,
                (qb.0 * dv.0 + qb.1 * dv.1) / length,
            ];
            along.sort_by(f64::total_cmp);
            (off(qa).max(off(qb)) <= tol && along[1] > 0.0 && along[0] < length).then_some(id.as_str())
        })
    }
}

/// A house id's role and number, for `group`.
fn house_role(sid: &str) -> Option<(&str, u32)> {
    let parts: Vec<&str> = sid.split('.').collect();
    match parts.as_slice() {
        [_, g, r, n] if parts.len() == ID_PARTS && *g == GROUP => Some((r, n.parse().ok()?)),
        _ => None,
    }
}

/// Each role's counter at the corridor named `placement`: the least house number among its committed Meta rows.
pub fn seeds<'m>(metas: impl IntoIterator<Item = &'m Meta>, placement: &str) -> BTreeMap<String, u32> {
    let mut out: BTreeMap<String, u32> = BTreeMap::new();
    for m in metas.into_iter().filter(|m| m.placement == placement) {
        if let Some((r, n)) = house_role(&m.source_id) {
            let e = out.entry(r.to_owned()).or_insert(n);
            *e = (*e).min(n);
        }
    }
    out
}

/// The corridor's Meta rows by role (`_metas`): the left and right walls, the slab, the tray, then the house roles.
#[derive(Clone, Debug)]
pub struct Metas {
    /// The left wall's.
    pub left: u32,
    /// The right wall's.
    pub right: u32,
    /// The slab's.
    pub slab: u32,
    /// The tray's.
    pub tray: u32,
    /// The house roles' (`role::HOUSE`).
    house: BTreeMap<&'static str, u32>,
}

impl Metas {
    /// A house role's Meta row.
    pub fn of(&self, r: &'static str) -> Result<u32> {
        self.house
            .get(r)
            .copied()
            .ok_or_else(|| rule(format!("no Meta row for the role {r}")))
    }
}

/// The counters while minting.
struct Counter<'s> {
    seeds: &'s BTreeMap<String, u32>,
    used: BTreeMap<&'static str, u32>,
}

impl Counter<'_> {
    /// `Ids.house(role, component, placement)`.
    fn house(&mut self, sink: &mut Sink, r: &'static str, component: &str, placement: &str) -> Result<u32> {
        let seed = *self.seeds.get(r).ok_or_else(|| {
            rule(format!(
                "{placement} has no committed house id of role {r} to number from"
            ))
        })?;
        let k = self.used.entry(r).or_insert(0);
        let n = seed + *k;
        *k += 1;
        Ok(sink.w.meta(&house_id(GROUP, r, n), GROUP, component, placement)?)
    }

    /// `Ids.either(found, role, component, placement)`.
    fn either(
        &mut self,
        sink: &mut Sink,
        found: Option<&str>,
        r: &'static str,
        component: &str,
        placement: &str,
    ) -> Result<u32> {
        match found {
            Some(id) => Ok(sink.w.meta(id, GROUP, component, placement)?),
            None => self.house(sink, r, component, placement),
        }
    }
}

/// `Run._metas()`: the corridor's Meta rows, minted in its order into the sink's writer.
pub fn metas(sink: &mut Sink, ch: &Chord, d: &Dims, lines: &Lines, seeds: &BTreeMap<String, u32>) -> Result<Metas> {
    let name = ch.rec.name.as_str();
    let mut c = Counter {
        seeds,
        used: BTreeMap::new(),
    };
    let pt = |u: f64, v: f64| {
        let n = (-ch.d.1, ch.d.0);
        (ch.rec.a.0 + u * ch.d.0 + v * n.0, ch.rec.a.1 + u * ch.d.1 + v * n.1)
    };
    let mut walls = [0; 2];
    for (k, sgn) in [1.0, -1.0].into_iter().enumerate() {
        let v = sgn * (ch.w / 2.0 + d.t / 2.0);
        let found = lines.collinear(archive::WALL, pt(0.0, v), pt(ch.l, v), d.t);
        walls[k] = c.either(sink, found, role::WALL, role::WALL, name)?;
    }
    let (a, b) = (ch.rec.a, ch.rec.b);
    let found = lines.collinear(archive::FLOOR, a, b, d.t);
    let slab = c.either(sink, found, role::SLAB, role::FLOOR, name)?;
    let found = lines.collinear(archive::CABLE, a, b, ch.w / 2.0);
    let tray = c.either(sink, found, role::TRAY, role::CABLE_TRAY, name)?;
    let mut house = BTreeMap::new();
    for r in role::HOUSE {
        house.insert(r, c.house(sink, r, r, name)?);
    }
    Ok(Metas {
        left: walls[0],
        right: walls[1],
        slab,
        tray,
        house,
    })
}
