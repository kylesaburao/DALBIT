//! The guard booth (`seoul_landscape.py:745`, `booth`): a dark-stone base, bronze corner posts, glass on three sides
//! (open to the north), a bronze roof and two lettered plates over its open side, 경비실 over SECURITY.

use geom::Vec2;
use poly::Rect;

use crate::consts::base::{D_BOOTH, D_POST, D_ROOF, D_SIGN_GAP, D_SIGN_H, D_SIGN_T};
use crate::consts::landscape::{BOOTH_SIGNS, YARD_PLACEMENT};
use crate::error::SiteError;
use crate::facts::Surface;
use crate::fills::out::{Course, Out};
use crate::names::rows::finish::{F_BRASS, F_BRONZE, F_DARK, F_GLASS, FACE_FRONT, SIGN_FONT};
use crate::names::rows::{family, role};
use seoul_core::rows::Ref;
use seoul_core::rows::names::SIGN_PLATE;

/// The booth centred at `(cx, cy)`.
pub fn booth(o: &mut Out, cx: f64, cy: f64) -> Result<(), SiteError> {
    let meta = o.house_meta(role::YARD_BOOTH, YARD_PLACEMENT)?;
    let [w, dpt, h, base] = D_BOOTH;
    let (post, roof, t) = (2.0 * D_POST, D_ROOF, D_SIGN_T);
    let fam = family::YARD;
    let r = |x: f64, y: f64, hu: f64, hv: f64| Rect::new(Vec2::new(x, y), hu, hv, 0.0);
    o.part(
        &r(cx, cy, w / 2.0, dpt / 2.0),
        &Course::new(0.0, base, F_DARK, fam, meta).surface(Surface::Pave),
    )?;
    for sx in [-1.0, 1.0] {
        for sy in [-1.0, 1.0] {
            let p = r(
                cx + sx * (w - post) / 2.0,
                cy + sy * (dpt - post) / 2.0,
                post / 2.0,
                post / 2.0,
            );
            o.part(&p, &Course::new(base, h - roof, F_BRONZE, fam, meta))?;
        }
    }
    let glass = Course::new(base, h - roof, F_GLASS, fam, meta);
    o.part(&r(cx, cy - dpt / 2.0 + post / 2.0, w / 2.0 - post, t / 2.0), &glass)?;
    for sx in [-1.0, 1.0] {
        o.part(
            &r(cx + sx * (w / 2.0 - post / 2.0), cy, t / 2.0, dpt / 2.0 - post),
            &glass,
        )?;
    }
    o.part(
        &r(cx, cy, w / 2.0 + post, dpt / 2.0 + post),
        &Course::new(h - roof, h, F_BRONZE, fam, meta),
    )?;
    let mut z = h - roof;
    for text in BOOTH_SIGNS {
        let plate = r(cx, cy + dpt / 2.0 + t / 2.0, w / 2.0 - post, t / 2.0);
        let i = o.part(&plate, &Course::new(z - D_SIGN_H, z, F_DARK, fam, meta))?;
        o.writer()
            .sign(Ref::Local(i), FACE_FRONT, text, SIGN_FONT, F_BRASS, SIGN_PLATE)?;
        z -= D_SIGN_H + D_SIGN_GAP;
    }
    Ok(())
}
