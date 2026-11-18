//! One floor's walk grid as `npc_approaches.py`'s `Floor` reads it: named obstacles in 8-stud buckets (what
//! `gap_at` reports), the clearance at a grid point, the max-bottleneck search from the arrival point (`widest`), and
//! the grid points round a target (`around`, `target_best`).
//!
//! The walk rule's distances and flood are [`crate::checks::walk`]'s ([`Field`]); this module adds the names and the
//! Python's bucket membership, which decides which two obstacles `gap_at` can name, and the dense bottleneck arrays.

use std::cmp::Ordering;
use std::collections::{BinaryHeap, HashMap};

use geom::pymath::hypot_312;

use crate::checks::walk::{Field, Obstacles, arrival, need, snap, walk_obstacles};
use crate::consts::{COLS, PLATE, WALK_STEP};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::pyfmt::{fixed, general};
use crate::registry::{Kind, Level, Registry};
use crate::sector::{Sector, sector_dist};

/// npc_approaches.py:134 `bucket`: the studs a name bucket spans.
const BUCKET: f64 = 8.0;
/// The name of a perimeter wall or glass strip.
const PERIMETER: &str = "perimeter wall/glass";
/// The name of one of the cross's two arms.
const CROSS_COLUMN: &str = "cross column";
/// The name of a club column's drink-ledge ring.
const CLUB_RING: &str = "club column ring";
/// Rects the walk rule adds between the perimeter and the registered footprints: the cross's two arms.
const CROSS_ARMS: usize = 2;
/// `around`'s tolerance on a grid point's distance from a corner.
const AROUND_SLACK: f64 = 1e-9;
/// The obstacles `gap_at` names.
const NEAREST: usize = 2;

/// A grid point `(i, j)`.
pub type Cell = (i64, i64);

/// `math.floor` of a double as an int.
fn floor_i(v: f64) -> i64 {
    v.floor() as i64
}

/// `math.ceil` of a double as an int.
fn ceil_i(v: f64) -> i64 {
    v.ceil() as i64
}

/// An obstacle's shape.
#[derive(Clone, Copy, Debug)]
enum Shape {
    /// (x0, y0, x1, y1).
    Rect([Num; 4]),
    /// (x, y, r).
    Circle([Num; 3]),
    /// (cx, cy, r0, r1, a0, a1).
    Sector(Sector),
}

/// A named obstacle.
#[derive(Clone, Debug)]
struct Named {
    /// Its shape.
    shape: Shape,
    /// What the report calls it.
    name: String,
}

impl Named {
    /// Its exact distance to the plan point (x, y), as `Floor.dists` measures it.
    fn dist(&self, x: f64, y: f64) -> f64 {
        match self.shape {
            Shape::Rect(r) => {
                let [x0, y0, x1, y1] = r.map(Num::f);
                hypot_312((x0 - x).max(0.0).max(x - x1), (y0 - y).max(0.0).max(y - y1))
            }
            Shape::Circle([cx, cy, r]) => (hypot_312(x - cx.f(), y - cy.f()) - r.f()).max(0.0),
            Shape::Sector(sec) => sector_dist(Float(x), Float(y), &sec),
        }
    }

    /// Its footprint numbers, as the report lists them.
    fn geo(&self) -> &[Num] {
        match &self.shape {
            Shape::Rect(r) => r,
            Shape::Circle(c) => c,
            Shape::Sector(s) => s,
        }
    }
}

/// A heap entry of the bottleneck search: Python's `(-cand, q)`, ordered so the max-heap pops the smallest.
#[derive(Clone, Copy, Debug)]
struct Entry {
    /// The negated bottleneck.
    neg: f64,
    /// The grid point.
    q: Cell,
}

impl Ord for Entry {
    fn cmp(&self, other: &Self) -> Ordering {
        other
            .neg
            .partial_cmp(&self.neg)
            .unwrap_or(Ordering::Equal)
            .then_with(|| other.q.cmp(&self.q))
    }
}

impl PartialOrd for Entry {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

impl PartialEq for Entry {
    fn eq(&self, other: &Self) -> bool {
        self.cmp(other) == Ordering::Equal
    }
}

impl Eq for Entry {}

/// A floor: its obstacles, arrival point and, once [`Floor::widest`] has run, each grid point's bottleneck.
#[derive(Clone, Debug)]
pub struct Floor {
    /// The arrival point, where walkers start.
    start: [Num; 2],
    /// Clearances are capped here (half the largest width the survey uses).
    cap: f64,
    /// The walk rule's obstacles.
    field: Field,
    /// The named obstacles: rects, then circles, then sectors.
    items: Vec<Named>,
    /// Each bucket's obstacles, as indices into `items`, in the Python's order.
    buckets: HashMap<Cell, Vec<usize>>,
    /// The grid's side count `n`: points are `0..=n` each way.
    n: i64,
    /// The largest clearance a path to each point keeps, row by row; `-1` before [`Floor::widest`] and off the grid.
    best: Vec<f64>,
    /// The point where that path is narrowest, row by row.
    narrowest: Vec<Cell>,
}

impl Floor {
    /// A floor's obstacles, named as `Floor.__init__` names them, with clearances capped at `cap`.
    ///
    /// # Panics
    /// When the walk rule's sectors and the registry's disagree in count (the Python's assertion).
    #[must_use]
    pub fn new(reg: &Registry, level: Level, cap: f64) -> Floor {
        let obstacles = walk_obstacles(reg, level);
        let blocks = |kind: Kind| kind != Kind::Room && kind != Kind::Raised;
        let kept: Vec<&str> = reg
            .obst
            .iter()
            .filter(|o| o.level == level && blocks(o.kind))
            .map(|o| o.name.as_str())
            .collect();
        let perimeter = obstacles
            .rects
            .len()
            .checked_sub(CROSS_ARMS + kept.len())
            .unwrap_or_else(|| panic!("walk_obstacles' rects fewer than the cross and the registered footprints"));
        let rect_names = std::iter::repeat_n(PERIMETER, perimeter)
            .chain(std::iter::repeat_n(CROSS_COLUMN, CROSS_ARMS))
            .chain(kept);
        let column_names: Vec<String> = COLS
            .iter()
            .map(|&[x, y]| format!("column ({}, {})", general(x), general(y)))
            .collect();
        let rings = obstacles.circles.len().saturating_sub(column_names.len());
        let circle_names = column_names.into_iter().chain(std::iter::repeat_n(CLUB_RING.to_owned(), rings));
        let sector_names: Vec<&str> = reg
            .sectors
            .iter()
            .filter(|s| s.level == level && blocks(s.kind))
            .map(|s| s.name.as_str())
            .collect();
        assert!(
            sector_names.len() == obstacles.sectors.len(),
            "walk_obstacles' sector filter changed: update snames"
        );
        let mut items: Vec<Named> = Vec::new();
        items.extend(
            obstacles
                .rects
                .iter()
                .zip(rect_names)
                .map(|(&r, name)| Named { shape: Shape::Rect(r), name: name.to_owned() }),
        );
        items.extend(
            obstacles
                .circles
                .iter()
                .zip(circle_names)
                .map(|(&c, name)| Named { shape: Shape::Circle(c), name }),
        );
        items.extend(
            obstacles
                .sectors
                .iter()
                .zip(sector_names)
                .map(|(&s, name)| Named { shape: Shape::Sector(s), name: name.to_owned() }),
        );
        let n = floor_i(PLATE.f() / WALK_STEP.f());
        let cells = usize::try_from((n + 1) * (n + 1)).unwrap_or_default();
        Floor {
            start: arrival(level),
            cap,
            field: Field::new(&obstacles),
            buckets: buckets(&obstacles, cap),
            items,
            n,
            best: vec![-1.0; cells],
            narrowest: vec![(0, 0); cells],
        }
    }

    /// The dense index of an on-grid point.
    fn at(&self, (i, j): Cell) -> usize {
        usize::try_from(i * (self.n + 1) + j).unwrap_or_default()
    }

    /// Whether a point is on the grid.
    fn on_grid(&self, (i, j): Cell) -> bool {
        (0..=self.n).contains(&i) && (0..=self.n).contains(&j)
    }

    /// The grid's side count: points are `0..=n` each way.
    #[must_use]
    pub fn side(&self) -> i64 {
        self.n
    }

    /// `clearance(i, j)`: the distance from grid point (i, j) to the nearest obstacle, capped.
    #[must_use]
    pub fn clearance(&self, (i, j): Cell) -> f64 {
        self.field.clearance(i, j, self.cap)
    }

    /// The walk rule's indexed obstacles, for its flood.
    #[must_use]
    pub fn field(&self) -> &Field {
        &self.field
    }

    /// The arrival point.
    #[must_use]
    pub fn start(&self) -> [Num; 2] {
        self.start
    }

    /// `best.get(q, -1)`: the bottleneck to a grid point; `-1` off the grid.
    #[must_use]
    pub fn best_at(&self, q: Cell) -> f64 {
        if self.on_grid(q) { self.best[self.at(q)] } else { -1.0 }
    }

    /// `where.get(q)`: the point where the widest path to `q` is narrowest; `None` off the grid.
    #[must_use]
    pub fn narrowest_at(&self, q: Cell) -> Option<Cell> {
        self.on_grid(q).then(|| self.narrowest[self.at(q)])
    }

    /// `widest()`: max-bottleneck search from the arrival point over the grid's 4-neighbours: for each point the
    /// largest clearance `c` such that a path of points all with clearance at least `c` reaches it, and where that
    /// path is narrowest. A point is in the flood at `w` exactly when its bottleneck is at least `w / 2 - 1e-6`.
    ///
    /// # Panics
    /// When the arrival point snaps off the grid.
    pub fn widest(&mut self) {
        let n = self.n;
        let s0 = snap(self.start);
        assert!(self.on_grid(s0), "the arrival point snaps off the walk grid: {s0:?}");
        let clear: Vec<f64> = (0..=n)
            .flat_map(|i| (0..=n).map(move |j| (i, j)))
            .map(|q| self.clearance(q))
            .collect();
        let start = self.at(s0);
        self.best[start] = clear[start];
        self.narrowest[start] = s0;
        let mut heap = BinaryHeap::new();
        heap.push(Entry { neg: -self.best[start], q: s0 });
        while let Some(Entry { neg, q: p }) = heap.pop() {
            let b = -neg;
            let pi = self.at(p);
            if b < self.best[pi] {
                continue;
            }
            let (i, j) = p;
            for q in [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)] {
                if !self.on_grid(q) {
                    continue;
                }
                let qi = self.at(q);
                let c = clear[qi];
                let cand = b.min(c);
                if cand > self.best[qi] {
                    self.best[qi] = cand;
                    self.narrowest[qi] = if b <= c { self.narrowest[pi] } else { q };
                    heap.push(Entry { neg: -cand, q });
                }
            }
        }
    }

    /// `around(pt, rho)`: the grid points round `pt` that count as reaching it: its floor and ceiling corners; with
    /// `rho > 0` also every grid point within `rho` of a corner (a target pushed `rho` further out).
    #[must_use]
    pub fn around(pt: [Num; 2], rho: f64) -> Vec<Cell> {
        let step = WALK_STEP.f();
        let (fi, fj) = ((pt[0] / WALK_STEP).f(), (pt[1] / WALK_STEP).f());
        let mut corners: Vec<Cell> = Vec::new();
        for ci in [floor_i(fi), ceil_i(fi)] {
            for cj in [floor_i(fj), ceil_i(fj)] {
                if !corners.contains(&(ci, cj)) {
                    corners.push((ci, cj));
                }
            }
        }
        if rho <= 0.0 {
            return corners;
        }
        let k = ceil_i(rho / step);
        let mut out: Vec<Cell> = Vec::new();
        for &(ci, cj) in &corners {
            for di in -k..=k {
                for dj in -k..=k {
                    if hypot_312(Int(di).f(), Int(dj).f()) * step <= rho + AROUND_SLACK {
                        out.push((ci + di, cj + dj));
                    }
                }
            }
        }
        out
    }

    /// `target_best(pts, rho)`: the best-reached grid point round any of the target's alternatives, as Python's `max`
    /// of `(bottleneck, point)`: the widest bottleneck, the greater point among equals.
    ///
    /// # Panics
    /// When `pts` is empty (Python's `ValueError`).
    #[must_use]
    pub fn target_best(&self, pts: &[[Num; 2]], rho: f64) -> (f64, Cell) {
        let mut top: Option<(f64, Cell)> = None;
        for &pt in pts {
            for q in Floor::around(pt, rho) {
                let cand = (self.best_at(q), q);
                let better = top.is_none_or(|t| match cand.0.partial_cmp(&t.0) {
                    Some(Ordering::Greater) => true,
                    Some(Ordering::Equal) => cand.1 > t.1,
                    _ => false,
                });
                if better {
                    top = Some(cand);
                }
            }
        }
        top.unwrap_or_else(|| panic!("ValueError: max() arg is an empty sequence"))
    }

    /// `reached(fl, pts, target_width, width)`: is the target reached at `width`? Targets sit `target_width / 2` off
    /// their furniture; at a wider agent the approach point moves out to `width / 2`, so the corners' neighbourhood
    /// grows by the difference. Returns whether, the bottleneck and the point.
    #[must_use]
    pub fn reached(&self, pts: &[[Num; 2]], target_width: Num, width: Num) -> (bool, f64, Cell) {
        let rho = py::max(Float(0.0), (width - target_width) / 2).f();
        let (b, q) = self.target_best(pts, rho);
        (b >= need(width), b, q)
    }

    /// Every obstacle in the bucket of plan point (x, y), with its distance.
    fn dists(&self, x: f64, y: f64) -> Vec<(f64, &Named)> {
        self.buckets
            .get(&(floor_i(x / BUCKET), floor_i(y / BUCKET)))
            .map(|list| list.iter().map(|&k| (self.items[k].dist(x, y), &self.items[k])).collect())
            .unwrap_or_default()
    }

    /// `gap_at(q)`: the plan point of grid point `q` and the two nearest obstacles there as text: name, footprint,
    /// distance.
    #[must_use]
    pub fn gap_at(&self, q: Cell) -> ((f64, f64), String) {
        let step = WALK_STEP.f();
        let (x, y) = (Int(q.0).f() * step, Int(q.1).f() * step);
        let mut near = self.dists(x, y);
        near.sort_by(|a, b| {
            a.0.partial_cmp(&b.0)
                .unwrap_or(Ordering::Equal)
                .then_with(|| a.1.name.cmp(&b.1.name))
                .then_with(|| py::order_seq(a.1.geo(), b.1.geo()))
        });
        near.truncate(NEAREST);
        let parts: Vec<String> = near
            .iter()
            .map(|(d, item)| {
                let geo: Vec<String> = item.geo().iter().map(|&v| general(v)).collect();
                format!("{} [{}] {}", item.name, geo.join(" "), fixed(Float(*d), 2))
            })
            .collect();
        let mut txt = parts.join(", ");
        if let [first, second] = near.as_slice() {
            txt.push_str(&format!(
                " (gap ~{} if they face each other)",
                fixed(Float(first.0 + second.0), 2)
            ));
        }
        ((x, y), txt)
    }
}

/// The Python's bucket grid: each obstacle in every [`BUCKET`]-stud bucket its footprint grown by `cap` touches
/// (rects clamped to the plate), in the order rects, circles, sectors.
fn buckets(obstacles: &Obstacles, cap: f64) -> HashMap<Cell, Vec<usize>> {
    let mut grid: HashMap<Cell, Vec<usize>> = HashMap::new();
    let top = floor_i(PLATE.f() / BUCKET);
    for (k, rect) in obstacles.rects.iter().enumerate() {
        let [x0, y0, x1, y1] = rect.map(Num::f);
        let span = |lo: f64, hi: f64| (floor_i((lo - cap) / BUCKET).max(0))..=(floor_i((hi + cap) / BUCKET).min(top));
        for i in span(x0, x1) {
            for j in span(y0, y1) {
                grid.entry((i, j)).or_default().push(k);
            }
        }
    }
    let mut round = |k: usize, x: f64, y: f64, r: f64| {
        let span = |c: f64| floor_i((c - r - cap) / BUCKET)..=floor_i((c + r + cap) / BUCKET);
        for i in span(x) {
            for j in span(y) {
                grid.entry((i, j)).or_default().push(k);
            }
        }
    };
    let circles_at = obstacles.rects.len();
    for (k, &[x, y, r]) in obstacles.circles.iter().enumerate() {
        round(circles_at + k, x.f(), y.f(), r.f());
    }
    let sectors_at = circles_at + obstacles.circles.len();
    for (k, sec) in obstacles.sectors.iter().enumerate() {
        round(sectors_at + k, sec[0].f(), sec[1].f(), sec[3].f());
    }
    grid
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::num::ints;
    use crate::registry::Group;

    /// A cap of half a 12-wide agent.
    const CAP: f64 = 6.0;

    #[test]
    fn the_arrival_point_keeps_its_own_clearance_and_off_the_grid_nothing_is_reached() {
        let mut fl = Floor::new(&Registry::new(), Level::Main, CAP);
        fl.widest();
        let s0 = snap(fl.start());
        assert!((fl.best_at(s0) - fl.clearance(s0)).abs() < 1e-12);
        assert!((fl.best_at((-1, 0)) + 1.0).abs() < 1e-12);
        assert!(fl.narrowest_at((-1, 0)).is_none());
        assert_eq!(fl.narrowest_at(s0), Some(s0));
    }

    #[test]
    fn a_wall_with_a_narrow_gap_caps_the_bottleneck_at_the_gap() {
        // two walls 7 apart: the gap's middle is 3.5 from both
        let mut reg = Registry::new();
        reg.reg_kind(Level::Main, "south", ints([100, 0, 104, 130]), Kind::Solid);
        reg.reg_kind(Level::Main, "north", ints([100, 137, 104, 240]), Kind::Solid);
        reg.target_w(Level::Main, "gap", &[[Int(102), Int(133)]], Int(6), Group::of("test"));
        let mut fl = Floor::new(&reg, Level::Main, CAP);
        fl.widest();
        let (b, _) = fl.target_best(&[[Int(102), Int(133)]], 0.0);
        assert!(b <= 3.5 + 1e-9, "bottleneck {b}");
    }

    #[test]
    fn around_grows_by_rho_and_a_gap_names_at_most_two_obstacles() {
        let pt = [Int(10), Int(10)];
        assert_eq!(Floor::around(pt, 0.0), vec![(20, 20)]);
        assert!(Floor::around(pt, 1.0).len() > 1);
        let fl = Floor::new(&Registry::new(), Level::Main, CAP);
        let (_, txt) = fl.gap_at((200, 200));
        assert!(txt.matches(" [").count() <= NEAREST);
    }
}
