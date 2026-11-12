//! The ramp's guard rail along a kerb strip's middle (`seoul_landscape.py:994`, `rail`): bronze posts every
//! `rail_step` and a brass top rail.

use geom::Vec2;
use poly::Rect;

use crate::consts::base::layer::L_FRAME;
use crate::consts::base::{D_POST, D_RAIL_H, D_RAIL_STEP};
use crate::error::SiteError;
use crate::fills::out::{Course, Out};
use crate::fills::path::Paving;
use crate::names::rows::family;
use crate::names::rows::finish::{F_BRASS, F_BRONZE};

/// The rail along kerb strip `r` on `side` (south and north strips run along x).
pub fn rail(o: &mut Out, pv: &Paving, r: &Rect, side: u8, meta: u32) -> Result<(), SiteError> {
    let (c, rh, pr) = (r.centre, D_RAIL_H, D_POST);
    let along_x = matches!(side, 1 | 3);
    let half = if along_x { r.hu } else { r.hv };
    let top = if along_x {
        Rect::new(c, half, pr / 2.0, 0.0)
    } else {
        Rect::new(c, pr / 2.0, half, 0.0)
    };
    o.part(&top, &Course::new(rh - pr, rh, F_BRASS, family::KERBS, meta))?;
    let post = Course::new(pv.layer(L_FRAME), rh - pr, F_BRONZE, family::KERBS, meta);
    for d in poly::spans::frange(-half + pr, half - pr, D_RAIL_STEP) {
        let at = if along_x {
            Vec2::new(c.x + d, c.y)
        } else {
            Vec2::new(c.x, c.y + d)
        };
        o.part(&Rect::new(at, pr / 2.0, pr / 2.0, 0.0), &post)?;
    }
    Ok(())
}
