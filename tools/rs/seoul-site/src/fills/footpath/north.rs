//! The north group (`north`, `seoul_landscape.py:691`): a primary path north from the plaza to the promenade on the
//! frame's `north_walk`, the promenade over the frame's `north_run`, pads where the paths meet it, and a link down to
//! the north tower's walk (at the frame's `north_link_x`) and to the east tower's (at its centroid's x).

use geom::Vec2;

use crate::consts::base::{D_PAD, D_PRIMARY};
use crate::error::SiteError;
use crate::facts::Lost;
use crate::fills::footpath::{Ground, axis_x, plaza_reach, tower_link};
use crate::fills::out::Out;
use crate::fills::path::class;

/// The north primary's name.
pub const NORTH: &str = super::NORTH;
/// The promenade's name, and its pads'.
pub const PROMENADE: &str = "promenade";
/// The link down to the north tower's walk.
pub const PROMENADE_NORTH: &str = "promenade_skygate";
/// The link down to the east tower's walk.
pub const PROMENADE_EAST: &str = "promenade_needle";

/// The tower `t`'s footprint.
fn foundation<'a>(g: &Ground<'a>, t: seoul_core::facts::tower_key::TowerKey) -> Result<&'a [geom::Vec2], SiteError> {
    let v = g.view;
    v.towers
        .iter()
        .position(|&k| k == t)
        .and_then(|i| v.foundations.get(i))
        .map(Vec::as_slice)
        .ok_or_else(|| SiteError::Name(format!("no footprint of {}", t.key())))
}

/// The north group: its paths and pads in the Python's order, and the links it couldn't place.
pub fn north(o: &mut Out, g: &Ground<'_>) -> Result<Vec<Lost>, SiteError> {
    let v = g.view;
    let f = v.frame();
    let (yn, cy) = (f.north_walk, v.root.y);
    let sky = foundation(g, v.sides.north)?;
    let needle = foundation(g, v.sides.east)?;
    let (xw, xe) = (f.north_link_x, v.east_x);
    let xn = axis_x(g, cy, yn);
    let ab = (
        Vec2::new(xn, cy + plaza_reach(g, xn)),
        Vec2::new(xn, yn - D_PRIMARY / 2.0),
    );
    g.path(o, NORTH, ab, D_PRIMARY, class::PRIMARY)?;
    let run = (Vec2::new(f.north_run[0], yn), Vec2::new(f.north_run[1], yn));
    g.path(o, PROMENADE, run, D_PRIMARY, class::PRIMARY)?;
    for x in [xw, xn, xe] {
        g.pad(o, Vec2::new(x, yn), D_PRIMARY + 2.0 * D_PAD, PROMENADE)?;
    }
    let mut lost = Vec::new();
    lost.extend(tower_link(o, g, PROMENADE_NORTH, (xw, yn), sky, true)?);
    lost.extend(tower_link(o, g, PROMENADE_EAST, (xe, yn), needle, true)?);
    Ok(lost)
}
