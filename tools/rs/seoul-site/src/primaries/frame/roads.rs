//! The district's boxes the Site keeps off (`seoul_landscape_base.py:236-268`, `:646`): the service road's reach, its
//! legs' rects ([`roads`]), the boulevard's walks and roadway with the forecourt ([`boulevard`], [`forecourt`]), the
//! Bamboo Prism's slot grown by SETBACK ([`slot`]), the boxes before the heads ([`district_boxes`], what `on_site`
//! reads), and the last leg's band ended short of a head ([`dead_end_bands`]).

use geom::Vec2;
use poly::convex::overlap;

use crate::consts::geom::MIN_PIECE;
use crate::consts::site::BAMBOO_PRISM;
use crate::error::SiteError;
use crate::facts::{District, DistrictBlock, PlanRect};
use crate::primaries::view::rect_poly;

/// The service road's reach: its half width and a sidewalk (`Site.reach`).
#[must_use]
pub fn reach(block: &DistrictBlock) -> f64 {
    block.service_road.half + block.service_road.sidewalk
}

/// The site's south edge: the lowest leg less the reach (`south` in `Site.__init__`).
#[must_use]
pub fn south(block: &DistrictBlock) -> f64 {
    lowest_leg(block) - reach(block)
}

/// The lowest leg's y.
#[must_use]
pub fn lowest_leg(block: &DistrictBlock) -> f64 {
    block
        .service_road
        .legs
        .iter()
        .map(|p| p.y)
        .fold(f64::INFINITY, f64::min)
}

/// Each leg's rect grown across by the reach, and along only at a corner it shares with the next or last leg
/// (`Site.roads` before `dead_end_bands`).
#[must_use]
pub fn roads(legs: &[Vec2], reach: f64) -> Vec<PlanRect> {
    let last = legs.len().saturating_sub(2);
    legs.windows(2)
        .enumerate()
        .map(|(i, w)| {
            let (a, b) = (w[0], w[1]);
            let (x0, y0, x1, y1) = (a.x.min(b.x), a.y.min(b.y), a.x.max(b.x), a.y.max(b.y));
            let along_x = y0 == y1;
            let lo = if i > 0 { reach } else { 0.0 };
            let hi = if i < last { reach } else { 0.0 };
            let ahead = if along_x { b.x - a.x } else { b.y - a.y };
            let (ga, gb) = if ahead > 0.0 { (lo, hi) } else { (hi, lo) };
            if along_x {
                [x0 - ga, y0 - reach, x1 + gb, y1 + reach]
            } else {
                [x0 - reach, y0 - ga, x1 + reach, y1 + gb]
            }
        })
        .collect()
}

/// The boulevard's band across y (`district["boulevard"]`): its centre less and plus its half width and south
/// sidewalk (`seoul_site.landscape_district`).
#[must_use]
pub fn boulevard_band(d: &District, block: &DistrictBlock) -> [f64; 2] {
    let r = d.boulevard.half + d.boulevard.sw[0];
    [block.boulevard_y - r, block.boulevard_y + r]
}

/// The boulevard's sidewalk (`Site.walk_w`).
#[must_use]
pub fn walk_w(d: &District, block: &DistrictBlock) -> f64 {
    let [b0, b1] = boulevard_band(d, block);
    (b1 - b0) / 2.0 - d.boulevard.half
}

/// The district's boulevard from the grounds' west edge `x0`: its south walk to where it ends, its roadway and end
/// walk to the paving's end, its north walk to where it ends (`Site.boulevard`).
#[must_use]
pub fn boulevard(d: &District, block: &DistrictBlock, x0: f64) -> [PlanRect; 3] {
    let [b0, b1] = boulevard_band(d, block);
    let w = walk_w(d, block);
    let [s, n] = d.walk_ends;
    [
        [x0, b0, s, b0 + w],
        [x0, b0 + w, block.boulevard_end_x, b1 - w],
        [x0, b1 - w, n, b1],
    ]
}

/// Each walk's strip on from where it ends to the paving's end, when it ends short of it (`Site.forecourt`).
#[must_use]
pub fn forecourt(d: &District, block: &DistrictBlock) -> [Option<PlanRect>; 2] {
    let [b0, b1] = boulevard_band(d, block);
    let w = walk_w(d, block);
    let [s, n] = d.walk_ends;
    let end = block.boulevard_end_x;
    [
        (s < end).then_some([s, b0, end, b0 + w]),
        (n < end).then_some([n, b1 - w, end, b1]),
    ]
}

/// The Bamboo Prism's slot grown by SETBACK (`Site.slot`).
pub fn slot(d: &District) -> Result<PlanRect, SiteError> {
    let t = datum::tower(BAMBOO_PRISM).map_err(|e| SiteError::Name(e.to_string()))?;
    let r = datum::rect(t);
    Ok([r.x0 - d.setback, r.y0 - d.setback, r.x1 + d.setback, r.y1 + d.setback])
}

/// The district boxes before the heads: the boulevard's rects, every leg's rect whole, the slot (`Site.district_boxes`
/// as `on_site` reads it).
pub fn district_boxes(d: &District, block: &DistrictBlock) -> Result<Vec<PlanRect>, SiteError> {
    let mut out = boulevard(d, block, d.bounds[2]).to_vec();
    out.extend(roads(&block.service_road.legs, reach(block)));
    out.push(slot(d)?);
    Ok(out)
}

/// The road's last leg's box `road` as boxes (`dead_end_bands`): `[road]`, or where a head's box comes within `joint`
/// of the band outside the roadway on one side, that band ending two joints short of the head, and the rest of the road
/// whole. A head that meets the roadway, or would leave less than `MIN_PIECE` of the band, leaves the band whole.
#[must_use]
pub fn dead_end_bands(road: &PlanRect, leg: [Vec2; 2], half: f64, heads: &[PlanRect], joint: f64) -> Vec<PlanRect> {
    let [a, b] = leg;
    let get = |p: Vec2, i: usize| if i == 0 { p.x } else { p.y };
    let k = if a.y == b.y { 0 } else { 1 };
    let j = 1 - k;
    let sign = if get(b, k) > get(a, k) { 1.0 } else { -1.0 };
    let line = get(a, j);
    let mut rest = *road;
    let mut roadway = *road;
    roadway[j] = line - half;
    roadway[j + 2] = line + half;
    let mut bands = Vec::new();
    for side in [-1.0, 1.0] {
        let mut band = *road;
        if side > 0.0 {
            band[j] = line + half;
        } else {
            band[j + 2] = line - half;
        }
        let near: Vec<&PlanRect> = heads
            .iter()
            .filter(|h| overlap(&rect_poly(&band), &rect_poly(h), joint))
            .collect();
        if near.is_empty() || near.iter().any(|h| overlap(&rect_poly(&roadway), &rect_poly(h), 0.0)) {
            continue;
        }
        let end = if sign > 0.0 {
            near.iter().map(|h| h[k]).fold(f64::INFINITY, f64::min)
        } else {
            near.iter().map(|h| h[k + 2]).fold(f64::NEG_INFINITY, f64::max)
        } - sign * 2.0 * joint;
        let start = if sign > 0.0 { band[k] } else { band[k + 2] };
        if (end - start) * sign < MIN_PIECE {
            continue;
        }
        band[if sign > 0.0 { k + 2 } else { k }] = end;
        bands.push(band);
        if side > 0.0 {
            rest[j + 2] = line + half;
        } else {
            rest[j] = line - half;
        }
    }
    if bands.is_empty() {
        return vec![*road];
    }
    std::iter::once(rest).chain(bands).collect()
}
