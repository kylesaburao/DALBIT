//! context_plan.py `extents(t)`: the plan rectangles that hold everything a tower's design builds where it reaches
//! past its slot, design by design, in the Python's order of operations.

use std::f64::consts::SQRT_2;

use crate::designs::{DESIGNS, DesignName, Designs};
use crate::detail::DETAIL;
use crate::error::DatumError;
use crate::pymath::radians;
use crate::shapes::{PlanRect, box_rect};
use crate::tables::TIER;
use crate::towers::{Tower, tower};

/// The divisor that halves a size (context_plan.py `/ 2`).
const HALF: f64 = 2.0;
/// Jade Pagoda's first plate, which doesn't flare (context_plan.py `(D["plates"] - 1) * D["flare"]`).
const UNFLARED_PLATES: f64 = 1.0;

/// The rectangles of tower `t`'s design: the first holds the tower itself; the twins' bridge adds one. A bridge to a
/// tower `TOWERS` doesn't hold is [`DatumError::UnknownTower`].
pub fn extents(t: &Tower) -> Result<Vec<PlanRect>, DatumError> {
    let d: &Designs = &DESIGNS;
    let (cx, cy) = t.c;
    let (hx, hy) = (t.s.0 / HALF, t.s.1 / HALF);
    let s = hx.min(hy);
    let so = TIER.slab_out;
    let square = |r: f64| vec![box_rect(cx, cy, r, r)];
    Ok(match t.design {
        DesignName::HanjiLantern => {
            let design = &d.hanji_lantern;
            let last = design.profile.last().ok_or(DatumError::EmptyList {
                what: "hanji_lantern.profile",
            })?;
            let widest = design
                .profile
                .iter()
                .map(|q| q.1.max(q.2))
                .fold(f64::NEG_INFINITY, f64::max);
            let h = s * widest + so;
            let top_half = last.1;
            let lantern = &design.lantern;
            square(h.max(s * top_half * lantern.size + lantern.eave))
        }
        DesignName::DancheongFrame => {
            let gongpo = &d.dancheong_frame.gongpo;
            let r = hx + f64::from(gongpo.n) * gongpo.step;
            let mut out = square(r);
            if let Some(bridge) = &t.bridge {
                let o = tower(bridge.to())?;
                let b = &DETAIL.bridge;
                let w = t.s.1.min(o.s.1) * b.w / HALF + (b.truss_out + b.chord);
                out.push(PlanRect {
                    x0: cx.min(o.c.0),
                    y0: cy - w,
                    x1: cx.max(o.c.0),
                    y1: cy + w,
                });
            }
            out
        }
        DesignName::JadePagoda => vec![jade_pagoda(t, s)?],
        DesignName::DragonGarden => {
            let design = &d.dragon_garden;
            square((s * design.side.max(design.side_top) + so + design.spine) * SQRT_2)
        }
        DesignName::LotusStar => {
            let design = &d.lotus_star;
            let empty = DatumError::EmptyList {
                what: "lotus_star.scales",
            };
            let (Some(&first), Some(&last)) = (design.scales.first(), design.scales.last()) else {
                return Err(empty);
            };
            let h = s * design.side * first;
            let r = h * SQRT_2 + design.fin.d;
            let petal = &design.petal;
            let ht = s * design.side * last;
            let tilt = petal.tilt[0].max(petal.tilt[1]);
            square(r.max(ht * petal.r + petal.size * SQRT_2 * radians(tilt).sin()))
        }
        DesignName::BambooPrism => {
            let design = &d.bamboo_prism;
            square(s * design.side + so.max(design.node_lip))
        }
        DesignName::InkStone => {
            let design = &d.ink_stone;
            let h = s * design.side;
            let mut r = h + so;
            for pr in &design.piers {
                let foot = h - TIER.glass_in + design.pier_gap + design.pier_d + pr.lean.max(0.0);
                r = r.max(foot).max(pr.at.abs() * h + s * pr.w);
            }
            square(r)
        }
        DesignName::GardenBreaks => {
            let design = &d.garden_breaks;
            square(s * design.side + so.max(design.louvre.d - TIER.glass_in))
        }
        DesignName::SkyPark => {
            let design = &d.sky_park;
            let mut out: Vec<PlanRect> = design
                .slabs
                .iter()
                .map(|q| box_rect(cx + q.x * hx, cy + q.y * hy, q.w * hx + so, q.d * hy + so))
                .collect();
            out.push(box_rect(cx, cy, hx, design.terraces.w * hy));
            out
        }
        DesignName::ConservatoryRing => {
            let design = &d.conservatory_ring;
            let mut out: Vec<PlanRect> = design
                .towers
                .iter()
                .map(|q| box_rect(cx + q.x * hx, cy + q.y * hy, q.s * hx + so, q.s * hx + so))
                .collect();
            let ring = &design.ring;
            let r = ring.half * hx + ring.w / HALF + ring.eave.max(ring.rib_w);
            out.push(box_rect(cx, cy, r, r));
            out
        }
    })
}

/// Jade Pagoda's reach: the podium, then each tier's eaves turned by its yaw (the tiers take `yaws` in turn).
fn jade_pagoda(t: &Tower, s: f64) -> Result<PlanRect, DatumError> {
    let design = &DESIGNS.jade_pagoda;
    let (cx, cy) = t.c;
    let (hx, hy) = (t.s.0 / HALF, t.s.1 / HALF);
    let (mut rx, mut ry) = (hx * design.base, hy * design.base);
    if design.yaws.is_empty() {
        return Err(DatumError::EmptyList {
            what: "jade_pagoda.yaws",
        });
    }
    let flare = (f64::from(design.plates) - UNFLARED_PLATES) * design.flare;
    for (i, &yaw) in (0..design.tiers).zip(design.yaws.iter().cycle()) {
        let he = s * design.tier * design.narrow.powf(f64::from(i)) + flare + design.eave.out;
        let (ex, ey) = crate::shapes::turned_reach(he, yaw, design.eave.tip);
        rx = rx.max(ex);
        ry = ry.max(ey);
    }
    Ok(box_rect(cx, cy, rx, ry))
}
