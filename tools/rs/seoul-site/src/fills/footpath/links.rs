//! The boulevard's links (`footpaths`' loop, `seoul_landscape.py:596`): off each boulevard walk a leg, then a primary
//! link west of the stadium to the plaza on its line ([`link_line`]), with pads where they meet, on to that side's
//! tower's walk ([`tower_link`]); where no link fits between the walk and the tower and the forecourt paves that side's
//! strip, the tower's link starts on the forecourt instead; else a recorded give-up.
//!
//! **The link's line** (rust-site.md section 5, replacing `link_line`'s fixed-point passes). On side `sg` (+1 north,
//! -1 south) the line stands `D["link"]` off the walk edge (`far`), or nearer where a tower's part on that side comes
//! over the run (from `x_start` to where the line meets the plaza's edge and a joint), so the link keeps its half width,
//! a walk and two joints off the part. With `f(y)` that nearer line for the run at `y`, `f` moves only toward the axis
//! as `y` moves away from it (the run lengthens), so the line is the one `y` nearest `far` with `y` on the axis side of
//! `f(y)`. It is found in one pass over the candidates where that can happen: `far`; each part vertex's y; each part
//! edge's y at `x_start`; and each part edge's y at the run's moving end, the line/circle solution of
//! `y + sg * gap = edge(cx - sqrt(R^2 - (y - cy)^2))` (a quadratic), each less `sg * gap`. The first candidate from
//! `far` that clears is the line, and `f(line) = line` is asserted to `BAND_EPS`.

use geom::Vec2;
use poly::band::band_yrange;

use crate::consts::base::{D_LINK, D_LINK_IN, D_PAD, D_PATH, D_PLAZA_R, D_PRIMARY};
use crate::consts::geom::BAND_EPS;
use crate::error::SiteError;
use crate::facts::Lost;
use crate::fills::footpath::{Ground, tower_link};
use crate::fills::out::Out;
use crate::fills::path::class;
use crate::names::ids::FOOTPATHS;
use crate::primaries::frame::roads::boulevard_band;
use crate::primaries::view::poly_center;

/// The two links' group keys and names (`link1` the south walk's, `link2` the north's).
pub const LINKS: [&str; 2] = [FOOTPATHS[2], FOOTPATHS[3]];
/// A link's leg off the walk: this and the link's number.
pub const LINK_LEG: &str = "link_leg";
/// The link on to a tower's walk: this and the link's number.
pub const TOWER_LINK: &str = "tower_link";
/// The links' pads' name.
pub const LINK_PAD: &str = "link";

/// The link's line on side `sg` of the walk edge `edge_y`, its run from `x_start` (see the module doc).
pub fn link_line(g: &Ground<'_>, sg: f64, edge_y: f64, x_start: f64) -> Result<f64, SiteError> {
    let v = g.view;
    let (cx, cy) = (v.root.x, v.root.y);
    let r = D_PLAZA_R + g.pv.joint;
    let gap = D_PRIMARY / 2.0 + g.walk_w + 2.0 * g.pv.joint;
    let parts: Vec<&[Vec2]> = v
        .foundation_parts
        .iter()
        .flatten()
        .filter(|q| (poly_center(q).y - cy) * sg > 0.0)
        .map(Vec::as_slice)
        .collect();
    let far = edge_y + sg * D_LINK;
    let f = |y: f64| {
        let x_end = v.circle_x(y, r, true);
        let over: Vec<(f64, f64)> = parts.iter().filter_map(|q| band_yrange(q, x_start, x_end)).collect();
        if over.is_empty() {
            far
        } else if sg > 0.0 {
            far.min(over.iter().map(|b| b.0).fold(f64::INFINITY, f64::min) - gap)
        } else {
            far.max(over.iter().map(|b| b.1).fold(f64::NEG_INFINITY, f64::max) + gap)
        }
    };
    let mut cands = vec![far];
    for q in &parts {
        let n = q.len();
        for i in 0..n {
            let (a, b) = (q[i], q[(i + 1) % n]);
            cands.push(a.y - sg * gap);
            if a.x == b.x {
                continue;
            }
            let m = (b.y - a.y) / (b.x - a.x);
            if (a.x - x_start) * (b.x - x_start) <= 0.0 {
                cands.push(a.y + (x_start - a.x) * m - sg * gap);
            }
            let c0 = cy + sg * gap - a.y - m * (cx - a.x);
            let disc = m * m * ((1.0 + m * m) * r * r - c0 * c0);
            if disc >= 0.0 {
                for s in [-1.0, 1.0] {
                    cands.push(cy + (-c0 + s * disc.sqrt()) / (1.0 + m * m));
                }
            }
        }
    }
    let mut near: Vec<f64> = cands.into_iter().filter(|c| sg * (far - c) >= 0.0).collect();
    near.sort_by(|a, b| (sg * (far - a)).total_cmp(&(sg * (far - b))));
    let line = near
        .into_iter()
        .find(|&c| sg * (c - f(c)) <= BAND_EPS)
        .ok_or_else(|| SiteError::Name(format!("the boulevard's link on side {sg} has no line that clears")))?;
    if (f(line) - line).abs() > BAND_EPS {
        return Err(SiteError::Name(format!(
            "the boulevard's link on side {sg}: its line y {line:.6} isn't where its run clears (y {:.6})",
            f(line)
        )));
    }
    Ok(line)
}

/// Link `k` (0 the south walk's, 1 the north's): its leg, link, pads and tower link, in the Python's order, and the
/// links it couldn't place.
pub fn link(o: &mut Out, g: &Ground<'_>, k: usize) -> Result<Vec<Lost>, SiteError> {
    let v = g.view;
    let (j, cx, cy) = (g.pv.joint, v.root.x, v.root.y);
    let r = D_PLAZA_R + j;
    let reach = v.frame().reach;
    let west = v
        .facts
        .block
        .service_road
        .legs
        .windows(2)
        .filter(|w| w[0].x == w[1].x && w[0].x < cx - r)
        .map(|w| w[0].x)
        .reduce(f64::max);
    let xw = west.map_or(v.frame().bounds[0] + j, |x| x + reach + j);
    let xl = xw + D_LINK_IN;
    let band = boulevard_band(&v.facts.district, &v.facts.block);
    let (sg, edge_y) = if k == 0 { (-1.0, band[0]) } else { (1.0, band[1]) };
    let x_start = if sg < 0.0 { xw } else { xl - D_PRIMARY / 2.0 };
    let yl = link_line(g, sg, edge_y, x_start)?;
    let found = v
        .foundations
        .iter()
        .filter(|f| (poly_center(f).y - cy) * sg > 0.0)
        .fold(None::<&Vec<Vec2>>, |best, f| match best {
            Some(b) if poly_center(b).x <= poly_center(f).x => Some(b),
            _ => Some(f),
        });
    let n = k + 1;
    let name = LINKS[k];
    let tower_name = format!("{TOWER_LINK}{n}");
    let upper = sg < 0.0;
    let mut lost = Vec::new();
    if (yl - edge_y) * sg < D_PRIMARY / 2.0 + j {
        if let (Some(court), Some(found)) = (v.frame().forecourt[k], found) {
            let line = (court[0] + j / 2.0 + D_PATH / 2.0, edge_y + sg * j);
            lost.extend(tower_link(o, g, &tower_name, line, found, upper)?);
            return Ok(lost);
        }
        lost.push(Lost {
            name: name.to_owned(),
            why: format!(
                "a tower's footprint leaves no room for it between the boulevard's walk (y {edge_y:.1}) and the \
                 tower's walk (its line y {yl:.1})"
            ),
        });
        return Ok(lost);
    }
    let x_end = v.circle_x(yl, r, true);
    let pad_side = D_PRIMARY + 2.0 * D_PAD;
    g.path(
        o,
        name,
        (Vec2::new(x_start, yl), Vec2::new(x_end, yl)),
        D_PRIMARY,
        class::PRIMARY,
    )?;
    let leg = format!("{LINK_LEG}{n}");
    g.path(
        o,
        &leg,
        (Vec2::new(xl, edge_y + sg * j), Vec2::new(xl, yl)),
        D_PATH,
        class::PATH,
    )?;
    g.pad(o, Vec2::new(xl, yl), pad_side, LINK_PAD)?;
    let Some(found) = found else {
        return Ok(lost);
    };
    let tx = x_end - D_PRIMARY;
    g.pad(o, Vec2::new(tx, yl), pad_side, LINK_PAD)?;
    lost.extend(tower_link(o, g, &tower_name, (tx, yl), found, upper)?);
    Ok(lost)
}
