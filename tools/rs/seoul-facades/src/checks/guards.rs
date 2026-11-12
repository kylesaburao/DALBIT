//! `towers.guards` (every reachable edge over a drop has a guard): the Sky Garden's drops-and-guards check
//! (`check_drops`, `skygarden_plan.py:1346`) over an [`Area`] and the rows standing on it. On the [`GRID`]:
//! - the standing surfaces' levels are the walks' (a later walk wins) over the other surfaces' (the highest), none
//!   where nothing stands (`heightmap`);
//! - a walk point beside a point two risers or more lower (`2 * RISER`, `Plan.STAIR_RISER`), or beside one with no
//!   surface, stands at a drop, which needs a guard (the garden's "no inner guards needed" holds only under it);
//! - the drop is guarded when a row the vertical lines at the walk point, the point beside it or half way between
//!   meet reaches `Plan.BALUSTRADE_H` over the walk (the garden's rail test: the guard's top at least `GUARD_H` over
//!   the surface it protects) from at or under that height.

use ::checks::Outcome;
use geom::{Aabb3, Vec2};

use crate::checks::grid::{Area, GRID, LEVEL_SLACK, inside};
use crate::checks::walks::walk_grid;
use crate::checks::{Rows, Values, check_id, element, point_name, row_solid};
use crate::keep::Result;
use crate::keep::column::Columns;
use crate::names::{ElementId, check};

/// Every standing surface's level on the walk grid's points (`heightmap`): the walks' levels, else the highest other
/// surface's, NaN where none.
fn heightmap(area: &Area, riser: f64) -> Result<(crate::checks::walks::WalkGrid, Vec<f64>)> {
    let wg = walk_grid(area, riser)?;
    let g = wg.grid;
    let mut h = wg.level.clone();
    for j in 0..g.ny {
        for i in 0..g.nx {
            let k = g.idx(i, j);
            if wg.walk[k] {
                continue;
            }
            let p = g.point(i, j);
            h[k] = area
                .surfaces
                .iter()
                .filter(|s| inside(&s.outline, p))
                .map(|s| s.level)
                .fold(f64::NAN, f64::max);
        }
    }
    Ok((wg, h))
}

/// The check on one element's area and the rows that may guard it (module doc).
pub fn guards(area: &Area, rows: &Rows<'_>, e: &ElementId, values: &Values) -> Result<Outcome> {
    let (wg, h) = heightmap(area, values.riser)?;
    let g = wg.grid;
    let lo = g.point(0, 0);
    let hi = g.point(g.nx.saturating_sub(1), g.ny.saturating_sub(1));
    let reach = Aabb3::new(lo.at_z(-f64::MAX), hi.at_z(f64::MAX))?;
    let mut solids = Vec::new();
    for (_, parts) in rows {
        for r in *parts {
            let s = row_solid(r)?;
            if s.aabb()?.intersects(&reach) {
                solids.push(s);
            }
        }
    }
    let columns = Columns::new(&solids)?;
    let drop = 2.0 * values.riser - LEVEL_SLACK;
    let (mut edges, mut open) = (0_usize, Vec::new());
    for j in 0..g.ny {
        for i in 0..g.nx {
            let k = g.idx(i, j);
            if !wg.walk[k] {
                continue;
            }
            let level = h[k];
            let rail = level + values.guard_h;
            for (a, b) in g.neighbours(i, j) {
                let beside = h[g.idx(a, b)];
                if !(beside.is_nan() || level - beside >= drop) {
                    continue;
                }
                edges += 1;
                let (p, q) = (g.point(i, j), g.point(a, b));
                let probes = [p, Vec2::new((p.x + q.x) / 2.0, (p.y + q.y) / 2.0), q];
                let mut guarded = false;
                for probe in probes {
                    guarded |= columns
                        .spans_at(probe)?
                        .iter()
                        .any(|s| s.hi >= rail - LEVEL_SLACK && s.lo <= rail);
                }
                if !guarded {
                    open.push(probes[1].at_z(level));
                }
            }
        }
    }
    let shown: Vec<String> = open
        .iter()
        .take(crate::checks::LIST_MAX)
        .map(|p| point_name(*p))
        .collect();
    let message = format!(
        "{edges} walk edges over a drop of {} or more (grid {GRID}), {} without a guard reaching BALUSTRADE_H {} \
         [{}]",
        2.0 * values.riser,
        open.len(),
        values.guard_h,
        shown.join(", ")
    );
    Ok(Outcome::new(
        check_id(check::GUARDS)?,
        element(e)?,
        open.is_empty(),
        &message,
    )?)
}
