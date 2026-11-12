//! The rule, by construction: a tower's service lift (its shaft and landing heads, a rigid pair with the door side as
//! committed) stands clear of the hall's keep-outs, reserved first ([`Hall`]): each tower door's zone (its band along
//! the glass, the clear width and a frame each side, carried `CLEAR_PRIMARY` behind the glass's inner face), the hall's
//! floor less `CLEAR_AISLE`, the core, columns and jambs at `CLEAR_PRIMARY`, and the stair's cut at `CLEAR_PRIMARY`
//! (`_rect_gap`). The rungs, by least change, the first that clears winning ([`place`]):
//!
//! - **R0, keep**: the committed place.
//! - **R1, slide**: the least even slide along the lift's axis into its lobby, which shortens from its shaft end and
//!   keeps at least [`LOBBY`].
//! - **R2, re-place**: shaft offsets (dx, dy) round the stair (`_arrangement`'s reach), dx on the stud lattice, dy on
//!   it and at the offsets that put a passage on the committed passage's line; a candidate counts only when the B1
//!   lobby and passage fit there ([`crate::fit::lift_fit`]). The key: the passage's gallery end unchanged first, then
//!   `_arrangement`'s least plan box round the stair's cut, shaft and landing (to 1e-6), then the least reach across
//!   the gallery's axis away from the stair, then the centre (x, y). Only a passage on the committed line can end
//!   where the committed one does, so the first pass tries those offsets alone.
//!
//! A door along a plan axis is tested on the lattice (`Milli`), so a head exactly `CLEAR_PRIMARY` behind its glass
//! passes; a rotated door is tested in floats within `JOINT_TOL`. A second run on a placed lift keeps it (R0).

use geom::Milli;
use geom::pymath::pyround;
use luaupage::Map;

use crate::doors::{HallInputs, TowerDoor};
use crate::error::{Result, rule};
use crate::fit::{BOH, Fits, Fitted, Records, lift_fit, shaft_size};
use crate::geo::{Blocker, P, bbox, dirv, distance, gap, grow, inside, project};
use crate::house::House;
use crate::keep::{Gallery, Walls, blocks, find, gallery, point};
use crate::names::Lift;
use crate::place::{Place, Rung};
use crate::tables::{field, head_points, lobby_room};

/// `seoul_below_base.py:162`: a lift lobby's least depth in front of the doors (the house's 12 lift lobby door).
pub const LOBBY: f64 = 12.0;
/// The lattice step a slide keeps even, so half of it (the lobby's centre) stays on the lattice.
pub const EVEN: i64 = 2;
/// `_arrangement`'s key rounding (`round(..., 6)`).
const KEY_PLACES: i32 = 6;
/// `ARRIVAL_STEP`, a stud, on the lattice: R2's step.
const STUD: i64 = 1000;
/// A quarter turn, degrees.
const QUARTER: f64 = 90.0;
/// The Corridors table.
const CORRIDORS: &str = "Corridors";
/// A corridor's ends.
const ENDS: [&str; 2] = ["a", "b"];
/// The core's block name.
const CORE: &str = "core";
/// A column's block name.
const COLUMN: &str = "column";
/// A jamb's block name.
const JAMB: &str = "jamb";

/// A plan rect on the lattice: x0, x1, y0, y1.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Rect {
    /// The low x.
    pub x0: Milli,
    /// The high x.
    pub x1: Milli,
    /// The low y.
    pub y0: Milli,
    /// The high y.
    pub y1: Milli,
}

impl Rect {
    /// The rect round plan points.
    pub fn of(points: &[(f64, f64)]) -> Result<Self> {
        let xs = points.iter().map(|p| lat(p.0)).collect::<Result<Vec<_>>>()?;
        let ys = points.iter().map(|p| lat(p.1)).collect::<Result<Vec<_>>>()?;
        let lo = |v: &[Milli]| v.iter().copied().min().ok_or_else(|| rule("a head with no points"));
        let hi = |v: &[Milli]| v.iter().copied().max().ok_or_else(|| rule("a head with no points"));
        Ok(Self {
            x0: lo(&xs)?,
            x1: hi(&xs)?,
            y0: lo(&ys)?,
            y1: hi(&ys)?,
        })
    }

    /// The rect moved dx along x.
    #[must_use]
    pub fn moved(self, dx: Milli) -> Self {
        self.moved_by(dx, Milli(0))
    }

    /// The rect moved by (dx, dy).
    #[must_use]
    pub fn moved_by(self, dx: Milli, dy: Milli) -> Self {
        Self {
            x0: Milli(self.x0.0 + dx.0),
            x1: Milli(self.x1.0 + dx.0),
            y0: Milli(self.y0.0 + dy.0),
            y1: Milli(self.y1.0 + dy.0),
        }
    }

    /// Its corners, counter-clockwise from the low one.
    #[must_use]
    pub fn poly(&self) -> Vec<P> {
        let (x0, x1, y0, y1) = (self.x0.to_f64(), self.x1.to_f64(), self.y0.to_f64(), self.y1.to_f64());
        vec![(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    }

    /// Its centre.
    #[must_use]
    pub fn centre(&self) -> P {
        (
            (self.x0.to_f64() + self.x1.to_f64()) / 2.0,
            (self.y0.to_f64() + self.y1.to_f64()) / 2.0,
        )
    }
}

/// A float on the lattice.
fn lat(v: f64) -> Result<Milli> {
    Milli::from_f64(v).map_err(|e| rule(format!("{v} off the lattice: {e}")))
}

/// A door along a plan axis, on the lattice.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
struct Axis {
    /// Whether the glass runs along plan y (its normal along x).
    along_y: bool,
    /// The glass's inner face across that normal (x, or y).
    glass: Milli,
    /// The band's low end along the glass (the frame's outer edge).
    lo: Milli,
    /// Its high end.
    hi: Milli,
    /// +1 when the hall lies toward + of the normal's axis.
    inward: i64,
}

/// One door's zone (module doc).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Zone {
    /// The glass's start, the band's origin along the glass.
    a: P,
    /// The unit along the glass.
    e: P,
    /// The unit normal into the hall.
    n: P,
    /// The band's low end along `e` from `a`.
    lo: f64,
    /// Its high end.
    hi: f64,
    /// The lattice form, for a door along a plan axis.
    axis: Option<Axis>,
}

impl Zone {
    /// A door's zone: its glass segment widened by the frame each side, the hall on the side away from its centre.
    pub fn of(door: &TowerDoor) -> Result<Self> {
        let (a, b) = ((door.glass.a.x, door.glass.a.y), (door.glass.b.x, door.glass.b.y));
        let len = distance(a, b);
        if len <= 0.0 {
            return Err(rule("a door's glass has no length"));
        }
        let e = ((b.0 - a.0) / len, (b.1 - a.1) / len);
        let left = (-e.1, e.0);
        let out = (door.centre.x - a.0) * left.0 + (door.centre.y - a.1) * left.1;
        if out == 0.0 {
            return Err(rule(
                "a door's centre stands on its glass's inner face: no side for the hall",
            ));
        }
        let n = if out > 0.0 { (-left.0, -left.1) } else { left };
        let (ax, ay, bx, by) = (lat(a.0)?, lat(a.1)?, lat(b.0)?, lat(b.1)?);
        let axis = if ax == bx || ay == by {
            let along_y = ax == bx;
            let (s0, s1) = if along_y { (ay, by) } else { (ax, bx) };
            let frame = lat(door.frame)?;
            let normal = if along_y { n.0 } else { n.1 };
            Some(Axis {
                along_y,
                glass: if along_y { ax } else { ay },
                lo: Milli(s0.min(s1).0 - frame.0),
                hi: Milli(s0.max(s1).0 + frame.0),
                inward: if normal > 0.0 { 1 } else { -1 },
            })
        } else {
            None
        };
        Ok(Self {
            a,
            e,
            n,
            lo: -door.frame,
            hi: len + door.frame,
            axis,
        })
    }

    /// A head's least distance behind the glass, inward, when it crosses the zone's band along the glass (more than
    /// touching, by `tol` for a rotated door); none when it doesn't.
    #[must_use]
    pub fn behind(&self, r: &Rect, tol: f64) -> Option<f64> {
        if let Some(ax) = self.axis {
            let (lo, hi, n0, n1) = if ax.along_y {
                (r.y0, r.y1, r.x0, r.x1)
            } else {
                (r.x0, r.x1, r.y0, r.y1)
            };
            if !(lo < ax.hi && hi > ax.lo) {
                return None;
            }
            let d = if ax.inward > 0 {
                n0.0 - ax.glass.0
            } else {
                ax.glass.0 - n1.0
            };
            return Some(Milli(d).to_f64());
        }
        let pts = r.poly();
        let (u0, u1) = pts
            .iter()
            .map(|p| (p.0 - self.a.0) * self.e.0 + (p.1 - self.a.1) * self.e.1)
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), u| (a.min(u), b.max(u)));
        if !(u1 > self.lo + tol && u0 < self.hi - tol) {
            return None;
        }
        Some(
            pts.iter()
                .map(|p| (p.0 - self.a.0) * self.n.0 + (p.1 - self.a.1) * self.n.1)
                .fold(f64::INFINITY, f64::min),
        )
    }

    /// Whether a head enters the zone: it crosses the band less than `clear` behind the glass (on the lattice for a
    /// door along a plan axis, within `tol` for a rotated one).
    #[must_use]
    pub fn entered(&self, r: &Rect, clear: f64, tol: f64) -> bool {
        match (self.axis, self.behind(r, tol)) {
            (_, None) => false,
            (Some(_), Some(d)) => lat(d).ok() < lat(clear).ok(),
            (None, Some(d)) => d < clear - tol,
        }
    }
}

/// `_rect_gap`'s spans: a convex polygon's projections on its edge normals and on plan x and y.
fn spans(poly: &[P]) -> Vec<(P, (f64, f64))> {
    let mut axes: Vec<P> = (0..poly.len())
        .map(|i| {
            let (a, b) = (poly[i], poly[(i + 1) % poly.len()]);
            let l = distance(a, b);
            ((b.1 - a.1) / l, -(b.0 - a.0) / l)
        })
        .collect();
    axes.extend([(1.0, 0.0), (0.0, 1.0)]);
    axes.into_iter()
        .map(|ax| {
            let span = poly
                .iter()
                .map(|p| ax.0 * p.0 + ax.1 * p.1)
                .fold((f64::INFINITY, f64::NEG_INFINITY), |(a, b), v| (a.min(v), b.max(v)));
            (ax, span)
        })
        .collect()
}

/// `_rect_gap(spans, rect)`: the widest gap between the polygon and a plan rect along the spans' axes (never more
/// than their distance).
fn rect_gap(spans: &[(P, (f64, f64))], r: &Rect) -> f64 {
    let (x0, x1, y0, y1) = (r.x0.to_f64(), r.x1.to_f64(), r.y0.to_f64(), r.y1.to_f64());
    let (cx, cy, hx, hy) = ((x0 + x1) / 2.0, (y0 + y1) / 2.0, (x1 - x0) / 2.0, (y1 - y0) / 2.0);
    spans.iter().fold(f64::NEG_INFINITY, |best, &(ax, (lo, hi))| {
        let c = ax.0 * cx + ax.1 * cy;
        let rr = hx * ax.0.abs() + hy * ax.1.abs();
        best.max(c - rr - hi).max(lo - c - rr)
    })
}

/// The hall's keep-outs at the heads' level (module doc).
#[derive(Clone, Debug, PartialEq)]
pub struct Hall {
    /// Each door's zone.
    pub zones: Vec<Zone>,
    /// The hall's floor less `CLEAR_AISLE`.
    pub room: Vec<P>,
    /// The core, and the columns and jambs standing at the floor.
    pub uprights: Vec<Blocker>,
    /// The stair's cut.
    pub stair: Vec<P>,
    /// `CLEAR_PRIMARY`.
    pub clear: f64,
    /// `JOINT_TOL`.
    pub tol: f64,
}

impl Hall {
    /// The keep-outs of a tower's hall inputs round its stair's cut `stair`.
    pub fn new(inputs: &HallInputs, stair: Vec<P>, house: &House) -> Result<Self> {
        let zones = inputs.doors.iter().map(Zone::of).collect::<Result<Vec<_>>>()?;
        let outline: Vec<P> = inputs.hall.outline.iter().map(|p| (p[0], p[1])).collect();
        let z = inputs.hall.floor_z;
        let mut uprights = vec![Blocker {
            name: CORE.to_owned(),
            poly: inputs.core.iter().map(|p| (p[0], p[1])).collect(),
        }];
        for (name, list) in [(COLUMN, &inputs.columns), (JAMB, &inputs.jambs)] {
            for u in list.iter().filter(|u| u.z[0] <= z && z <= u.z[1]) {
                uprights.push(Blocker {
                    name: name.to_owned(),
                    poly: u.outline.iter().map(|p| (p[0], p[1])).collect(),
                });
            }
        }
        Ok(Self {
            zones,
            room: grow(&outline, -house.clear_aisle),
            uprights,
            stair,
            clear: house.clear_primary,
            tol: house.joint_tol,
        })
    }

    /// The first keep-out the heads (the shaft, then the landing) enter, or none.
    #[must_use]
    pub fn fails(&self, heads: &[Rect]) -> Option<String> {
        for (j, r) in heads.iter().enumerate() {
            if let Some(i) = self.zones.iter().position(|z| z.entered(r, self.clear, self.tol)) {
                return Some(format!("head {j} enters door {i}'s zone"));
            }
            if !inside(&r.poly(), &self.room) {
                return Some(format!("head {j} leaves the hall less CLEAR_AISLE"));
            }
            if let Some(u) = self
                .uprights
                .iter()
                .find(|u| gap(&r.poly(), &u.poly) < self.clear - self.tol)
            {
                return Some(format!("head {j} stands under CLEAR_PRIMARY off the {}", u.name));
            }
        }
        let g = self.stair_gap(heads);
        (g < self.clear - self.tol).then(|| format!("the heads stand {g} off the stair's cut, under CLEAR_PRIMARY"))
    }

    /// The heads' least `_rect_gap` to the stair's cut.
    #[must_use]
    pub fn stair_gap(&self, heads: &[Rect]) -> f64 {
        let sp = spans(&self.stair);
        heads.iter().map(|r| rect_gap(&sp, r)).fold(f64::INFINITY, f64::min)
    }

    /// Each door band a head crosses: (door, head, its distance behind the glass).
    #[must_use]
    pub fn clearances(&self, heads: &[Rect]) -> Vec<(usize, usize, f64)> {
        let mut out = Vec::new();
        for (i, z) in self.zones.iter().enumerate() {
            for (j, r) in heads.iter().enumerate() {
                if let Some(d) = z.behind(r, self.tol) {
                    out.push((i, j, d));
                }
            }
        }
        out
    }
}

/// R1: the least even slide (0 or more) along `door_x` that clears the hall, the lobby keeping [`LOBBY`] of its
/// depth `lobby_d`; none when no slide does.
#[must_use]
pub fn slide(hall: &Hall, heads: [Rect; 2], door_x: i64, lobby_d: f64) -> Option<Milli> {
    let most = lat(lobby_d - LOBBY).ok()?.0;
    let step = usize::try_from(EVEN).ok()?;
    (0..=most).step_by(step).map(Milli).find(|s| {
        let dx = Milli(door_x * s.0);
        hall.fails(&heads.map(|r| r.moved(dx))).is_none()
    })
}

/// The committed records R2 searches from.
struct Committed {
    /// The shaft and landing.
    heads: [Rect; 2],
    /// The door's side.
    door_x: i64,
    /// The passage's start and end.
    passage: (P, P),
}

/// What R2 reads besides the committed records.
struct Ground<'a> {
    /// The hall's keep-outs.
    hall: &'a Hall,
    /// The gallery.
    g: &'a Gallery,
    /// The B1 blocks.
    keep: &'a [Blocker],
    /// The shaft's walled size.
    size: (f64, f64),
    /// The walls.
    walls: &'a Walls,
}

/// A lift's place by the rungs (module doc), with R2's fits in floats; an error when no rung places it.
pub fn place(
    section: &Map,
    l: &Lift,
    tower: &str,
    inputs: &HallInputs,
    house: &House,
    walls: &Walls,
) -> Result<(Place, Option<Fits>)> {
    let mut s = section.clone();
    let shaft = Rect::of(&head_points(&mut s, &l.head_shaft())?)?;
    let landing = Rect::of(&head_points(&mut s, &l.head_landing())?)?;
    let stair = head_points(&mut s, &l.stair())?;
    let room = lobby_room(&mut s, l)?;
    let door_x = if landing.x0 >= shaft.x1 { 1 } else { -1 };
    let hall = Hall::new(inputs, stair, house)?;
    let heads = [shaft, landing];
    let placed = |rung, dx: Milli, dy: Milli, fit| Place {
        letter: l.letter.clone(),
        tower: tower.to_owned(),
        rung,
        dx,
        dy,
        shaft: shaft.moved_by(dx, dy),
        landing: landing.moved_by(dx, dy),
        door_x,
        fit,
    };
    if let Some(s) = slide(&hall, heads, door_x, room.d) {
        let rung = if s.0 == 0 { Rung::Keep } else { Rung::Slide };
        return Ok((placed(rung, Milli(door_x * s.0), Milli(0), None), None));
    }
    let pas = find(section, CORRIDORS, field::NAME, &l.passage())?;
    let committed = Committed {
        heads,
        door_x,
        passage: (point(pas.get(ENDS[0]))?, point(pas.get(ENDS[1]))?),
    };
    let g = gallery(section, l, walls)?;
    let keep = blocks(section, l, walls)?;
    let ground = Ground {
        hall: &hall,
        g: &g,
        keep: &keep,
        size: shaft_size(house.svc_shaft, walls),
        walls,
    };
    let (dx, dy, at) = replace(&ground, &committed)?.ok_or_else(|| rule(format!("{}: no rung places it", l.id())))?;
    let was = lift_fit(&g, shaft.centre(), door_x, ground.size, walls, &keep)
        .map_err(|why| rule(format!("{}: no fit at its committed place: {why}", l.id())))?;
    let fits = Fits { at, was };
    let records = Records {
        lobby_c: (room.cx, room.cy),
        lobby_d: room.d,
        start: committed.passage.0,
        end: committed.passage.1,
    };
    Ok((placed(Rung::Replace, dx, dy, Some(fits.lattice(&records)?)), Some(fits)))
}

/// A candidate's key after the passage's end (module doc): the box's area, the reach across the axis, the centre.
type Key = (f64, f64, Milli, Milli);

/// The stud offsets from `at` whose points lie in lo..hi.
fn studs(lo: f64, hi: f64, at: f64) -> Vec<Milli> {
    #[allow(clippy::cast_possible_truncation)]
    let (a, b) = ((lo - at).ceil() as i64, (hi - at).floor() as i64);
    (a..=b).map(|k| Milli(k * STUD)).collect()
}

/// R2 (module doc): (dx, dy, the fit), or none.
fn replace(gr: &Ground<'_>, c: &Committed) -> Result<Option<(Milli, Milli, Fitted)>> {
    let [shaft, landing] = c.heads;
    let sb = bbox(&gr.hall.stair);
    #[allow(clippy::cast_precision_loss)]
    let reach = gr.hall.clear + Milli(shaft.x1.0 - shaft.x0.0 + landing.x1.0 - landing.x0.0).to_f64();
    let c0 = shaft.centre();
    let dxs = studs(sb[0] - reach, sb[2] + reach, c0.0);
    let mut dys = studs(sb[1] - reach, sb[3] + reach, c0.1);
    let (a, b) = c.passage;
    let mut lines = Vec::new();
    if lat(a.1)? == lat(b.1)? {
        let off = gr.walls.wt + BOH / 2.0 + gr.size.0 / 2.0;
        for t in [a.1 - off, a.1, a.1 + off] {
            lines.push(lat(t - c0.1)?);
        }
    }
    dys.extend(lines.iter().copied());
    dys.sort();
    dys.dedup();
    let t = project(((sb[0] + sb[2]) / 2.0, (sb[1] + sb[3]) / 2.0), gr.g.o, gr.g.yaw).1;
    let side = if t >= 0.0 { 1.0 } else { -1.0 };
    let n = dirv(gr.g.yaw + QUARTER);
    let sn = (side * n.0, side * n.1);
    let mut cands: Vec<(Key, Milli, Milli)> = Vec::new();
    for &dx in &dxs {
        for &dy in &dys {
            let heads = [shaft.moved_by(dx, dy), landing.moved_by(dx, dy)];
            if gr.hall.fails(&heads).is_some() {
                continue;
            }
            let zone = [
                sb[0].min(heads[0].x0.to_f64()).min(heads[1].x0.to_f64()),
                sb[1].min(heads[0].y0.to_f64()),
                sb[2].max(heads[0].x1.to_f64()).max(heads[1].x1.to_f64()),
                sb[3].max(heads[0].y1.to_f64()),
            ];
            let area = pyround((zone[2] - zone[0]) * (zone[3] - zone[1]), KEY_PLACES);
            let corners = [
                (zone[0], zone[1]),
                (zone[2], zone[1]),
                (zone[2], zone[3]),
                (zone[0], zone[3]),
            ];
            let least = corners
                .iter()
                .map(|p| sn.0 * (p.0 - gr.g.o.0) + sn.1 * (p.1 - gr.g.o.1))
                .fold(f64::INFINITY, f64::min);
            let centre = heads[0].centre();
            cands.push((
                (area, pyround(-least, KEY_PLACES), lat(centre.0)?, lat(centre.1)?),
                dx,
                dy,
            ));
        }
    }
    cands.sort_by(|p, q| p.0.partial_cmp(&q.0).unwrap_or(std::cmp::Ordering::Equal));
    let end = (lat(b.0)?, lat(b.1)?);
    let tol = lat(seoul_core::tolerance::OVERLAP_TOL)?.0;
    let fit_at = |dx: Milli, dy: Milli| {
        let ctr = shaft.moved_by(dx, dy).centre();
        lift_fit(gr.g, ctr, c.door_x, gr.size, gr.walls, gr.keep).ok()
    };
    for &(_, dx, dy) in cands.iter().filter(|cand| lines.contains(&cand.2)) {
        if let Some(f) = fit_at(dx, dy) {
            let e = (lat(f.passage.end.0)?, lat(f.passage.end.1)?);
            if (e.0.0 - end.0.0).abs() <= tol && (e.1.0 - end.1.0).abs() <= tol {
                return Ok(Some((dx, dy, f)));
            }
        }
    }
    Ok(cands
        .iter()
        .find_map(|&(_, dx, dy)| fit_at(dx, dy).map(|f| (dx, dy, f))))
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]
    use super::*;
    use crate::doors::{FIXTURE, read};

    /// The Python's NEEDLE shaft and landing (the committed Below Heads before the move).
    fn python_heads() -> [Rect; 2] {
        let shaft = Rect::of(&[(1993.507, -153.5), (2013.507, -138.5)]).unwrap();
        let landing = Rect::of(&[(2013.507, -153.5), (2025.507, -138.5)]).unwrap();
        [shaft, landing]
    }

    /// The Python's NEEDLE lobby depth before the move.
    const PYTHON_LOBBY_D: f64 = 45.0;

    fn repo() -> std::path::PathBuf {
        std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
    }

    /// NEEDLE's hall round its committed stair's cut.
    fn needle_hall() -> Hall {
        let house = House::read(&kit::Kit::load(&repo()).unwrap()).unwrap();
        let halls = read(&std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE)).unwrap();
        let mut pages = crate::pages::Pages::read(&repo().join(crate::node::PAGES_DIR)).unwrap();
        let mut section = pages.section_mut().unwrap().clone();
        let stair = head_points(&mut section, &Lift::new("A").stair()).unwrap();
        Hall::new(&halls["Needle"], stair, &house).unwrap()
    }

    #[test]
    fn the_python_shaft_slides_to_clear_primary_behind_the_north_door() {
        let hall = needle_hall();
        let heads = python_heads();
        assert!(hall.fails(&heads).unwrap().contains("door"));
        let dx = slide(&hall, heads, 1, PYTHON_LOBBY_D).unwrap();
        assert_eq!(dx, Milli(14_060));
        let moved = heads.map(|r| r.moved(dx));
        assert_eq!(
            slide(&hall, moved, 1, PYTHON_LOBBY_D - dx.to_f64()),
            Some(Milli(0)),
            "a second run keeps it"
        );
    }

    #[test]
    fn a_head_behind_every_zone_enters_none() {
        let hall = needle_hall();
        let [shaft, _] = python_heads();
        let deep = shaft.moved(Milli(30_000));
        assert!(hall.zones.iter().all(|z| !z.entered(&deep, hall.clear, hall.tol)));
    }
}
