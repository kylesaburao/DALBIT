//! The towers by side and the north promenade (`seoul_plan.side_tower`, `Site.north_line`, `clear_line`): the east
//! tower (furthest east by centroid) and the north and south ones ([`sides`]); the promenade's path down to the north
//! tower and its run ([`north_line`]); the least clear line over the run ([`clear_line`], exact where the Python
//! halves 48 times: design section 5); and the promenade's line ([`north_walk`]).

use geom::Vec2;
use poly::locate::dist_poly_poly;
use seoul_core::facts::tower_key::TowerKey;

use crate::consts::base::{D_LINK, D_PAD, D_PATH};
use crate::consts::geom::BAND_EPS;
use crate::error::SiteError;
use crate::facts::Footprint;

/// A link's quarter: the north path's offset from the north tower's top corner and its east end (`D["link"] / 4`).
const LINK_QUARTERS: f64 = 4.0;
/// The most floats [`clear_side`] steps the closed form's line toward clear (its float error is a few ulps).
const CLEAR_ULPS: u32 = 8;

/// The towers by side (`seoul_plan.side_tower`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Sides {
    /// The one furthest east.
    pub east: TowerKey,
    /// Of the other two, the one south of the root's y.
    pub south: TowerKey,
    /// The one north of it.
    pub north: TowerKey,
}

/// The towers by side from each footprint's centroid: east the furthest east (the first of equals, in `TOWER_NAMES`
/// order), then south and north of the root's y; an error when the two don't stand one each side.
pub fn sides(footprints: &[Footprint], root: Vec2) -> Result<Sides, SiteError> {
    let mut centres = Vec::new();
    for f in footprints {
        centres.push((f.tower, f.centroid()?));
    }
    let mut east: Option<(TowerKey, Vec2)> = None;
    for &(t, c) in &centres {
        if east.is_none_or(|(_, e)| c.x > e.x) {
            east = Some((t, c));
        }
    }
    let (east, _) = east.ok_or_else(|| SiteError::Name("no footprints".to_owned()))?;
    let rest: Vec<&(TowerKey, Vec2)> = centres.iter().filter(|(t, _)| *t != east).collect();
    let south: Vec<TowerKey> = rest.iter().filter(|(_, c)| c.y < root.y).map(|(t, _)| *t).collect();
    let north: Vec<TowerKey> = rest.iter().filter(|(_, c)| c.y > root.y).map(|(t, _)| *t).collect();
    match (south.as_slice(), north.as_slice()) {
        ([s], [n]) => Ok(Sides {
            east,
            south: *s,
            north: *n,
        }),
        _ => Err(SiteError::Name(format!(
            "the towers but the east one ({}) don't stand one south and one north of the axis y {}",
            east.key(),
            root.y
        ))),
    }
}

/// Where the north promenade's path down to the north tower runs and the promenade's run along x (`Site.north_line`):
/// over its north side, a quarter of a link east of its highest corner (the easternmost of equals) and that far inside
/// its east end; the run from over that path to over the east tower's centre `east_x`, each a path's half width and a
/// pad past it.
#[must_use]
pub fn north_line(sky: &[Vec2], east_x: f64) -> (f64, [f64; 2]) {
    let quarter = D_LINK / LINK_QUARTERS;
    let top = sky.iter().copied().fold(None, |best: Option<Vec2>, p| match best {
        Some(b) if (p.y, p.x) <= (b.y, b.x) => Some(b),
        _ => Some(p),
    });
    let max_x = sky.iter().map(|p| p.x).fold(f64::NEG_INFINITY, f64::max);
    let xw = top.map_or(max_x, |t| t.x + quarter).min(max_x - quarter);
    let reach = D_PATH / 2.0 + D_PAD;
    (xw, [xw - reach, east_x + reach])
}

/// The least line `gap` off a point `q` over `run` asks for: `q.y` plus the rest of `gap` past its distance along x to
/// the run, when that is within `gap`.
fn need(q: Vec2, run: [f64; 2], gap: f64) -> Option<f64> {
    let dx = (run[0] - q.x).max(0.0).max(q.x - run[1]);
    (dx <= gap).then(|| q.y + (gap * gap - dx * dx).sqrt())
}

/// The candidates along side `a`-`b` where [`need`] is greatest: its ends, its crossings of the run's ends and of `gap`
/// past them, and where its offset by `gap` is level beside the run (the arc's tangent).
fn side_candidates(a: Vec2, b: Vec2, run: [f64; 2], gap: f64) -> Vec<Vec2> {
    let mut out = vec![a, b];
    let d = b - a;
    if d.x == 0.0 {
        return out;
    }
    let at_x = |x: f64| {
        let t = (x - a.x) / d.x;
        (0.0..=1.0).contains(&t).then(|| a + d * t)
    };
    for x in [run[0], run[1], run[0] - gap, run[1] + gap] {
        out.extend(at_x(x));
    }
    let s = d.y / d.x;
    let off = gap * s / (1.0 + s * s).sqrt();
    // The arc about the run's west end peaks west of it on a falling side, about its east end east of it on a rising
    // one.
    let tangent = if off < 0.0 { run[0] + off } else { run[1] + off };
    out.extend(at_x(tangent));
    out
}

/// The least y at which a line over `run` stands at least `gap` off every polygon below it (`clear_line`): the upper
/// envelope over the run of each polygon grown by `gap` (vertices as arcs, sides offset), and no lower than the
/// polygons' top where none lies over the run, as the Python's halving starts.
#[must_use]
pub fn clear_line(polys: &[Vec<Vec2>], run: [f64; 2], gap: f64) -> f64 {
    let over = polys.iter().any(|p| {
        let lo = p.iter().map(|q| q.x).fold(f64::INFINITY, f64::min);
        let hi = p.iter().map(|q| q.x).fold(f64::NEG_INFINITY, f64::max);
        lo <= run[1] + BAND_EPS && hi >= run[0] - BAND_EPS
    });
    let top = polys.iter().flatten().map(|q| q.y).fold(f64::NEG_INFINITY, f64::max);
    let mut best = if over { f64::NEG_INFINITY } else { top };
    for p in polys {
        for (i, &a) in p.iter().enumerate() {
            let b = p[(i + 1) % p.len()];
            for q in side_candidates(a, b, run, gap) {
                if let Some(y) = need(q, run, gap) {
                    best = best.max(y);
                }
            }
        }
    }
    best
}

/// The north promenade's line: the service road's south walk `south_walk` mirrored about the root's y, further north
/// where `sky` (the north tower's footprint) needs it to keep `setback` over `run` (`Site.north_walk`), with how far
/// it moved (`north_extra`).
#[must_use]
pub fn north_walk(sky: &[Vec2], run: [f64; 2], setback: f64, root_y: f64, south_walk: f64) -> (f64, f64) {
    let mirrored = 2.0 * root_y - south_walk;
    let extra = (clear_line(&[sky.to_vec()], run, setback) - mirrored).max(0.0);
    if extra == 0.0 {
        return (mirrored, extra);
    }
    let walk = clear_side(sky, run, setback, mirrored + extra);
    (walk, walk - mirrored)
}

/// The least float at or over `y` whose line over `run` stands at least `gap` off `sky`, within [`CLEAR_ULPS`] steps
/// (the closed form's last bits; b5's ruling: the line meets its own constraint exactly, as the Python's halving
/// returns its clear side).
fn clear_side(sky: &[Vec2], run: [f64; 2], gap: f64, y: f64) -> f64 {
    let clear = |y: f64| dist_poly_poly(sky, &[Vec2::new(run[0], y), Vec2::new(run[1], y)]) >= gap;
    let mut y = y;
    for _ in 0..CLEAR_ULPS {
        if clear(y) {
            break;
        }
        y = y.next_up();
    }
    y
}
