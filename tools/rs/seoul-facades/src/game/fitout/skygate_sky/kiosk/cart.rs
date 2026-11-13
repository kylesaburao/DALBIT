//! The kiosk's stall, as the house drinks cart builds it (`Service.cart`, `Service.cartLayout`, the cart's `Runs`):
//! the counter (its stone top in a brass edge, its black body on a kick with a brass line and a brass foot rail on the
//! guest side), the two glass-front fridges at its ends (`Fitout.vitrine`), and the canopy frame (two gables on brass
//! shoes with brass collars, the eave rails and ridge pole, the canopy and its valances). Every value is the house's
//! ([`KioskValues`]); every point is in the house plan's terms, moved by [`Lay`].

use geom::Vec3;

use super::lay::{Lay, least};
use super::values::KioskValues;
use super::{Finishes, LIGHT_CASE, Layout, Side};
use crate::Result;
use crate::game::park::{DECOR, DECOR_DARK, WALK_FLAGS as SOLID};

/// A plan rect: x0, y0, x1, y1.
pub type Rect = [f64; 4];

/// The strip of `r` on its `side` face from `d0` to `d1` out from the face (negative: inside), over `span` along the
/// face (its whole length when `None`).
pub fn face_rect(r: Rect, side: Side, d0: f64, d1: f64, span: Option<[f64; 2]>) -> Rect {
    let along_x = matches!(side, Side::S | Side::N);
    let [a0, a1] = span.unwrap_or(if along_x { [r[0], r[2]] } else { [r[1], r[3]] });
    match side {
        Side::W => [r[0] - d1, a0, r[0] - d0, a1],
        Side::E => [r[2] + d0, a0, r[2] + d1, a1],
        Side::S => [a0, r[1] - d1, a1, r[1] - d0],
        Side::N => [a0, r[3] + d0, a1, r[3] + d1],
    }
}

/// `r` with its `side` face moved in by `d`.
pub fn inset(r: Rect, side: Side, d: f64) -> Rect {
    match side {
        Side::W => [r[0] + d, r[1], r[2], r[3]],
        Side::E => [r[0], r[1], r[2] - d, r[3]],
        Side::S => [r[0], r[1] + d, r[2], r[3]],
        Side::N => [r[0], r[1], r[2], r[3] - d],
    }
}

/// The box over plan rect `r` from `z0` to `z1`.
fn slab(
    lay: &mut Lay<'_>,
    r: Rect,
    z0: f64,
    z1: f64,
    finish: &seoul_core::finishes::FinishKey,
    flags: crate::game::RowFlags,
) -> Result<usize> {
    lay.block([r[0], r[1], z0], [r[2], r[3], z1], finish, flags)
}

/// The counter: the top, its brass edge, the body on its kick with the guest side's brass line, and the foot rail.
pub fn counter(lay: &mut Lay<'_>, l: &Layout, v: &KioskValues, f: &Finishes) -> Result<()> {
    let (c, fit) = (&v.cart, &v.fit);
    let cc = v.counter;
    let e = least(c.edge);
    slab(
        lay,
        [cc[0] + e, cc[1] + e, cc[2] - e, cc[3] - e],
        l.z_under,
        l.z_top,
        &f.top,
        SOLID,
    )?;
    // The brass edge round the top: its long sides whole, its ends between them.
    let z_edge = l.z_top - c.top_t;
    for r in [
        [cc[0], cc[1], cc[0] + e, cc[3]],
        [cc[2] - e, cc[1], cc[2], cc[3]],
        [cc[0] + e, cc[1], cc[2] - e, cc[1] + e],
        [cc[0] + e, cc[3] - e, cc[2] - e, cc[3]],
    ] {
        slab(lay, r, z_edge, l.z_top, &f.trim, SOLID)?;
    }
    let z_kick = l.floor + fit.kick_h;
    slab(lay, l.body, z_kick, l.z_under, &f.body, SOLID)?;
    let kick = inset(inset(l.body, Side::W, fit.kick_d), Side::E, fit.kick_d);
    slab(lay, kick, l.floor, z_kick, &f.body, SOLID)?;
    let line = face_rect(l.body, Side::W, 0.0, least(fit.brass_line_d), None);
    slab(lay, line, l.z_under - fit.brass_line, l.z_under, &f.trim, DECOR)?;
    // The foot rail along the guest face, on a bracket at each end.
    let (fr, set) = (fit.foot_rail, fit.foot_rail_set);
    let z_rail = l.floor + v.plan.footrest_z;
    let rail = face_rect(l.body, Side::W, set - fr / 2.0, set + fr / 2.0, None);
    slab(lay, rail, z_rail - fr, z_rail, &f.trim, SOLID)?;
    for span in [[l.body[1], l.body[1] + fr], [l.body[3] - fr, l.body[3]]] {
        let bracket = face_rect(l.body, Side::W, 0.0, set - fr / 2.0, Some(span));
        slab(lay, bracket, z_rail - fr, z_rail, &f.trim, SOLID)?;
    }
    Ok(())
}

/// A fridge's inside, for its jars: the rect inside the glass, the posts and the back, and the tiers' tops (the base's,
/// then each shelf's).
pub struct Inside {
    /// The rect.
    pub rect: Rect,
    /// The tiers' tops.
    pub tiers: Vec<f64>,
}

/// A glass-front fridge over `r`, its back on `back`, from the floor to the top's underside (`Fitout.vitrine` with the
/// cart's base and shelves): the base on a kick at the front, the cap, the back panel, two front posts, the glass
/// across the front and down each side, the shelves and a glow strip under the cap with its `CaseGlow`.
pub fn fridge(lay: &mut Lay<'_>, l: &Layout, r: Rect, back: Side, v: &KioskValues, f: &Finishes) -> Result<Inside> {
    let (c, fit) = (&v.cart, &v.fit);
    let fore = back.opposite();
    let (zb, zc) = (l.floor + c.fridge_base, l.z_under - fit.vitrine_cap_h);
    let z_kick = l.floor + fit.kick_h;
    slab(lay, r, z_kick, zb, &f.body, SOLID)?;
    slab(lay, inset(r, fore, fit.kick_d), l.floor, z_kick, &f.body, SOLID)?;
    slab(lay, r, zc, l.z_under, &f.body, SOLID)?;
    slab(lay, face_rect(r, back, -fit.back_t, 0.0, None), zb, zc, &f.body, SOLID)?;
    let (mu, g) = (fit.mullion, fit.glass_t);
    let front = face_rect(r, fore, -mu, 0.0, None);
    for side in back.beside() {
        slab(lay, face_rect(front, side, -mu, 0.0, None), zb, zc, &f.body, SOLID)?;
    }
    let along = if matches!(fore, Side::S | Side::N) {
        [r[0], r[2]]
    } else {
        [r[1], r[3]]
    };
    let glass = face_rect(
        r,
        fore,
        -(mu + g) / 2.0,
        -(mu - g) / 2.0,
        Some([along[0] + mu, along[1] - mu]),
    );
    slab(lay, glass, zb, zc, &f.glass, SOLID)?;
    let side_zone = inset(inset(r, fore, mu), back, fit.back_t);
    for side in back.beside() {
        let pane = face_rect(side_zone, side, -(mu + g) / 2.0, -(mu - g) / 2.0, None);
        slab(lay, pane, zb, zc, &f.glass, SOLID)?;
    }
    let mut inner = side_zone;
    for side in back.beside() {
        inner = inset(inner, side, mu);
    }
    let shelves = c.fridge_shelves;
    let mut tiers = vec![zb];
    for i in 1..=count(shelves) {
        let z = zb + f64::from(i) * (zc - zb) / (shelves + 1.0);
        slab(lay, inner, z - fit.shelf_t, z, &f.shelf, SOLID)?;
        tiers.push(z);
    }
    let glow = face_rect(inner, fore, -fit.glow_w, 0.0, None);
    let lit = slab(lay, glow, zc - fit.diffuser_t, zc, &f.glow, DECOR_DARK)?;
    lay.light(lit, LIGHT_CASE);
    Ok(Inside { rect: inner, tiers })
}

/// A Kit count as a loop bound.
pub fn count(n: f64) -> u32 {
    // Kit's counts are small whole numbers.
    n.max(0.0).round() as u32
}

/// The canopy frame: two gables (posts up to the eaves, rafters up to the ridge) on brass shoes with brass collars,
/// the eave rails and the ridge pole between them, the canopy's two panels mitred at the ridge and a valance under each
/// eave's edge (`Runs.cartFrame`, `cartGable`, `cartRails`, `cartCanopy`, `cartValances`).
pub fn frame(lay: &mut Lay<'_>, l: &Layout, v: &KioskValues, f: &Finishes) -> Result<()> {
    let (c, fit) = (&v.cart, &v.fit);
    let fr = l.frame;
    let h = c.post / 2.0;
    let z_foot = l.floor + fit.sabot_h;
    let (x0, x1) = (fr[0] + h, fr[2] - h);
    for y in l.gables {
        let pts = [
            [x0, y, z_foot],
            [x0, y, l.z_eave],
            [l.x_ridge, y, l.z_ridge],
            [x1, y, l.z_eave],
            [x1, y, z_foot],
        ];
        for w in pts.windows(2) {
            lay.bar([w[0], w[1]], Vec3::Y, c.post, c.post, &f.body, SOLID)?;
        }
        for x in [x0, x1] {
            let s = h + fit.collar_d;
            slab(
                lay,
                [x - s, y - s, x + s, y + s],
                l.floor,
                l.floor + fit.sabot_h,
                &f.trim,
                SOLID,
            )?;
            let zc = l.floor + c.collar_z;
            slab(lay, [x - s, y - s, x + s, y + s], zc, zc + c.collar_h, &f.trim, DECOR)?;
        }
    }
    let r = c.rail / 2.0;
    for (x, z) in [(x0, l.z_eave), (x1, l.z_eave), (l.x_ridge, l.z_ridge)] {
        lay.block(
            [x - r, fr[1] + c.post, z - r],
            [x + r, fr[3] - c.post, z + r],
            &f.body,
            SOLID,
        )?;
    }
    // The canopy, lying on the rafters' tops, past the eaves down the slope and past both gables.
    let t = fit.fabric_t;
    let o = c.canopy_over;
    let a = (l.z_ridge - l.z_eave).atan2(l.x_ridge - x0);
    let lift = (h + t / 2.0) / a.cos();
    let (dx, dz) = (o * a.cos(), o * a.sin());
    let y = (fr[1] + fr[3]) / 2.0;
    let depth = fr[3] - fr[1] + 2.0 * o;
    let ends = [[x0 - dx, y, l.z_eave - dz + lift], [x1 + dx, y, l.z_eave - dz + lift]];
    let ridge = [l.x_ridge, y, l.z_ridge + lift];
    for end in ends {
        lay.bar([end, ridge], Vec3::Y, depth, t, &f.canopy, SOLID)?;
    }
    // A valance under each eave's edge, its ends a coplanar set short of the canopy's.
    let yd = depth / 2.0 - fit.coplanar_set;
    for (p, s) in [(ends[0], -1.0), (ends[1], 1.0)] {
        let cx = p[0] - s * a.sin() * t / 2.0;
        let cz = p[2] - a.cos() * t / 2.0;
        let xi = cx - s * t;
        lay.block(
            [cx.min(xi), p[1] - yd, cz - c.valance_h],
            [cx.max(xi), p[1] + yd, cz + t * a.tan()],
            &f.canopy,
            DECOR,
        )?;
    }
    Ok(())
}
