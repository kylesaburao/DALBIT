//! A portal column's rows (package PR2, `column_parts`, `seoul_production_rig.py:306-417`): its own part, the head
//! block to the built top (`_built_top` of the row's `Top`), the base plate with its anchor bolts, nuts and wedge
//! stiffeners, the bolted splice bands, the cap plate when `Cap` holds and the Tower white corner strips, in that
//! order, chunked under `Columns`. Every value in the Python's float order.

use geom::Vec3;
use geom::pymath::radians;
use seoul_core::ElementId;
use seoul_core::consts::towers::{lit_flags, white_finish};
use seoul_core::element::ElementRows;
use seoul_core::facts::{RigBox, RigColumn};
use seoul_core::rows::Shape;

use crate::detail::{
    ANCHOR_NUT_D, ANCHOR_NUT_H, ANCHOR_PROUD, BASE_PLATE_MARGIN, BASE_PLATE_T, CAP_OVERHANG, CAP_T, LIT_W,
    SPLICE_BOLT_L, SPLICE_T, STIFF_H, STIFF_OUT, STREET_Z,
};
use crate::error::ProductionError;
use crate::frame::{Parts, STEEL_LIGHT, palette, steel_flags};
use crate::names::rows::model;
use crate::portal::built_top;

// `seoul_production_rig.py`'s column detail beyond `crate::detail`'s, studs.
/// Anchor bolts' diameter (`ANCHOR_D`, `:172`).
pub const ANCHOR_D: f64 = 0.5;
/// Base stiffeners' thickness (`STIFF_T`, `:176`).
pub const STIFF_T: f64 = 0.4;
/// A stiffener pair's offset from the face's middle, a fraction of the face's half width (`STIFF_SPREAD`, `:179`).
pub const STIFF_SPREAD: f64 = 0.5;
/// Splice bands' pitch up the shaft from the base plate (`SPLICE_PITCH`, `:180`).
pub const SPLICE_PITCH: f64 = 30.0;
/// A splice band's height (`SPLICE_H`, `:181`).
pub const SPLICE_H: f64 = 3.0;
/// No band within this of the built top (`SPLICE_TOP_CLEAR`, `:183`).
pub const SPLICE_TOP_CLEAR: f64 = 12.0;
/// Splice bolts' diameter (`SPLICE_BOLT_D`, `:184`).
pub const SPLICE_BOLT_D: f64 = 0.35;
/// A bolt's offset along the face, a fraction of its half width (`SPLICE_BOLT_ALONG`, `:186`).
pub const SPLICE_BOLT_ALONG: f64 = 0.5;
/// A bolt's offset up and down, a fraction of the band's height (`SPLICE_BOLT_UP`, `:187`).
pub const SPLICE_BOLT_UP: f64 = 0.25;
/// A quarter turn, degrees (`QUARTER_TURN`, `:215`).
pub const QUARTER_TURN: f64 = 90.0;

/// The signs a pair of details takes about a middle.
const PAIR: [f64; 2] = [-1.0, 1.0];
/// The anchors' grid steps about the column's centre.
const GRID: [f64; 3] = [-1.0, 0.0, 1.0];

/// `_add`: `p + k q`.
fn add(p: Vec3, q: Vec3, k: f64) -> Vec3 {
    Vec3::new(p.x + k * q.x, p.y + k * q.y, p.z + k * q.z)
}

/// One face of a column box (`_column_faces`): its outward unit normal, plan yaw, half width and the half depth to it.
struct Face {
    n: Vec3,
    yaw: f64,
    half_w: f64,
    half_d: f64,
}

/// The four faces, from the box's own +x round.
fn faces(s: Vec3, yaw: f64) -> Vec<Face> {
    (0..4u8)
        .map(|k| {
            let face_yaw = yaw + f64::from(k) * QUARTER_TURN;
            let t = radians(face_yaw);
            let (half_d, half_w) = if k % 2 == 0 {
                (s.x / 2.0, s.y / 2.0)
            } else {
                (s.y / 2.0, s.x / 2.0)
            };
            Face {
                n: Vec3::new(t.cos(), t.sin(), 0.0),
                yaw: face_yaw,
                half_w,
                half_d,
            }
        })
        .collect()
}

/// The box's plan axes (cos, sin of its yaw, and the perpendicular).
fn axes(yaw: f64) -> ((f64, f64), (f64, f64)) {
    let t = radians(yaw);
    ((t.cos(), t.sin()), (-t.sin(), t.cos()))
}

/// A round part standing upright (`_vertical_cyl`).
fn upright(parts: &mut Parts, c: Vec3, length: f64, d: f64, fin: &str, flags: &str) -> Result<u32, ProductionError> {
    parts.part(Shape::Cyl, c, Vec3::new(length, d, d), 0.0, QUARTER_TURN, fin, flags)
}

/// The base plate at the street, its anchor bolts and nuts, and the wedge stiffeners (`_column_base`).
fn base(parts: &mut Parts, b: &RigBox, fin: &str, flags: &str) -> Result<(), ProductionError> {
    let (c, s) = (b.c, b.s);
    let plate_top = STREET_Z + BASE_PLATE_T;
    let plate = Vec3::new(
        s.x + 2.0 * BASE_PLATE_MARGIN,
        s.y + 2.0 * BASE_PLATE_MARGIN,
        BASE_PLATE_T,
    );
    let at = Vec3::new(c.x, c.y, STREET_Z + BASE_PLATE_T / 2.0);
    parts.part(Shape::Box, at, plate, b.yaw, 0.0, fin, flags)?;
    let (u, v) = axes(b.yaw);
    let (ou, ov) = (s.x / 2.0 + BASE_PLATE_MARGIN / 2.0, s.y / 2.0 + BASE_PLATE_MARGIN / 2.0);
    for i in GRID {
        for j in GRID {
            if i == 0.0 && j == 0.0 {
                continue;
            }
            let x = c.x + i * ou * u.0 + j * ov * v.0;
            let y = c.y + i * ou * u.1 + j * ov * v.1;
            let bolt = Vec3::new(x, y, plate_top + ANCHOR_PROUD / 2.0);
            upright(parts, bolt, ANCHOR_PROUD, ANCHOR_D, fin, flags)?;
            let nut = Vec3::new(x, y, plate_top + ANCHOR_NUT_H / 2.0);
            upright(parts, nut, ANCHOR_NUT_H, ANCHOR_NUT_D, fin, flags)?;
        }
    }
    for f in faces(s, b.yaw) {
        let side = Vec3::new(-f.n.y, f.n.x, 0.0);
        for sgn in PAIR {
            let p = add(
                Vec3::new(c.x, c.y, plate_top + STIFF_H / 2.0),
                f.n,
                f.half_d + STIFF_OUT / 2.0,
            );
            let p = add(p, side, sgn * STIFF_SPREAD * f.half_w);
            // A wedge's full-height face is at local +Z, plan direction yaw - 90: turned to face the column.
            let size = Vec3::new(STIFF_T, STIFF_OUT, STIFF_H);
            parts.part(Shape::Wedge, p, size, f.yaw + 3.0 * QUARTER_TURN, 0.0, fin, flags)?;
        }
    }
    Ok(())
}

/// The splice bands with their bolts (`_column_shaft`'s first loop), up to SPLICE_TOP_CLEAR under `top`.
fn splices(parts: &mut Parts, b: &RigBox, top: f64, fin: &str, flags: &str) -> Result<(), ProductionError> {
    let c = b.c;
    let mut z = STREET_Z + BASE_PLATE_T + SPLICE_PITCH;
    while z + SPLICE_H / 2.0 <= top - SPLICE_TOP_CLEAR {
        for (k, f) in faces(b.s, b.yaw).iter().enumerate() {
            // The bands on faces 0 and 2 run past the corners to close over the other two's ends.
            let run = 2.0 * f.half_w + if k % 2 == 0 { 2.0 * SPLICE_T } else { 0.0 };
            let p = add(Vec3::new(c.x, c.y, z), f.n, f.half_d + SPLICE_T / 2.0);
            parts.part(
                Shape::Box,
                p,
                Vec3::new(SPLICE_T, run, SPLICE_H),
                f.yaw,
                0.0,
                fin,
                flags,
            )?;
            let side = Vec3::new(-f.n.y, f.n.x, 0.0);
            for i in PAIR {
                for j in PAIR {
                    let q = Vec3::new(c.x, c.y, z + j * SPLICE_BOLT_UP * SPLICE_H);
                    let q = add(q, f.n, f.half_d + SPLICE_T + SPLICE_BOLT_L / 2.0);
                    let q = add(q, side, i * SPLICE_BOLT_ALONG * f.half_w);
                    let bolt = Vec3::new(SPLICE_BOLT_L, SPLICE_BOLT_D, SPLICE_BOLT_D);
                    parts.part(Shape::Cyl, q, bolt, f.yaw, 0.0, fin, flags)?;
                }
            }
        }
        z += SPLICE_PITCH;
    }
    Ok(())
}

/// The Tower white corner strips from the base plate up to `top` (`_column_shaft`'s `lit`).
fn corners(parts: &mut Parts, b: &RigBox, top: f64) -> Result<(), ProductionError> {
    let (c, s) = (b.c, b.s);
    let plate_top = STREET_Z + BASE_PLATE_T;
    let (u, v) = axes(b.yaw);
    let (lit, flags) = (white_finish(), lit_flags());
    for i in PAIR {
        for j in PAIR {
            let x = c.x + i * s.x / 2.0 * u.0 + j * s.y / 2.0 * v.0;
            let y = c.y + i * s.x / 2.0 * u.1 + j * s.y / 2.0 * v.1;
            let at = Vec3::new(x, y, (plate_top + top) / 2.0);
            parts.part(
                Shape::Box,
                at,
                Vec3::new(LIT_W, LIT_W, top - plate_top),
                b.yaw,
                0.0,
                &lit,
                &flags,
            )?;
        }
    }
    Ok(())
}

/// The column's rows (`column_parts`, with `seoul_production.FINISH`'s steel_light and tower_white).
pub fn column_parts(owner: ElementId, column: &RigColumn) -> Result<ElementRows, ProductionError> {
    let b = &column.row;
    let (c, s) = (b.c, b.s);
    let top = built_top(b, column.top);
    let (fin, flags) = (palette(STEEL_LIGHT), steel_flags());
    let mut parts = Parts::new(owner, &b.id, model::COLUMNS)?;
    parts.part(Shape::Box, c, s, b.yaw, 0.0, &fin, &flags)?;
    let shaft_top = c.z + s.z / 2.0;
    if top > shaft_top {
        let head = Vec3::new(c.x, c.y, (shaft_top + top) / 2.0);
        parts.part(
            Shape::Box,
            head,
            Vec3::new(s.x, s.y, top - shaft_top),
            b.yaw,
            0.0,
            &fin,
            &flags,
        )?;
    }
    base(&mut parts, b, &fin, &flags)?;
    splices(&mut parts, b, top, &fin, &flags)?;
    if column.cap {
        let at = Vec3::new(c.x, c.y, top + CAP_T / 2.0);
        let size = Vec3::new(s.x + 2.0 * CAP_OVERHANG, s.y + 2.0 * CAP_OVERHANG, CAP_T);
        parts.part(Shape::Box, at, size, b.yaw, 0.0, &fin, &flags)?;
    }
    corners(&mut parts, b, top)?;
    Ok(parts.finish())
}
