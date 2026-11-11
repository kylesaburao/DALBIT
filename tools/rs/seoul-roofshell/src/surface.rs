//! S: the smoothed coefficient (`_k_in`, `_integral2`, `_window_radius`, `_window_in`, `_k_smooth`) and the surface
//! (`height`, `point`, `gradient`, `normal`, `frame`). The window's bridge comes from the bearing index.

use geom::pymath::py_divmod;
use geom::{Vec2, Vec3};
use seoul_core::facts::shell::ShellData;

use crate::consts::{BLEND_STEPS, EPS, SMOOTH_POWER};
use crate::error::{Result, ShellError};
use crate::index;
use crate::outline::{Sector, bearing, find_return, height_in, radius_in, sector};
use crate::plane::unit3;
use crate::turn::{TURN, ccw_from, wrap};
use crate::window::{blended, bridge_radius, eased};

/// `_k_in(sector, radius)`: K in a sector whose R at the bearing is `radius`.
pub fn k_in(s: &ShellData, sector: Sector, radius: f64) -> Result<f64> {
    Ok((height_in(s, sector)? - s.params.centre_z) / radius.powf(s.params.crown_power))
}

/// `_k(theta)`: K at a bearing.
pub fn k_exact(s: &ShellData, theta: f64) -> Result<f64> {
    let t = wrap(theta);
    let sec = sector(s, t)?;
    k_in(s, sec, radius_in(s, sec, t)?)
}

/// `_integral2(theta)`: K's second integral from bearing 0 to theta (any real bearing: the turn repeats).
pub fn integral2(s: &ShellData, theta: f64) -> Result<f64> {
    let tab = &s.table;
    let n = s.params.smooth_grid;
    let (cycles, rest) = py_divmod(theta, TURN);
    let q = rest / tab.step;
    // int(q): q is non-negative, so the cast truncates as Python's int does.
    let j = (q as usize).min(n.saturating_sub(1));
    let f = q - j as f64;
    let at = |v: &[f64], i: usize| {
        v.get(i).copied().ok_or(ShellError::Index {
            what: "K table step",
            index: i,
        })
    };
    let (a, b) = (at(&tab.cum, j)?, at(&tab.cum, j + 1)?);
    let part = at(&tab.cum2, j)? + tab.step * (a * f + (b - a) * f * f / 2.0);
    let (c_n, c2_n) = (at(&tab.cum, n)?, at(&tab.cum2, n)?);
    let whole = cycles * c2_n + TURN * c_n * cycles * (cycles - 1.0) / 2.0;
    Ok(whole + rest * cycles * c_n + part)
}

/// The bridge the outline window reads at a wrapped bearing (the first in the window's order whose span holds it),
/// through the index.
#[must_use]
pub fn window_bridge(s: &ShellData, theta: f64) -> Option<usize> {
    index::candidates(&s.bridge_index, theta)
        .iter()
        .map(|b| *b as usize)
        .find(|b| s.bridges.get(*b).is_some_and(|br| ccw_from(br.start, theta) < br.width))
}

/// The same by the Python's linear scan.
#[must_use]
pub fn window_bridge_linear(s: &ShellData, theta: f64) -> Option<usize> {
    s.bridges.iter().position(|br| ccw_from(br.start, theta) < br.width)
}

/// `_window_radius(sector, theta, radius, r)`: the R the outline window reads at (theta, r).
pub fn window_radius(s: &ShellData, sector: Sector, theta: f64, radius: f64, r: f64) -> Result<f64> {
    if let Some(b) = window_bridge(s, theta).and_then(|b| s.bridges.get(b)) {
        let off = ccw_from(b.start, theta);
        return Ok(blended(
            radius,
            bridge_radius(b, off),
            radius - r,
            s.params.outline_band,
        ));
    }
    let Sector::Return { mouth, .. } = sector else {
        return Ok(radius);
    };
    let ret = find_return(s, mouth).ok_or(ShellError::NoReturn { mouth })?;
    let jump = s
        .eases
        .iter()
        .find(|e| e.mouth == mouth)
        .ok_or(ShellError::NoReturn { mouth })?
        .jump;
    Ok(eased(radius, jump, ccw_from(ret.ray, theta), ret.width / 2.0))
}

/// `_window_in(edge_r, r)`: the window's half-width at radius r on a bearing whose window R is `edge_r`.
#[must_use]
pub fn window_in(s: &ShellData, edge_r: f64, r: f64) -> f64 {
    let p = &s.params;
    let w = if r < s.r_in {
        p.smooth_max * (1.0 - r / s.r_in).powf(SMOOTH_POWER)
    } else {
        0.0
    };
    let reach = edge_r - r;
    if reach <= 0.0 {
        return w;
    }
    w.max(p.outline_slope * p.outline_band.min(reach) / r)
}

/// The smoothstep blend's reach in bearing (`BLEND_STEPS * self._step`).
#[must_use]
pub fn blend(s: &ShellData) -> f64 {
    BLEND_STEPS * s.table.step
}

/// `_k_smooth(theta, r)`: K smoothed by the window.
pub fn k_smooth(s: &ShellData, theta: f64, r: f64) -> Result<f64> {
    let t = wrap(theta);
    let sec = sector(s, t)?;
    let radius = radius_in(s, sec, t)?;
    let exact = k_in(s, sec, radius)?;
    let w = window_in(s, window_radius(s, sec, t, radius, r)?, r);
    if w <= 0.0 {
        return Ok(exact);
    }
    let mean = (integral2(s, theta + w)? - 2.0 * integral2(s, theta)? + integral2(s, theta - w)?) / (w * w);
    let b = blend(s);
    if w < b {
        let t = w / b;
        return Ok(exact + (mean - exact) * t * t * (3.0 - 2.0 * t));
    }
    Ok(mean)
}

/// `height(x, y)`: S.
pub fn height(s: &ShellData, p: Vec2) -> Result<f64> {
    let r = (p.x - s.root.x).hypot(p.y - s.root.y);
    if r < EPS {
        return Ok(s.params.centre_z);
    }
    Ok(s.params.centre_z + k_smooth(s, bearing(s, p), r)? * r.powf(s.params.crown_power))
}

/// `point(x, y)`: the plan point on S.
pub fn point(s: &ShellData, p: Vec2) -> Result<Vec3> {
    Ok(p.at_z(height(s, p)?))
}

/// `gradient(x, y)`: S's gradient by central differences over `normal_step`.
pub fn gradient(s: &ShellData, p: Vec2) -> Result<Vec2> {
    let h = s.params.normal_step;
    let at = |dx: f64, dy: f64| height(s, Vec2::new(p.x + dx, p.y + dy));
    Ok(Vec2::new(
        (at(h, 0.0)? - at(-h, 0.0)?) / (2.0 * h),
        (at(0.0, h)? - at(0.0, -h)?) / (2.0 * h),
    ))
}

/// S's unit normal from its gradient (`_normal_of`).
fn normal_of(g: Vec2) -> Result<Vec3> {
    let n = unit3([-g.x, -g.y, 1.0], "normal")?;
    Ok(Vec3::new(n[0], n[1], n[2]))
}

/// `normal(x, y)`: S's unit normal.
pub fn normal(s: &ShellData, p: Vec2) -> Result<Vec3> {
    normal_of(gradient(s, p)?)
}

/// `frame(x, y, along)`: (normal, tangent, binormal), the tangent the plan direction `along` lifted onto S.
pub fn frame(s: &ShellData, p: Vec2, along: Vec2) -> Result<(Vec3, Vec3, Vec3)> {
    let g = gradient(s, p)?;
    let n = normal_of(g)?;
    let t = unit3([along.x, along.y, g.x * along.x + g.y * along.y], "frame tangent")?;
    let b = unit3(
        [
            n.y * t[2] - n.z * t[1],
            n.z * t[0] - n.x * t[2],
            n.x * t[1] - n.y * t[0],
        ],
        "frame binormal",
    )?;
    Ok((n, Vec3::new(t[0], t[1], t[2]), Vec3::new(b[0], b[1], b[2])))
}
