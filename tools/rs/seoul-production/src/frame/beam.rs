//! A kept collecting beam's rows (package PR2, `beam_parts`, `seoul_production_rig.py:420-438`): the member, its top
//! and bottom flange plates and its web stiffener pairs, in that order, chunked under `Beams`. Every value in the
//! Python's float order.

use geom::Vec3;
use geom::pymath::{degrees, hypot, radians};
use seoul_core::ElementId;
use seoul_core::element::ElementRows;
use seoul_core::facts::RigBar;
use seoul_core::rows::Shape;

use crate::detail::{FLANGE_OUT, FLANGE_T};
use crate::error::ProductionError;
use crate::frame::{Parts, STRUCTURAL, palette, steel_flags};
use crate::names::rows::model;

// `seoul_production_rig.py`'s beam detail, studs.
/// Web stiffener pairs about this far apart, in an even count (`WEB_STIFF_PITCH`, `:198`).
pub const WEB_STIFF_PITCH: f64 = 12.0;
/// A web stiffener's thickness (`WEB_STIFF_T`, `:199`).
pub const WEB_STIFF_T: f64 = 0.4;
/// No stiffener within this of a beam end (`WEB_STIFF_END_CLEAR`, `:200`).
pub const WEB_STIFF_END_CLEAR: f64 = 8.0;

/// The two sides of the beam's middle.
const PAIR: [f64; 2] = [-1.0, 1.0];

/// `_add`: `p + k q`.
fn add(p: Vec3, q: Vec3, k: f64) -> Vec3 {
    Vec3::new(p.x + k * q.x, p.y + k * q.y, p.z + k * q.z)
}

/// A member's frame as `_axes` turns it: (yaw, pitch, length, along, across, up). An error for a plumb member.
pub(crate) fn member_axes(a: Vec3, b: Vec3) -> Result<(f64, f64, f64, Vec3, Vec3, Vec3), ProductionError> {
    let (dx, dy, dz) = (b.x - a.x, b.y - a.y, b.z - a.z);
    let run = hypot(dx, dy);
    if run <= 0.0 {
        return Err(ProductionError::Name(format!("no detail on a plumb member at {a:?}")));
    }
    let yaw = degrees(dy.atan2(dx));
    let pitch = degrees(dz.atan2(run));
    let (y, p) = (radians(yaw), radians(pitch));
    let along = Vec3::new(p.cos() * y.cos(), p.cos() * y.sin(), p.sin());
    let across = Vec3::new(-y.sin(), y.cos(), 0.0);
    let up = Vec3::new(-p.sin() * y.cos(), -p.sin() * y.sin(), p.cos());
    Ok((yaw, pitch, (run * run + dz * dz).sqrt(), along, across, up))
}

/// The stiffener pairs' count over `span` (`2 * max(1, round(span / (2 * WEB_STIFF_PITCH)))`, Python's round half to
/// even), none for no span.
fn stiffener_count(span: f64) -> u32 {
    if span <= 0.0 {
        return 0;
    }
    let pairs = (span / (2.0 * WEB_STIFF_PITCH)).round_ties_even().max(1.0);
    // A whole count of a beam's length over the pitch: small and positive, so the cast is exact.
    #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
    let pairs = pairs as u32;
    2 * pairs
}

/// The beam's rows (`beam_parts`, with `seoul_production.FINISH`'s structural).
pub fn beam_parts(owner: ElementId, beam: &RigBar) -> Result<ElementRows, ProductionError> {
    let (a, b, w, h) = (beam.a, beam.b, beam.w, beam.h);
    let (yaw, pitch, length, along, across, up) = member_axes(a, b)?;
    let mid = Vec3::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, (a.z + b.z) / 2.0);
    let (fin, flags) = (palette(STRUCTURAL), steel_flags());
    let mut parts = Parts::new(owner, &beam.id, model::BEAMS)?;
    parts.member(a, b, w, h, &fin, &flags)?;
    for sgn in PAIR {
        let size = Vec3::new(length, w + 2.0 * FLANGE_OUT, FLANGE_T);
        parts.part(Shape::Box, add(mid, up, sgn * h / 2.0), size, yaw, pitch, &fin, &flags)?;
    }
    let span = length - 2.0 * WEB_STIFF_END_CLEAR;
    let count = stiffener_count(span);
    let web_h = h - FLANGE_T;
    for i in 0..count {
        let p = add(
            a,
            along,
            WEB_STIFF_END_CLEAR + (f64::from(i) + 0.5) * span / f64::from(count),
        );
        for sgn in PAIR {
            let q = add(p, across, sgn * (w / 2.0 + FLANGE_OUT / 2.0));
            let size = Vec3::new(WEB_STIFF_T, FLANGE_OUT, web_h);
            parts.part(Shape::Box, q, size, yaw, pitch, &fin, &flags)?;
        }
    }
    Ok(parts.finish())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_stiffener_count_is_even_and_rounds_half_to_even() {
        assert_eq!(stiffener_count(0.0), 0);
        assert_eq!(stiffener_count(1.0), 2);
        // span / 24 = 2.5 rounds to 2 pairs, 3.5 to 4.
        assert_eq!(stiffener_count(60.0), 4);
        assert_eq!(stiffener_count(84.0), 8);
    }
}
