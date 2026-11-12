//! The district's streets as the Site reads them: a street's section ([`section`], `district_plan.ST[id]` with its
//! `half`, `district_plan.py:113`) and where the boulevard's two walks end ([`walk_ends`], `BV_WALK_ENDS`,
//! `district_plan.py:560`), read from the BLOCKS rows the district built for them (the design's ruling R3).
//!
//! The walks are the extension's sidewalk regions (`BVX_S`, `BVX_N`: `district_plan.site_walks`, `:520`). The south
//! walk's end is the furthest east x1 of a region row lying along the roadway's south curb (its y1 the curb's y): the
//! row east of the T (`:539`, a `BVX_N` row) reaches furthest. The north walk's is that of a row along the north curb
//! (its y0 the curb's y, `:537`). The boulevard's end walk (`:538`) spans the roadway and lies along neither curb.

use luaupage::{Map, Value};

use crate::error::SiteError;
use crate::facts::{PlanRect, StreetSection};
use crate::inputs::district::{at, keys};
use crate::inputs::read::rect_list;

/// A street's halving: its median and its whole width are each halved (`street_half`, `district_plan.py:113`).
const HALF: f64 = 2.0;

/// The STREETS row whose id is `id` (the street list is a list of maps).
fn street<'m>(t: &'m Map, id: &str) -> Result<&'m Map, SiteError> {
    let a = at();
    let Value::List(items) = a.get(t, keys::STREETS, keys::STREETS)? else {
        return Err(a.error(keys::STREETS, "isn't a list of streets").into());
    };
    for (n, v) in items.iter().enumerate() {
        let place = format!("{}[{}]", keys::STREETS, n + 1);
        let m = a.map(v, &place)?;
        if a.string_at(m, keys::ID, &place)? == id {
            return Ok(m);
        }
    }
    Err(a.error(keys::STREETS, &format!("no street {id}")).into())
}

/// Street `id`'s section: its centre line, half width (`median / 2 + lanes * LANE`) and sidewalks.
pub fn section(t: &Map, id: &str) -> Result<StreetSection, SiteError> {
    let a = at();
    let s = street(t, id)?;
    let place = format!("{}.{id}", keys::STREETS);
    let lane = a.number_at(t, keys::LANE, keys::LANE)?;
    let lanes = a.number_at(s, keys::LANES, &place)?;
    let sw = sidewalks(s, &place)?;
    Ok(StreetSection {
        c: a.number_at(s, keys::C, &place)?,
        half: a.number_at(s, keys::MEDIAN, &place)? / HALF + lanes * lane,
        sw,
    })
}

/// Every street's roadway rect, in STREETS order (`district_plan.roadways()`' values: each row's `rect`,
/// `street_at(s, 0)`).
pub fn roadways(t: &Map) -> Result<Vec<PlanRect>, SiteError> {
    let a = at();
    let Value::List(items) = a.get(t, keys::STREETS, keys::STREETS)? else {
        return Err(a.error(keys::STREETS, "isn't a list of streets").into());
    };
    let mut out = Vec::new();
    for (n, v) in items.iter().enumerate() {
        let place = format!("{}[{}]", keys::STREETS, n + 1);
        let m = a.map(v, &place)?;
        out.push(rect_list(a, a.get(m, keys::RECT, &place)?, &place)?);
    }
    Ok(out)
}

/// The Site's walks (`district_plan.site_walk_rects()`): the rects of the BLOCKS rows of
/// [`keys::SITE_WALK_REGIONS`], in page order.
pub fn site_walks(t: &Map) -> Result<Vec<PlanRect>, SiteError> {
    let a = at();
    let mut out = Vec::new();
    for (n, v) in a
        .list(a.get(t, keys::BLOCKS, keys::BLOCKS)?, keys::BLOCKS)?
        .iter()
        .enumerate()
    {
        let place = format!("{}[{}]", keys::BLOCKS, n + 1);
        let m = a.map(v, &place)?;
        if keys::SITE_WALK_REGIONS.contains(&a.string_at(m, keys::ID, &place)?.as_str()) {
            out.push(rect_list(a, a.get(m, keys::RECT, &place)?, &place)?);
        }
    }
    Ok(out)
}

/// A street's two sidewalks' widths.
fn sidewalks(s: &Map, place: &str) -> Result<[f64; 2], SiteError> {
    let a = at();
    let place = format!("{place}.{}", keys::SIDEWALKS);
    let items = a.list(a.get(s, keys::SIDEWALKS, &place)?, &place)?;
    match items.as_slice() {
        [w0, w1] => Ok([a.number(w0, &place)?, a.number(w1, &place)?]),
        _ => Err(a.error(&place, "isn't a pair of widths").into()),
    }
}

/// `BV_WALK_ENDS` (south, north): the x where each of the boulevard's walks ends (the module doc), the boulevard's
/// section `bv`.
pub fn walk_ends(t: &Map, bv: &StreetSection) -> Result<[f64; 2], SiteError> {
    let a = at();
    let (south_curb, north_curb) = (bv.c - bv.half, bv.c + bv.half);
    let mut ends: [Option<f64>; 2] = [None, None];
    for (n, v) in a
        .list(a.get(t, keys::BLOCKS, keys::BLOCKS)?, keys::BLOCKS)?
        .iter()
        .enumerate()
    {
        let place = format!("{}[{}]", keys::BLOCKS, n + 1);
        let m = a.map(v, &place)?;
        if !a.string_at(m, keys::ID, &place)?.starts_with(keys::BOULEVARD_WALKS) {
            continue;
        }
        let [_, y0, x1, y1] = rect_list(a, a.get(m, keys::RECT, &place)?, &place)?;
        let side = if y1 == south_curb {
            0
        } else if y0 == north_curb {
            1
        } else {
            continue;
        };
        ends[side] = Some(ends[side].map_or(x1, |e: f64| e.max(x1)));
    }
    match ends {
        [Some(s), Some(n)] => Ok([s, n]),
        _ => Err(a
            .error(
                keys::BLOCKS,
                "no boulevard walk row along each of the boulevard's curbs",
            )
            .into()),
    }
}
