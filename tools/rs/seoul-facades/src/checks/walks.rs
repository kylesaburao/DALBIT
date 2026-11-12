//! `towers.walks` (the clearance standard, README section 4: every seat, room, door and zone reachable at its width):
//! the Sky Garden's walkability check (`check_walk`, `skygarden_plan.py:1227`) over an [`Area`]. On the [`GRID`]:
//! - a point is walk where a walk's outline holds it, at that walk's level (a later walk wins) and needing half the
//!   widest width over it; it is blocked off the walks and on an obstacle;
//! - a walk point is clear when no blocked point is nearer than its need plus one step (`clear_masks`, exact: a corridor
//!   exactly as wide as the width passes);
//! - the flood starts at the clear points within half the start's walk width and [`START_REACH`] of the start, and
//!   steps between neighbouring clear points whose levels differ by at most a riser (`Plan.STAIR_RISER`);
//! - every target is reached within [`REACHED_TOL`] (`reached_in`).
//!
//! The Sky Garden's stepping-stone chain (a scripted leg, not a walk) is the garden's own and isn't ported.

use std::collections::VecDeque;

use ::checks::Outcome;
use geom::Vec2;

use crate::checks::grid::{Area, GRID, Grid, LEVEL_SLACK, REACH_SLACK, REACHED_TOL, START_REACH, distance2, inside};
use crate::checks::{LIST_MAX, Values, check_id, element};
use crate::keep::{KeepError, Result};
use crate::names::{ElementId, check};

/// The walk points of an area on its grid: whether each is walk, its level (NaN off the walks) and its need (half
/// the widest width over it).
#[derive(Clone, Debug, PartialEq)]
pub struct WalkGrid {
    /// The grid.
    pub grid: Grid,
    /// Walk or not.
    pub walk: Vec<bool>,
    /// The level.
    pub level: Vec<f64>,
    /// The need.
    pub need: Vec<f64>,
}

/// The area's walk points (`walk_grid`), on a grid over its walks and surfaces.
pub fn walk_grid(area: &Area, riser: f64) -> Result<WalkGrid> {
    let grid = Grid::over(
        area.walks
            .iter()
            .map(|w| w.outline.as_slice())
            .chain(area.surfaces.iter().map(|s| s.outline.as_slice())),
    )?;
    let mut walk = vec![false; grid.len()];
    let mut level = vec![f64::NAN; grid.len()];
    let mut need = vec![0.0_f64; grid.len()];
    for j in 0..grid.ny {
        for i in 0..grid.nx {
            let (p, k) = (grid.point(i, j), grid.idx(i, j));
            for w in area.walks.iter().filter(|w| inside(&w.outline, p)) {
                walk[k] = true;
                level[k] = w.level.at(p, riser);
                need[k] = need[k].max(w.width / 2.0);
            }
        }
    }
    Ok(WalkGrid {
        grid,
        walk,
        level,
        need,
    })
}

/// Whether the flood reached a point within [`REACHED_TOL`] of `p` on each axis (`reached_in`).
fn reached(g: &Grid, seen: &[bool], p: Vec2) -> bool {
    let span = |c: f64, n: usize| {
        let lo = ((c - REACHED_TOL) / GRID).ceil().max(0.0);
        let hi = ((c + REACHED_TOL) / GRID).floor().min(n as f64 - 1.0);
        // Clamped to the grid, so the conversions are exact.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        let r = lo as usize..=hi.max(-1.0) as usize;
        (lo <= hi).then_some(r)
    };
    let (Some(is), Some(js)) = (span(p.x - g.x0, g.nx), span(p.y - g.y0, g.ny)) else {
        return false;
    };
    js.into_iter().any(|j| is.clone().any(|i| seen[g.idx(i, j)]))
}

/// The points the flood reaches from the area's start (module doc), with the grid.
pub fn flood(area: &Area, riser: f64) -> Result<(WalkGrid, Vec<bool>)> {
    let wg = walk_grid(area, riser)?;
    let g = wg.grid;
    let mut blocked: Vec<bool> = wg.walk.iter().map(|w| !w).collect();
    for j in 0..g.ny {
        for i in 0..g.nx {
            if area.obstacles.iter().any(|o| inside(o, g.point(i, j))) {
                blocked[g.idx(i, j)] = true;
            }
        }
    }
    let d2 = distance2(&g, &blocked);
    let ok: Vec<bool> = (0..g.len())
        .map(|k| wg.walk[k] && d2[k].sqrt() * GRID >= wg.need[k] + GRID - REACH_SLACK)
        .collect();
    let start_half = area
        .walks
        .iter()
        .filter(|w| inside(&w.outline, area.start))
        .map(|w| w.width / 2.0)
        .reduce(f64::max)
        .ok_or_else(|| KeepError::Input {
            what: "towers.walks",
            reason: format!("the start ({:.1}, {:.1}) is on no walk", area.start.x, area.start.y),
        })?;
    let mut seen = vec![false; g.len()];
    let mut queue = VecDeque::new();
    for j in 0..g.ny {
        for i in 0..g.nx {
            let p = g.point(i, j);
            let k = g.idx(i, j);
            if ok[k] && (p.x - area.start.x).hypot(p.y - area.start.y) <= start_half + START_REACH {
                seen[k] = true;
                queue.push_back((i, j));
            }
        }
    }
    while let Some((i, j)) = queue.pop_front() {
        let here = wg.level[g.idx(i, j)];
        for (a, b) in g.neighbours(i, j) {
            let k = g.idx(a, b);
            if ok[k] && !seen[k] && (wg.level[k] - here).abs() <= riser + LEVEL_SLACK {
                seen[k] = true;
                queue.push_back((a, b));
            }
        }
    }
    Ok((wg, seen))
}

/// The check on one element's area, a riser being `values.riser`.
pub fn walks(area: &Area, e: &ElementId, values: &Values) -> Result<Outcome> {
    let (wg, seen) = flood(area, values.riser)?;
    let g = wg.grid;
    let missed: Vec<&str> = area
        .targets
        .iter()
        .filter(|(_, p)| !reached(&g, &seen, *p))
        .map(|(name, _)| name.as_str())
        .collect();
    let shown: Vec<&str> = missed.iter().take(LIST_MAX).copied().collect();
    let message = format!(
        "{} walks, {} targets from ({:.1}, {:.1}), {} not reached at their walks' widths [{}]",
        area.walks.len(),
        area.targets.len(),
        area.start.x,
        area.start.y,
        missed.len(),
        shown.join(", ")
    );
    Ok(Outcome::new(
        check_id(check::WALKS)?,
        element(e)?,
        missed.is_empty(),
        &message,
    )?)
}
