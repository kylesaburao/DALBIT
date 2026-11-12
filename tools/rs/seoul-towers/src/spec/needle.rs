//! 바늘 NEEDLE's stone spec (`studio/context/seoul_tower_needle.py` `spec_of(site(ctx))`, its `base_spec`): no bands
//! (its bands are its roof stones, proud solids), the collar's heights, and the proud solids of
//! `seoul_tower_needle_plan.proud` (`:254`): the collar round the shaft and the three outer fins (`_collar_outlines`,
//! `:230`), each fin by its law (`_fin_outlines`), and each roof stone round the course standing on it with its fin
//! wraps (`_roof_outlines`, `:243`). No zones.

use geom::Vec2;
use seoul_core::facts::form::{Outline, PlacedForm, Shape};
use seoul_core::facts::stone::{Proud, ProudKind, ProudLaw};
use seoul_towerkit::needle::{FIN_TOPS, width_at};

use crate::drum_line::offset;
use crate::error::Result;
use crate::kit_form::chamfered;
use crate::law::needle::{COLLAR_Z0, chamfer_at};
use crate::spec::needle_fins::{FIN_DRUM, RoofStone, fin_end, fin_outline, fin_start, roof_stone_z, roof_wraps};
use crate::spec::values::NeedleValues;

/// `seoul_tower_needle_plan.shaft(centre, bearing, z)` (`:88`): the chamfered square of the course holding `z`.
pub fn shaft(centre: Vec2, bearing: f64, z: f64) -> Result<Shape> {
    let w = width_at(z);
    chamfered(centre, w, w, chamfer_at(z), bearing)
}

/// `_collar_outlines(centre, bearing)`: the shaft's ring at the street offset `COLLAR_PROUD`, and each fin but the
/// drum side's grown `COLLAR_PROUD` there.
fn collar_outlines(centre: Vec2, bearing: f64, v: &NeedleValues) -> Result<Vec<Outline>> {
    let mut out = vec![offset(&shaft(centre, bearing, COLLAR_Z0)?.points, v.collar_proud)?];
    for k in (0..FIN_TOPS.len()).filter(|&k| k != FIN_DRUM) {
        out.push(fin_outline(centre, bearing, k, COLLAR_Z0, v.collar_proud)?);
    }
    Ok(out)
}

/// `_roof_outlines(centre, bearing, z0)`: the ring `ROOF_STONE_PROJ` round the course standing on the stone's top,
/// and each wrapped fin grown `ROOF_WRAP_PROJ` at the stone's underside.
fn roof_outlines(centre: Vec2, bearing: f64, z0: f64, stone: &RoofStone, collar_top: f64) -> Result<Vec<Outline>> {
    let top = z0 + stone.t;
    let mut out = vec![offset(&shaft(centre, bearing, top)?.points, stone.proj)?];
    for k in roof_wraps(z0, stone, collar_top)? {
        out.push(fin_outline(centre, bearing, k, z0, stone.wrap_proj)?);
    }
    Ok(out)
}

/// `seoul_tower_needle_plan.proud(centre, bearing)` on the placed form: the collar, the four fins, the roof stones.
pub fn proud(form: &PlacedForm, v: &NeedleValues) -> Result<Vec<Proud>> {
    let (centre, bearing) = (form.centre, form.bearing_deg);
    let (collar_z0, collar_top) = form.collar;
    let mut out = vec![Proud {
        kind: ProudKind::Collar,
        z0: collar_z0,
        z1: collar_top,
        law: ProudLaw::Fixed(collar_outlines(centre, bearing, v)?),
    }];
    for k in 0..FIN_TOPS.len() {
        out.push(Proud {
            kind: ProudKind::Fin,
            z0: fin_start(k, collar_top),
            z1: fin_end(k, collar_top)?,
            law: ProudLaw::NeedleFin { centre, bearing, k },
        });
    }
    let stone = RoofStone {
        t: v.roof_stone_t,
        proj: v.roof_stone_proj,
        wrap_proj: v.roof_wrap_proj,
    };
    for z in roof_stone_z() {
        out.push(Proud {
            kind: ProudKind::Band,
            z0: z,
            z1: z + stone.t,
            law: ProudLaw::Fixed(roof_outlines(centre, bearing, z, &stone, collar_top)?),
        });
    }
    Ok(out)
}
