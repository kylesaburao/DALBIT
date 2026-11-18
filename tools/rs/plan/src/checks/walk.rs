//! The walkability check and the walk rule's pieces (render_plan.py:3788 `walk_obstacles`, :3812 `walk_report`).
//!
//! # The rule
//!
//! The walk grid is every [`WALK_STEP`] line, `0..=n` each way (`n` = `PLATE / WALK_STEP`). A grid point is walkable
//! at a width when its exact Euclidean distance to every obstacle is at least `width / 2 - 1e-6`
//! ([`need`]). A floor's walkers start at its arrival point's nearest grid point ([`snap`]), spread to the four
//! neighbours that are walkable, and a target is reached when one of the grid points round it (its floor and ceiling
//! corners) is in that flood ([`Reached::around`]).
//!
//! # The pieces (for `npc_approaches`)
//!
//! - [`walk_obstacles`]: the rects `(x0, y0, x1, y1)`, circles `(x, y, r)` and sectors a floor's registry blocks
//!   walking with, in the Python's order.
//! - [`Field::new`] indexes them; [`Field::clearance`] is `min(cap, distance to every obstacle)` at a grid point,
//!   [`Field::flood`] the reached set for a width from an arrival point, and [`flood`] both in one call.
//! - Distances are the Python's operations on the same doubles: a rect's is `hypot(max(x0 - x, 0, x - x1), ...)`,
//!   a circle's `max(0.0, hypot(x - cx, y - cy) - r)`, a sector's [`sector_dist`]. The index only skips an obstacle
//!   whose bounding box is further than the query's radius from the point, so it never changes an answer.

use std::io::{self, Write};

use geom::pymath::hypot_312;

use super::gap::tuple_repr;
use crate::consts::{
    ARRIVAL_LOWER, ARRIVAL_MAIN, BALUSTRADE_INSET, CLUB_COL_RING_R, CLUB_COL_RINGS, COL_R, COLS, CROSS, CROSS_ARM,
    CROSS_SPAN, GLASS_IN, INT_X, LOWER_WALL, PLATE, PORTAL_X1, WALK_STEP,
};
use crate::num::{Float, Num};
use crate::py;
use crate::pyfmt::repr;
use crate::registry::{Kind, Level, Registry, TargetReg};
use crate::sector::{Sector, sector_dist};

/// The widest bucket the index uses: a bucket is this many studs square.
const BUCKET: f64 = 8.0;
/// Python's tolerance under a width's half (`need = width / 2 - 1e-6`).
const NEED_TOLERANCE: f64 = 1e-6;
/// An index query looks this far past its radius, so rounding in a bucket's edge never drops an obstacle.
const QUERY_SLACK: f64 = 1e-3;

/// The obstacles of a floor (the Python's tuple `(rects, circles, sectors)`).
#[derive(Clone, Debug)]
pub struct Obstacles {
    /// Rects (x0, y0, x1, y1): the perimeter, the cross's two arms, then every registered footprint that blocks.
    pub rects: Vec<[Num; 4]>,
    /// Circles (x, y, r): the columns, and on the lower floor ECLIPSE's drink rings.
    pub circles: Vec<[Num; 3]>,
    /// Round footprints (cx, cy, r0, r1, a0, a1) that block.
    pub sectors: Vec<Sector>,
}

/// A floor's arrival point, where its walkers start.
#[must_use]
pub fn arrival(level: Level) -> [Num; 2] {
    match level {
        Level::Main => *ARRIVAL_MAIN,
        Level::Lower => *ARRIVAL_LOWER,
    }
}

/// render_plan.py:3788 `walk_obstacles`: everything that blocks walking on a level.
#[must_use]
pub fn walk_obstacles(reg: &Registry, level: Level) -> Obstacles {
    let far = 2 * PLATE;
    let mut rects: Vec<[Num; 4]> = if level == Level::Main {
        let (g, p) = (GLASS_IN, BALUSTRADE_INSET);
        vec![
            [-far, -far, g, far],
            [PLATE - g, -far, far, far],
            [-far, -far, INT_X, g],
            [INT_X, -far, PORTAL_X1, p],
            [PORTAL_X1, -far, far, g],
            [-far, PLATE - g, INT_X, far],
            [INT_X, PLATE - p, PORTAL_X1, far],
            [PORTAL_X1, PLATE - g, far, far],
        ]
    } else {
        // the solid perimeter wall west of INT_X; east of it UMBRA and ECLIPSE run to their tinted glass, registered
        // as solid (TINTED_GLASS)
        let w = LOWER_WALL[1];
        vec![
            [-far, -far, w, far],
            [-far, -far, INT_X, w],
            [-far, PLATE - w, INT_X, far],
        ]
    };
    let (a, b) = (*CROSS_ARM / 2, CROSS_SPAN / 2);
    let [cx, cy] = *CROSS;
    rects.extend([[cx - a, cy - b, cx + a, cy + b], [cx - b, cy - a, cx + b, cy + a]]);
    // a raised floor is one riser: walked onto
    let blocks = |kind: Kind| kind != Kind::Room && kind != Kind::Raised;
    rects.extend(
        reg.obst
            .iter()
            .filter(|o| o.level == level && blocks(o.kind))
            .map(|o| o.rect),
    );
    let mut circles: Vec<[Num; 3]> = COLS.iter().map(|&[x, y]| [x, y, COL_R]).collect();
    if level == Level::Lower {
        // the drink-ledge rings, solid
        circles.extend(CLUB_COL_RINGS.iter().map(|&[x, y]| [x, y, *CLUB_COL_RING_R]));
    }
    let sectors = reg
        .sectors
        .iter()
        .filter(|s| s.level == level && blocks(s.kind))
        .map(|s| s.sector)
        .collect();
    Obstacles {
        rects,
        circles,
        sectors,
    }
}

/// The distance a point needs to every obstacle to be walkable at `width`: `width / 2 - 1e-6`.
#[must_use]
pub fn need(width: Num) -> f64 {
    width.f() / 2.0 - NEED_TOLERANCE
}

/// The grid's side count: `int(PLATE / WALK_STEP)`.
fn grid_n() -> i64 {
    py::int(PLATE / WALK_STEP)
        .as_int()
        .unwrap_or_else(|| unreachable!("int() gives an int"))
}

/// `snap(pt)`: the grid point nearest `pt`, `round(pt / WALK_STEP)` each way (half to even).
#[must_use]
pub fn snap(pt: [Num; 2]) -> (i64, i64) {
    let cell = |v: Num| {
        py::round(Float((v / WALK_STEP).f()))
            .as_int()
            .unwrap_or_else(|| unreachable!("round() gives an int"))
    };
    (cell(pt[0]), cell(pt[1]))
}

/// The set of grid points a flood reached.
#[derive(Clone, Debug)]
pub struct Reached {
    /// The grid's side count `n`: the points are `0..=n` each way.
    n: i64,
    /// One flag per point, row by row.
    cells: Vec<bool>,
}

impl Reached {
    /// Whether the grid point (i, j) was reached; a point off the grid never is.
    #[must_use]
    pub fn contains(&self, i: i64, j: i64) -> bool {
        (0..=self.n).contains(&i) && (0..=self.n).contains(&j) && self.cells[self.at(i, j)]
    }

    /// How many points were reached.
    #[must_use]
    pub fn len(&self) -> usize {
        self.cells.iter().filter(|c| **c).count()
    }

    /// Whether no point was reached.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        !self.cells.iter().any(|c| *c)
    }

    /// `reached(pt, width)`: whether any of the grid points round `pt` (its floor and ceiling corners each way) is in
    /// the set.
    #[must_use]
    pub fn around(&self, pt: [Num; 2]) -> bool {
        let (fi, fj) = ((pt[0] / WALK_STEP).f(), (pt[1] / WALK_STEP).f());
        let corners = |v: f64| [floor(v), ceil(v)];
        corners(fi)
            .iter()
            .any(|&i| corners(fj).iter().any(|&j| self.contains(i, j)))
    }

    /// The flag's place for an in-range point.
    #[allow(clippy::cast_sign_loss)] // the point is in 0..=n
    fn at(&self, i: i64, j: i64) -> usize {
        (i * (self.n + 1) + j) as usize
    }
}

/// `math.floor` of a double as an int.
#[allow(clippy::cast_possible_truncation)] // a plan coordinate over the step
fn floor(v: f64) -> i64 {
    v.floor() as i64
}

/// `math.ceil` of a double as an int.
#[allow(clippy::cast_possible_truncation)] // as floor
fn ceil(v: f64) -> i64 {
    v.ceil() as i64
}

/// The obstacles in one bucket, as indices into the [`Field`]'s lists.
#[derive(Clone, Debug, Default)]
struct Bucket {
    /// Rect indices.
    rects: Vec<usize>,
    /// Circle indices.
    circles: Vec<usize>,
    /// Sector indices.
    sectors: Vec<usize>,
}

/// A floor's obstacles indexed by [`BUCKET`]-stud squares over the plate, for distance queries.
#[derive(Clone, Debug)]
pub struct Field {
    /// Rects as doubles (x0, y0, x1, y1).
    rects: Vec<[f64; 4]>,
    /// Circles as doubles (x, y, r).
    circles: Vec<[f64; 3]>,
    /// Round footprints.
    sectors: Vec<Sector>,
    /// The buckets, row by row; `side` of them each way.
    buckets: Vec<Bucket>,
    /// Buckets each way.
    side: i64,
}

impl Field {
    /// Indexes a floor's obstacles.
    #[must_use]
    pub fn new(obstacles: &Obstacles) -> Field {
        let side = floor(PLATE.f() / BUCKET) + 1;
        let mut field = Field {
            rects: obstacles.rects.iter().map(|r| r.map(Num::f)).collect(),
            circles: obstacles.circles.iter().map(|c| c.map(Num::f)).collect(),
            sectors: obstacles.sectors.clone(),
            buckets: vec![Bucket::default(); usize::try_from(side * side).unwrap_or_default()],
            side,
        };
        for k in 0..field.rects.len() {
            let [x0, y0, x1, y1] = field.rects[k];
            field.register(x0, y0, x1, y1, |b| b.rects.push(k));
        }
        for k in 0..field.circles.len() {
            let [x, y, r] = field.circles[k];
            field.register(x - r, y - r, x + r, y + r, |b| b.circles.push(k));
        }
        for k in 0..field.sectors.len() {
            let [cx, cy, _, r1, _, _] = field.sectors[k].map(Num::f);
            field.register(cx - r1, cy - r1, cx + r1, cy + r1, |b| b.sectors.push(k));
        }
        field
    }

    /// The bucket index range a stretch of studs covers, clamped to the plate.
    fn span(&self, lo: f64, hi: f64) -> std::ops::RangeInclusive<i64> {
        let clamp = |v: f64| floor(v / BUCKET).clamp(0, self.side - 1);
        clamp(lo)..=clamp(hi)
    }

    /// Adds an obstacle's index to every bucket its bounding box touches.
    fn register(&mut self, x0: f64, y0: f64, x1: f64, y1: f64, mut add: impl FnMut(&mut Bucket)) {
        for i in self.span(x0, x1) {
            for j in self.span(y0, y1) {
                let at = usize::try_from(i * self.side + j).unwrap_or_default();
                add(&mut self.buckets[at]);
            }
        }
    }

    /// The distance from the plan point (x, y) to every obstacle within `radius` of it, each as the Python measures
    /// it, passed to `visit` until it returns `false`. An obstacle further than `radius` may be skipped.
    fn each_near(&self, x: f64, y: f64, radius: f64, mut visit: impl FnMut(f64) -> bool) {
        let reach = radius + QUERY_SLACK;
        for i in self.span(x - reach, x + reach) {
            for j in self.span(y - reach, y + reach) {
                let b = &self.buckets[usize::try_from(i * self.side + j).unwrap_or_default()];
                for &k in &b.rects {
                    let [x0, y0, x1, y1] = self.rects[k];
                    let (dx, dy) = ((x0 - x).max(0.0).max(x - x1), (y0 - y).max(0.0).max(y - y1));
                    if !visit(hypot_312(dx, dy)) {
                        return;
                    }
                }
                for &k in &b.circles {
                    let [cx, cy, r] = self.circles[k];
                    if !visit((hypot_312(x - cx, y - cy) - r).max(0.0)) {
                        return;
                    }
                }
                for &k in &b.sectors {
                    if !visit(sector_dist(Float(x), Float(y), &self.sectors[k])) {
                        return;
                    }
                }
            }
        }
    }

    /// The plan point of grid point (i, j): `(i * WALK_STEP, j * WALK_STEP)`.
    #[allow(clippy::cast_precision_loss)] // grid indices are small
    fn point(i: i64, j: i64) -> (f64, f64) {
        let step = WALK_STEP.f();
        (i as f64 * step, j as f64 * step)
    }

    /// `clearance(i, j)` with the cap `cap`: `min(cap, distance to every obstacle)` at grid point (i, j).
    #[must_use]
    pub fn clearance(&self, i: i64, j: i64, cap: f64) -> f64 {
        let (x, y) = Field::point(i, j);
        let mut c = cap;
        self.each_near(x, y, cap, |d| {
            c = c.min(d);
            true
        });
        c
    }

    /// Whether grid point (i, j) is at least `need` from every obstacle.
    fn walkable(&self, i: i64, j: i64, need: f64) -> bool {
        let (x, y) = Field::point(i, j);
        let mut clear = true;
        self.each_near(x, y, need, |d| {
            clear = d >= need;
            clear
        });
        clear
    }

    /// `flood(width)`: the grid points reached from `start`'s grid point through walkable 4-neighbours at `width`.
    ///
    /// # Panics
    /// When `start` snaps to a point off the grid.
    #[must_use]
    pub fn flood(&self, width: Num, start: [Num; 2]) -> Reached {
        let n = grid_n();
        let need = need(width);
        let mut seen = Reached {
            n,
            cells: vec![false; usize::try_from((n + 1) * (n + 1)).unwrap_or_default()],
        };
        let (si, sj) = snap(start);
        assert!(
            (0..=n).contains(&si) && (0..=n).contains(&sj),
            "the arrival point snaps off the walk grid: ({si}, {sj})"
        );
        if !self.walkable(si, sj, need) {
            return seen;
        }
        let at = seen.at(si, sj);
        seen.cells[at] = true;
        let mut stack = vec![(si, sj)];
        while let Some((i, j)) = stack.pop() {
            for (ii, jj) in [(i + 1, j), (i - 1, j), (i, j + 1), (i, j - 1)] {
                if (0..=n).contains(&ii)
                    && (0..=n).contains(&jj)
                    && !seen.contains(ii, jj)
                    && self.walkable(ii, jj, need)
                {
                    let at = seen.at(ii, jj);
                    seen.cells[at] = true;
                    stack.push((ii, jj));
                }
            }
        }
        seen
    }
}

/// The reached set at `width` from `arrival` on `level`: the walk rule in one call.
#[must_use]
pub fn flood(reg: &Registry, level: Level, width: Num, arrival: [Num; 2]) -> Reached {
    Field::new(&walk_obstacles(reg, level)).flood(width, arrival)
}

/// A level's targets no walker reached: each target with none of its alternative points in the flood at its width.
#[must_use]
pub fn unreachable<'a>(targets: &[&'a TargetReg], reach: &[(Num, Reached)]) -> Vec<&'a TargetReg> {
    targets
        .iter()
        .copied()
        .filter(|t| {
            let (_, set) = reach
                .iter()
                .find(|(w, _)| *w == t.width)
                .unwrap_or_else(|| panic!("KeyError: {}", t.width));
            !t.points.iter().any(|&pt| set.around(pt))
        })
        .collect()
}

/// The line `walk_report` prints for a floor.
#[must_use]
pub fn summary_line(level: Level, targets: usize, start: [Num; 2], bad: usize) -> String {
    format!(
        "walkability {}: {targets} targets from {}, {bad} unreachable",
        level.as_str(),
        tuple_repr(&start)
    )
}

/// The line `walk_report` prints for an unreachable target.
#[must_use]
pub fn unreachable_line(t: &TargetReg) -> String {
    let pts: Vec<String> = t.points.iter().map(|p| tuple_repr(p)).collect();
    format!(
        "  UNREACHABLE at width {}: {} [{}]",
        repr(t.width),
        t.name,
        pts.join(", ")
    )
}

/// render_plan.py:3812 `walk_report`: flood-fills each floor from its arrival point over the walk grid; every
/// registered target must be reached at its required width. Returns the unreachable total.
///
/// # Errors
/// When `out` fails.
pub fn walk_report(reg: &Registry, out: &mut impl Write) -> io::Result<usize> {
    let mut bad_total = 0;
    for level in [Level::Main, Level::Lower] {
        let start = arrival(level);
        let field = Field::new(&walk_obstacles(reg, level));
        let mine: Vec<&TargetReg> = reg.targets.iter().filter(|t| t.level == level).collect();
        let mut reach: Vec<(Num, Reached)> = Vec::new();
        for t in &mine {
            if !reach.iter().any(|(w, _)| *w == t.width) {
                reach.push((t.width, field.flood(t.width, start)));
            }
        }
        let bad = unreachable(&mine, &reach);
        bad_total += bad.len();
        writeln!(out, "{}", summary_line(level, mine.len(), start, bad.len()))?;
        for t in bad {
            writeln!(out, "{}", unreachable_line(t))?;
        }
    }
    Ok(bad_total)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::num::{Int, ints};
    use crate::registry::Group;

    /// A registry holding one level's targets only.
    fn registry_with(targets: &[(&str, [Num; 2], i64)]) -> Registry {
        let mut reg = Registry::new();
        for (name, pt, w) in targets {
            reg.target_w(Level::Main, name, &[*pt], Int(*w), Group::of("test"));
        }
        reg
    }

    #[test]
    fn an_open_floor_reaches_a_target_in_the_open() {
        // (70, 70) is clear of the columns and the centre column's arms
        let reg = registry_with(&[("open", [Int(70), Int(70)], 12)]);
        let reached = flood(&reg, Level::Main, Int(12), arrival(Level::Main));
        assert!(!reached.is_empty());
        assert!(reached.around([Int(70), Int(70)]));
    }

    #[test]
    fn a_blocked_aisle_leaves_the_target_behind_it_unreachable() {
        // a wall right across the plate south to north, east of the arrival point, with the target beyond it
        let mut reg = registry_with(&[("beyond", [Int(180), Int(120)], 6)]);
        reg.reg_kind(Level::Main, "blocker", ints([100, 0, 104, 240]), Kind::Solid);
        let reached = flood(&reg, Level::Main, Int(6), arrival(Level::Main));
        assert!(!reached.around([Int(180), Int(120)]));
        let report = {
            let mut out = Vec::new();
            walk_report(&reg, &mut out).unwrap();
            String::from_utf8(out).unwrap()
        };
        let lines: Vec<&str> = report.lines().collect();
        assert_eq!(lines[0], "walkability main: 1 targets from (68.0, 138), 1 unreachable");
        assert_eq!(lines[1], "  UNREACHABLE at width 6: beyond [(180, 120)]");
        assert_eq!(
            lines[2],
            "walkability lower: 0 targets from (82.0, 100.0), 0 unreachable"
        );
    }

    #[test]
    fn a_gap_narrower_than_the_width_blocks_it_but_not_a_narrower_walker() {
        // two walls 7 apart (the walker's half-width plus a point's distance): 6 wide fits, 12 doesn't
        let mut reg = Registry::new();
        reg.reg_kind(Level::Main, "south", ints([100, 0, 104, 130]), Kind::Solid);
        reg.reg_kind(Level::Main, "north", ints([100, 137, 104, 240]), Kind::Solid);
        let start = [Int(60), Int(133)];
        let narrow = flood(&reg, Level::Main, Int(6), start);
        let wide = flood(&reg, Level::Main, Int(12), start);
        assert!(narrow.contains(210, 266));
        assert!(!wide.contains(210, 266));
    }

    #[test]
    fn the_distance_rule_is_exact_at_the_width() {
        // a rect 3 studs from a grid point: walkable at width 6 (need 3 - 1e-6), not at width 6.01
        let mut reg = Registry::new();
        reg.reg_kind(Level::Main, "block", ints([105, 100, 110, 110]), Kind::Solid);
        let field = Field::new(&walk_obstacles(&reg, Level::Main));
        assert!(field.walkable(204, 210, need(Int(6))));
        assert!(!field.walkable(204, 210, need(Float(6.01))));
    }

    #[test]
    fn clearance_is_capped() {
        let reg = Registry::new();
        let field = Field::new(&walk_obstacles(&reg, Level::Main));
        // grid point (140, 140) is plan point (70, 70), clear of every column and arm
        assert!((field.clearance(140, 140, 6.0) - 6.0).abs() < f64::EPSILON);
    }

    #[test]
    fn a_target_off_the_grid_is_never_reached() {
        let reg = registry_with(&[]);
        let reached = flood(&reg, Level::Main, Int(6), arrival(Level::Main));
        assert!(!reached.around([Int(-50), Int(120)]));
    }
}
