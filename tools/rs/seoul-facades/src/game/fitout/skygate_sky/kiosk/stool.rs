//! The kiosk's counter stools, as the house's ("counter", `Furniture.stool` and `counterStool`, without the swivel,
//! the back or the joinery the cart's stools don't take): a square cushion (its body, its top panel the Seat, a welt
//! at its top and its foot), a seat pan, four legs splayed in sections onto brass sabots, corner blocks and aprons
//! under the pan, and stretchers at the footrest's height, the front one brass. Square to the plan, the sitter
//! facing plan +x (the cart's `Plan.FACE_E`); the shared counter stool (`pieces.rs`) is declared and not built yet.

use geom::Vec3;

use super::cart::count;
use super::lay::{Lay, least};
use super::values::KioskValues;
use super::{Finishes, Layout};
use crate::Result;
use crate::game::RowFlags;
use crate::game::park::{DECOR, WALK_FLAGS as SOLID};

/// The cushion's top panel: the Seat players sit on, seen.
const SEAT: RowFlags = RowFlags {
    collide: true,
    seat: true,
    shadow: true,
};
/// The four corners (and sides) of a square about its centre.
const SIGNS: [f64; 2] = [-1.0, 1.0];

/// A stool on plan `at`, standing on the kiosk's floor, its seat at the bar seat's height.
pub fn stool(lay: &mut Lay<'_>, l: &Layout, at: [f64; 2], v: &KioskValues, f: &Finishes) -> Result<()> {
    let (s, fit) = (&v.stool, &v.fit);
    let [cx, cy] = at;
    let h = v.plan.stool_half;
    let z_seat = l.floor + v.plan.bar_seat_z;
    let zc = z_seat - s.cushion_h;
    let zp = z_seat - least(s.panel_t);
    let (w, wh) = (s.welt_d, least(s.welt_h));
    lay.block([cx - h, cy - h, zc], [cx + h, cy + h, zp], &f.seat, SOLID)?;
    lay.block_facing_x([cx - h, cy - h, zp], [cx + h, cy + h, z_seat], &f.seat, SEAT)?;
    for z in [zp, zc + fit.coplanar_set + wh / 2.0] {
        let e = h + w;
        lay.block(
            [cx - e, cy - e, z - wh / 2.0],
            [cx + e, cy + e, z + wh / 2.0],
            &f.body,
            DECOR,
        )?;
    }
    let a = h - s.leg_inset - s.leg / 2.0;
    let z_pan = zc - s.pan_t;
    lay.block([cx - a, cy - a, z_pan], [cx + a, cy + a, zc], &f.body, SOLID)?;
    let z_apron = zc - s.apron_h;
    let foot = a + s.splay;
    let z0 = l.floor + fit.sabot_h;
    // A leg's centre at height z: from its top under the pan to its foot on the sabot.
    let leg_at = |su: f64, sv: f64, z: f64| {
        let k = (z_pan - z) / (z_pan - z0);
        let d = a + (foot - a) * k;
        [cx + su * d, cy + sv * d, z]
    };
    let n = count(s.segs).max(1);
    for su in SIGNS {
        for sv in SIGNS {
            for i in 0..n {
                let za = z_pan - f64::from(i) * (z_pan - z0) / f64::from(n);
                let zb = z_pan - f64::from(i + 1) * (z_pan - z0) / f64::from(n);
                let width = s.leg + (s.leg_foot - s.leg) * (f64::from(i) + 0.5) / f64::from(n);
                let across = Vec3::new(-sv, su, 0.0).normalise().unwrap_or(Vec3::Y);
                lay.bar(
                    [leg_at(su, sv, za), leg_at(su, sv, zb)],
                    across,
                    width,
                    width,
                    &f.body,
                    SOLID,
                )?;
            }
            let [x, y, _] = leg_at(su, sv, z0);
            let e = s.leg_foot / 2.0 + fit.collar_d;
            lay.block([x - e, y - e, l.floor], [x + e, y + e, z0], &f.trim, SOLID)?;
            let (bx, by) = (cx + su * (a - s.leg), cy + sv * (a - s.leg));
            let b = s.leg / 2.0;
            lay.block([bx - b, by - b, z_apron], [bx + b, by + b, z_pan], &f.body, SOLID)?;
        }
    }
    for (side, along_x) in [(1.0, true), (-1.0, true), (1.0, false), (-1.0, false)] {
        let (half_u, half_v) = if along_x {
            (a - s.leg / 2.0, s.stretcher / 2.0)
        } else {
            (s.stretcher / 2.0, a - s.leg / 2.0)
        };
        let (x, y) = if along_x {
            (cx, cy + side * a)
        } else {
            (cx + side * a, cy)
        };
        lay.block(
            [x - half_u, y - half_v, z_apron],
            [x + half_u, y + half_v, z_pan],
            &f.body,
            SOLID,
        )?;
    }
    // The stretchers between the legs at the footrest's height: the front one (under the knees, +x) brass. Each stops
    // half its section and a coplanar set short of the legs' centres, inside the legs, so two never meet.
    let z_ring = z_seat - v.plan.seat_z;
    let short = least(s.stretcher) / 2.0 + fit.coplanar_set;
    for (side, along_x) in [(1.0, true), (-1.0, true), (1.0, false), (-1.0, false)] {
        let ends: Vec<[f64; 3]> = SIGNS
            .iter()
            .map(|&t| {
                let mut p = if along_x {
                    leg_at(t, side, z_ring)
                } else {
                    leg_at(side, t, z_ring)
                };
                p[usize::from(!along_x)] -= t * short;
                p
            })
            .collect();
        let finish = if !along_x && side > 0.0 { &f.trim } else { &f.body };
        let across = if along_x { Vec3::Y } else { Vec3::X };
        lay.bar([ends[0], ends[1]], across, s.stretcher, s.stretcher, finish, SOLID)?;
    }
    Ok(())
}
