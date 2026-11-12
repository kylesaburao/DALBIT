//! The deck's furniture, the planting and the guards (html lines 1212 to 1240): the telescopes, benches, bollards and
//! uplights; the pines, maples, bamboo, azaleas and rocks; and the low glass guards along both open edges.

use super::data::Park;
use super::{GROUND, HALF, PY, SIDES, box_w, gblob, gbox, site, truthy};
use crate::Result;
use crate::names::Mat;
use crate::study::Tower;

/// A telescope post's half width and height above the deck (html line 1214).
const SCOPE_POST_HALF: f64 = 0.3;
const SCOPE_POST_H: f64 = 3.6;
/// A telescope head's reach back and forward along plan x, its half width and its top above the deck (html line 1215).
const SCOPE_BACK: f64 = 2.0;
const SCOPE_FORWARD: f64 = 1.6;
const SCOPE_HALF: f64 = 0.45;
const SCOPE_TOP: f64 = 4.5;
/// A bench's seat, from and to above its base (html line 1217).
const SEAT_Z: [f64; 2] = [1.2, 1.6];
/// The bench's legs' inset along plan x and y (html line 1217).
const LEG_INSET: [f64; 2] = [0.4, 0.6];
/// A bollard's half width and height, and its light's half width and top (html line 1218).
const BOLLARD_HALF: f64 = 0.25;
const BOLLARD_H: f64 = 2.4;
const BOLLARD_LIGHT_HALF: f64 = 0.4;
const BOLLARD_LIGHT_TOP: f64 = 3.0;
/// An uplight's half width and height (html line 1219).
const UPLIGHT_HALF: f64 = 0.5;
const UPLIGHT_H: f64 = 0.5;

/// A pine pad's height radius (html line 1224).
const PAD_RY: f64 = 1.3;
/// A maple clump's spread and height, each times its radius (html line 1228).
const LEAF_SPREAD: f64 = 1.5;
const LEAF_TALL: f64 = 0.9;
/// A culm's least half width (html line 1231).
const CULM_MIN_HALF: f64 = 0.3;
/// A culm crown's height up the culm, spread and height, each times its radius (html line 1233).
const CROWN_UP: f64 = 0.86;
const CROWN_SPREAD: f64 = 0.7;
const CROWN_TALL: f64 = 1.4;
/// Every third azalea flowers, from the first (html line 1235, `k % 3 === 0`).
const AZALEA_EVERY: usize = 3;
/// An azalea's centre and height, each times its height (html line 1235).
const AZALEA_MID: f64 = 0.6;
const AZALEA_TALL: f64 = 0.7;
/// A rock's centre up its height, and its size's share (html line 1236).
const ROCK_MID: f64 = 0.4;
const ROCK_SHARE: f64 = 0.6;

/// The guards' z either side of the axis (html line 1238).
const GUARD_Z: f64 = 108.2;
/// The guard's glass, its rail and its kerb: material, y above the ledge, w, h and d, on the axis (html line 1239).
const GUARD: [(Mat, [f64; 4]); 3] = [
    (Mat::Bglass, [2.2, 323.0, 4.0, 0.4]),
    (Mat::SigRail, [4.3, 323.0, 0.4, 0.7]),
    (Mat::Dark, [0.4, 323.0, 0.8, 0.9]),
];
/// The guards' x, on the axis (html line 1239).
const GUARD_X: f64 = 0.0;

/// The observation deck's telescopes, the benches and the lights (html lines 1212 to 1219).
pub(super) fn furniture(t: &mut Tower, g: &Park) -> Result<()> {
    let deck = g.deck[4];
    for s in &g.scopes {
        let h = SCOPE_POST_HALF;
        let (x0, y0, x1, y1) = (s[0] - h, s[1] - h, s[0] + h, s[1] + h);
        gbox(
            t,
            site::SCOPE_POSTS,
            Mat::Dark,
            x0,
            y0,
            x1,
            y1,
            deck,
            deck + SCOPE_POST_H,
        )?;
        let (x0, y0, x1, y1) = (
            s[0] - SCOPE_BACK,
            s[1] - SCOPE_HALF,
            s[0] + SCOPE_FORWARD,
            s[1] + SCOPE_HALF,
        );
        gbox(
            t,
            site::SCOPE_HEADS,
            Mat::Rail,
            x0,
            y0,
            x1,
            y1,
            deck + SCOPE_POST_H,
            deck + SCOPE_TOP,
        )?;
    }
    for b in &g.benches {
        gbox(
            t,
            site::BENCHES,
            Mat::Oak,
            b[0],
            b[1],
            b[2],
            b[3],
            b[4] + SEAT_Z[0],
            b[4] + SEAT_Z[1],
        )?;
        let [ix, iy] = LEG_INSET;
        gbox(
            t,
            site::BENCHES,
            Mat::Dark,
            b[0] + ix,
            b[1] + iy,
            b[2] - ix,
            b[3] - iy,
            b[4],
            b[4] + SEAT_Z[0],
        )?;
    }
    for b in &g.bollards {
        let h = BOLLARD_HALF;
        gbox(
            t,
            site::BOLLARDS,
            Mat::Dark,
            b[0] - h,
            b[1] - h,
            b[0] + h,
            b[1] + h,
            GROUND,
            BOLLARD_H,
        )?;
        let h = BOLLARD_LIGHT_HALF;
        gbox(
            t,
            site::BOLLARDS,
            Mat::Line,
            b[0] - h,
            b[1] - h,
            b[0] + h,
            b[1] + h,
            BOLLARD_H,
            BOLLARD_LIGHT_TOP,
        )?;
    }
    for u in &g.uplights {
        let h = UPLIGHT_HALF;
        gbox(
            t,
            site::UPLIGHTS,
            Mat::Line,
            u[0] - h,
            u[1] - h,
            u[0] + h,
            u[1] + h,
            u[2],
            u[2] + UPLIGHT_H,
        )?;
    }
    Ok(())
}

/// The pines, maples, bamboo, azaleas and rocks (html lines 1220 to 1236).
pub(super) fn planting(t: &mut Tower, g: &Park) -> Result<()> {
    for p in &g.pines {
        let (a, b, r) = (p.foot, p.head, p.half);
        let (mx, my) = ((a[0] + b[0]) / HALF, (a[1] + b[1]) / HALF);
        gbox(
            t,
            site::PINE_TRUNKS,
            Mat::Trunk,
            mx - r,
            my - r,
            mx + r,
            my + r,
            a[2],
            b[2],
        )?;
        for d in &p.pads {
            gblob(t, site::PINE_PADS, Mat::Pine, d[0], d[1], d[2], d[3], PAD_RY, d[3])?;
        }
    }
    for m in &g.maples {
        let [x, y, z, r] = m.foot;
        gbox(
            t,
            site::MAPLE_TRUNKS,
            Mat::Trunk,
            x - r,
            y - r,
            x + r,
            y + r,
            z,
            m.head[2],
        )?;
        let mat = if truthy(m.red) { Mat::Maple } else { Mat::Green };
        for l in &m.leaves {
            let (spread, tall) = (l[3] * LEAF_SPREAD, l[3] * LEAF_TALL);
            gblob(t, site::MAPLE_LEAVES, mat, l[0], l[1], l[2], spread, tall, spread)?;
        }
    }
    for q in &g.culms {
        let w = CULM_MIN_HALF.max(q[4]);
        gbox(
            t,
            site::CULMS,
            Mat::Bamboo,
            q[0] - w,
            q[1] - w,
            q[0] + w,
            q[1] + w,
            q[2],
            q[2] + q[3],
        )?;
        if q[5] > 0.0 {
            let (z, spread) = (q[2] + q[3] * CROWN_UP, q[5] * CROWN_SPREAD);
            gblob(
                t,
                site::CULM_CROWNS,
                Mat::Bamboo,
                q[0],
                q[1],
                z,
                spread,
                q[5] * CROWN_TALL,
                spread,
            )?;
        }
    }
    for (k, a) in g.azaleas.iter().enumerate() {
        let mat = if k % AZALEA_EVERY == 0 { Mat::Azalea } else { Mat::Green };
        gblob(
            t,
            site::AZALEAS,
            mat,
            a[0],
            a[1],
            a[2] + a[4] * AZALEA_MID,
            a[3],
            a[4] * AZALEA_TALL,
            a[3],
        )?;
    }
    for r in &g.rocks {
        let (rx, ry, rz) = (r[3] * ROCK_SHARE, r[5] * ROCK_SHARE, r[4] * ROCK_SHARE);
        gblob(
            t,
            site::ROCKS,
            Mat::Rock,
            r[0],
            r[1],
            r[2] + r[5] * ROCK_MID,
            rx,
            ry,
            rz,
        )?;
    }
    Ok(())
}

/// The low glass guards along both open edges (html lines 1237 to 1240).
pub(super) fn guards(t: &mut Tower) -> Result<()> {
    for sd in SIDES {
        for (mat, [y, w, h, d]) in GUARD {
            box_w(t, site::GUARDS, mat, GUARD_X, PY + y, sd * GUARD_Z, w, h, d)?;
        }
    }
    Ok(())
}
