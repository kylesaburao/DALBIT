//! The kiosk's fittings and props, as the house cart has them: the tea urns either side of the pot on the counter's
//! back half (`cartUrn`, `cartPot`), the canopy's hidden light under the ridge, the jars on each fridge's tiers (the
//! terrace's cart props, `Build/init.luau`, its bottles as tea jars) and the tray of upturned glasses at the guest
//! side's first end.

use super::cart::{Inside, count};
use super::lay::{Lay, least};
use super::values::KioskValues;
use super::{Finishes, LIGHT_CANOPY, Layout};
use crate::Result;
use crate::game::park::{DECOR, DECOR_DARK, WALK_FLAGS as SOLID};

/// `n` equal cells' centres along `a0` to `a1` (`Props.spread`).
pub fn spread(a0: f64, a1: f64, n: u32) -> Vec<f64> {
    let w = (a1 - a0) / f64::from(n.max(1));
    (0..n).map(|i| a0 + (f64::from(i) + 0.5) * w).collect()
}

/// The urns and the pot in a row on the counter's back half, the middle one the pot.
pub fn counter_ware(lay: &mut Lay<'_>, l: &Layout, v: &KioskValues, f: &Finishes) -> Result<()> {
    let n = count(v.cart.ware);
    for (i, y) in l.ware.iter().enumerate() {
        let at = [l.ware_x, *y];
        if 2 * i + 1 == usize::try_from(n).unwrap_or(0) {
            pot(lay, at, l.z_top, v, f)?;
        } else {
            urn(lay, at, l.z_top, v, f)?;
        }
    }
    Ok(())
}

/// A tea urn on plan `at` on the top `z`: a brass foot ring, a brass body, a black lid with a brass knob, and a brass
/// tap toward the guests over a dark drip tray.
fn urn(lay: &mut Lay<'_>, at: [f64; 2], z: f64, v: &KioskValues, f: &Finishes) -> Result<()> {
    let (c, fit) = (&v.cart, &v.fit);
    let [x, y] = at;
    let r = c.urn_r;
    let zf = z + c.urn_foot;
    lay.cylinder(at, z, zf, r + fit.collar_d, &f.trim, DECOR)?;
    let zb = zf + c.urn_h;
    lay.cylinder(at, zf, zb, r, &f.trim, DECOR)?;
    let zl = zb + c.urn_lid_h;
    lay.cylinder(at, zb, zl, r - fit.collar_d, &f.body, DECOR)?;
    let k = c.urn_knob / 2.0;
    lay.block([x - k, y - k, zl], [x + k, y + k, zl + c.urn_knob], &f.trim, DECOR)?;
    // The tap at the rows' least section; its handle on it, a coplanar set proud of its sides.
    let (w, zt) = (least(c.tap_w) / 2.0, zf + c.tap_z);
    let xt = x - r - c.tap_l;
    lay.block([xt, y - w, zt - w], [x - r, y + w, zt + w], &f.trim, DECOR)?;
    let hw = w + fit.coplanar_set;
    lay.block(
        [xt, y - hw, zt + w],
        [xt + 2.0 * w, y + hw, zt + w + least(c.urn_knob)],
        &f.body,
        DECOR,
    )?;
    let d = c.drip_w / 2.0;
    lay.block([xt - d / 2.0, y - d, z], [xt + d, y + d, z + c.drip_t], &f.grate, DECOR)?;
    Ok(())
}

/// The pot on plan `at` on the top `z`: a stainless pot with a brass band under its rim, full of tea to a thin disc
/// inside the rim, and a ladle leaning out of it toward the back.
fn pot(lay: &mut Lay<'_>, at: [f64; 2], z: f64, v: &KioskValues, f: &Finishes) -> Result<()> {
    let (c, fit) = (&v.cart, &v.fit);
    let r = c.pot_r;
    let zt = z + c.pot_h;
    lay.cylinder(at, z, zt, r, &f.shelf, DECOR)?;
    let b = c.pot_band;
    lay.cylinder(at, zt - b - least(b), zt - b, r + fit.collar_d, &f.trim, DECOR)?;
    let zs = zt + c.broth_t;
    lay.cylinder(at, zt, zs, r - fit.collar_d, &f.tea, DECOR)?;
    let [x, y] = at;
    lay.tube(
        [x, y, zs],
        [x + c.ladle_l, y, zs + c.ladle_rise],
        c.ladle_r,
        &f.shelf,
        DECOR,
    )?;
    Ok(())
}

/// The canopy's hidden light carrier under the ridge pole, with its `CartCanopy`.
pub fn canopy_light(lay: &mut Lay<'_>, l: &Layout, v: &KioskValues, f: &Finishes) -> Result<()> {
    let c = v.fit.carrier_t / 2.0;
    let zl = l.z_ridge - v.cart.post / 2.0 - v.cart.light_drop;
    let y = (l.frame[1] + l.frame[3]) / 2.0;
    let x = l.x_ridge;
    let carrier = lay.block([x - c, y - c, zl - c], [x + c, y + c, zl + c], &f.hidden, DECOR_DARK)?;
    lay.light(carrier, LIGHT_CANOPY);
    Ok(())
}

/// The jars on each tier of a fridge: its rows across its depth, each as many jars as fit at the pitch along it.
pub fn jars(lay: &mut Lay<'_>, inside: &Inside, v: &KioskValues, f: &Finishes) -> Result<()> {
    let (p, q) = (&v.props, inside.rect);
    let rows = count(v.cart.fridge_rows);
    let per_row = ((q[2] - q[0]) / p.pitch).floor().max(1.0);
    let depth = (q[3] - q[1]) / f64::from(rows.max(1));
    for z in &inside.tiers {
        for k in 0..rows {
            let y = q[1] + (f64::from(k) + 0.5) * depth;
            for x in spread(q[0], q[2], count(per_row)) {
                let zn = z + p.jar_h;
                lay.cylinder([x, y], *z, zn, p.jar_r, &f.ware, DECOR)?;
                lay.cylinder([x, y], zn, zn + p.neck_h, p.neck_r, &f.ware, DECOR)?;
            }
        }
    }
    Ok(())
}

/// The tray of upturned glasses on the top at the guest side's first end.
pub fn glasses(lay: &mut Lay<'_>, l: &Layout, v: &KioskValues, f: &Finishes) -> Result<()> {
    let (c, p) = (&v.cart, &v.props);
    let g = c.glass_tray / 2.0;
    let cc = v.counter;
    let (gx, gy) = (cc[0] + c.edge + g, cc[1] + c.edge + g);
    let zt = l.z_top + least(p.tray_t);
    lay.block([gx - g, gy - g, l.z_top], [gx + g, gy + g, zt], &f.shelf, SOLID)?;
    for x in spread(gx - g, gx + g, count(c.glasses)) {
        lay.cylinder([x, gy], zt, zt + p.tumbler_h, p.tumbler_r, &f.glass, DECOR)?;
    }
    Ok(())
}
