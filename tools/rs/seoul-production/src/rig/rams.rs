//! A PA carrier's ram (package PR3, `seoul_production_rams.py`'s `carrier_ring`, `layout` and `span_at`), kept
//! operation for operation: its `PaRamSpan` is show data. The ring falls up to Kit's `Ripple.Travel` ([`TRAVEL_PATH`])
//! and each carrier slants about its still outer end; a ram beside it joins the speakers' mount at every height:
//! - a fixed bracket on the carrier's side at its still end, holding the sleeve's pin [`Ram::fixed`];
//! - a ring bracket on the band's outer face, above the LED strip and off the joint collars, holding the rod's pin
//!   [`Ram::pin`]: the first side of [`SIDES`] whose bracket stands [`RING_COLLAR_CLEAR`] off a collar along the face;
//! - a sleeve from the fixed pin and a rod from the ring pin on the line between them, the rod leaving [`ROD_STOP`] to
//!   the fixed pin at the pins' least distance over the travel, the sleeve [`ROD_OVERLAP`] of rod inside at their
//!   greatest.
//!
//! An error where the Python raises: no ring band holds the carrier's inner end, no side clears the collars, or the
//! sleeve can't stop short of the ring bracket. The parts are [`crate::frame::pa`]'s.

use geom::pymath::{degrees, hypot, radians};
use geom::{Vec2, Vec3};
use seoul_core::consts::production::RING_PHASE;
use seoul_core::facts::{RigBar, RigRing};
use seoul_core::frames::FULL_TURN;
use serde::{Deserialize, Serialize};

use crate::error::ProductionError;
use crate::frame::ring::collar_reach;

/// Kit's path of the most a ring falls (`KIT_TRAVEL` under `Kit.ShowVenues.hanmadang.Ripple`,
/// `seoul_production_rams.py:61`).
pub const TRAVEL_PATH: [&str; 4] = ["ShowVenues", "hanmadang", "Ripple", "Travel"];

// `seoul_production_rams.py`'s detail, studs.
/// The sleeve's diameter (`SLEEVE_D`, `:64`).
pub const SLEEVE_D: f64 = 0.4;
/// The rod's diameter (`ROD_D`, `:65`).
pub const ROD_D: f64 = 0.22;
/// The clear gap between the carrier's side and the sleeve and ring bracket (`SIDE_CLEAR`, `:66`).
pub const SIDE_CLEAR: f64 = 0.1;
/// The fixed pin's reach in from the carrier's still end (`FIXED_BACK`, `:67`).
pub const FIXED_BACK: f64 = 0.35;
/// And below its centre line (`FIXED_DROP`, `:68`).
pub const FIXED_DROP: f64 = 0.13;
/// The fixed bracket's size along the carrier (`FIXED_RUN`, `:69`).
pub const FIXED_RUN: f64 = 0.6;
/// And up (`FIXED_H`, `:70`).
pub const FIXED_H: f64 = 0.6;
/// Its reach past the sleeve's far side (`FIXED_PROUD`, `:71`).
pub const FIXED_PROUD: f64 = 0.06;
/// The ring bracket's reach out from the band's face (`RING_REACH`, `:72`).
pub const RING_REACH: f64 = 0.5;
/// Its width along the face (`RING_W`, `:73`: the sleeve's diameter).
pub const RING_W: f64 = SLEEVE_D;
/// Its height (`RING_H`, `:74`).
pub const RING_H: f64 = 0.5;
/// Its top's drop below the band's top (`RING_TOP_INSET`, `:75`).
pub const RING_TOP_INSET: f64 = 0.2;
/// The least gap along the face from the ring bracket to a joint collar (`RING_COLLAR_CLEAR`, `:76`).
pub const RING_COLLAR_CLEAR: f64 = 0.1;
/// The least run of rod left inside the sleeve (`ROD_OVERLAP`, `:77`).
pub const ROD_OVERLAP: f64 = 0.4;
/// The least the rod's inner end stands off the fixed pin (`ROD_STOP`, `:78`).
pub const ROD_STOP: f64 = 0.25;
/// The least gap from the sleeve's end to the ring bracket's bounding circle (`SLEEVE_END_CLEAR`, `:79`).
pub const SLEEVE_END_CLEAR: f64 = 0.1;
/// The carrier's sides, tried in this order (+1: counter-clockwise round the ring; `SIDES`, `:80`).
pub const SIDES: [f64; 2] = [1.0, -1.0];

/// One ram at rest (`Ram`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Ram {
    /// The carrier's id.
    pub carrier_id: String,
    /// The ring's id.
    pub ring_id: String,
    /// The pin in the fixed bracket, on the carrier's still end.
    pub fixed: Vec3,
    /// The ring pin in the ring bracket, at rest.
    pub pin: Vec3,
    /// The carrier's plan unit vector, inner end to outer.
    pub along: Vec2,
    /// The plan unit vector from the carrier to the ram.
    pub across: Vec2,
    /// The carrier's plan yaw, degrees.
    pub yaw: f64,
    /// The plan yaw of the band piece's outward normal, degrees.
    pub face_yaw: f64,
    /// The fixed bracket's centre.
    pub bracket_mid: Vec3,
    /// Its size across.
    pub bracket_w: f64,
    /// The sleeve's length.
    pub sleeve: f64,
    /// The rod's length.
    pub rod: f64,
    /// The pins' least distance over the ring's travel.
    pub least: f64,
    /// Their greatest.
    pub most: f64,
    /// Their distance at rest (`PaRamSpan`).
    pub rest: f64,
}

/// `carrier_ring`: the ring whose band holds the carrier's inner end `A`.
pub fn carrier_ring<'r>(carrier: &RigBar, rings: &'r [RigRing]) -> Result<&'r RigRing, ProductionError> {
    let a = carrier.a;
    rings
        .iter()
        .find(|r| {
            let d = hypot(a.x - r.centre.x, a.y - r.centre.y);
            r.inner_r <= d && d <= r.outer_r
        })
        .ok_or_else(|| ProductionError::Name(format!("no ring's band holds carrier {}'s inner end", carrier.id)))
}

/// Where a plan line meets a ring's outer faces (`_face_hit`).
struct FaceHit {
    /// The distance along the line.
    run: f64,
    /// The piece's outward normal's plan angle, degrees.
    angle: f64,
    /// The point's offset along the piece from its middle.
    offset: f64,
    /// The piece's half length.
    half: f64,
}

/// `_face_hit`: the first outer face (by piece) the plan line from `start` along `along` meets within its width.
fn face_hit(ring: &RigRing, start: Vec2, along: Vec2) -> Result<FaceHit, ProductionError> {
    let (c, n) = (ring.centre, ring.segments);
    let turn = std::f64::consts::PI / f64::from(n);
    let mid = (ring.inner_r + ring.outer_r) / 2.0;
    let apothem = mid * turn.cos() + (ring.outer_r - ring.inner_r) / 2.0;
    let half = mid * turn.sin();
    for k in 0..n {
        let angle = RING_PHASE + (f64::from(k) + 0.5) * FULL_TURN / f64::from(n);
        let t = radians(angle);
        let (nx, ny) = (t.cos(), t.sin());
        let facing = along.x * nx + along.y * ny;
        if facing <= 0.0 {
            continue;
        }
        let run = (apothem - (start.x - c.x) * nx - (start.y - c.y) * ny) / facing;
        let (x, y) = (start.x + run * along.x - c.x, start.y + run * along.y - c.y);
        let offset = -x * ny + y * nx;
        if offset.abs() <= apothem * turn.tan() {
            return Ok(FaceHit {
                run,
                angle,
                offset,
                half,
            });
        }
    }
    Err(ProductionError::Name(format!(
        "the line from {start:?} meets no face of ring {}",
        ring.id
    )))
}

/// The ram's offset from the carrier's centre line: the carrier's half width, the side gap, the sleeve's radius.
fn side_off(carrier: &RigBar) -> f64 {
    carrier.w / 2.0 + SIDE_CLEAR + SLEEVE_D / 2.0
}

/// `_place_side`: one side's ring pin, the face's yaw and the gap along the face to the nearer joint collar.
fn place_side(carrier: &RigBar, ring: &RigRing, along: Vec2, sign: f64) -> Result<(Vec3, f64, f64), ProductionError> {
    let a = carrier.a;
    let off = side_off(carrier);
    let start = Vec2::new(a.x - along.y * sign * off, a.y + along.x * sign * off);
    let hit = face_hit(ring, start, along)?;
    let t = radians(hit.angle);
    let reach = RING_REACH / 2.0 / (along.x * t.cos() + along.y * t.sin());
    let z = ring.z_max - RING_TOP_INSET - RING_H / 2.0;
    let pin = Vec3::new(
        start.x + (hit.run + reach) * along.x,
        start.y + (hit.run + reach) * along.y,
        z,
    );
    let gap = hit.half - hit.offset.abs() - RING_W / 2.0 - collar_reach(ring);
    Ok((pin, hit.angle, gap))
}

/// The pins' least and greatest distance over the travel, from their plan distance, the ring pin's rise at rest and
/// the travel: (least, most, rest).
fn pin_span(plan: f64, rise: f64, travel: f64) -> (f64, f64, f64) {
    let rest = hypot(plan, rise);
    let most = rest.max(hypot(plan, rise - travel));
    let least = if 0.0 <= rise && rise <= travel {
        plan
    } else {
        rest.min(hypot(plan, rise - travel))
    };
    (least, most, rest)
}

/// `layout`: the ram of `carrier` on `ring` at rest, for a ring falling up to `travel`.
pub fn layout(carrier: &RigBar, ring: &RigRing, travel: f64) -> Result<Ram, ProductionError> {
    let (a, b) = (carrier.a, carrier.b);
    let run = hypot(b.x - a.x, b.y - a.y);
    let along = Vec2::new((b.x - a.x) / run, (b.y - a.y) / run);
    let mut placed = None;
    for sign in SIDES {
        let (pin, face_yaw, gap) = place_side(carrier, ring, along, sign)?;
        if gap >= RING_COLLAR_CLEAR {
            placed = Some((sign, pin, face_yaw));
            break;
        }
    }
    let (sign, pin, face_yaw) = placed.ok_or_else(|| {
        ProductionError::Name(format!(
            "carrier {}'s ring bracket meets a collar on either side",
            carrier.id
        ))
    })?;
    let across = Vec2::new(-along.y * sign, along.x * sign);
    let off = side_off(carrier);
    let fixed = Vec3::new(
        b.x - along.x * FIXED_BACK + across.x * off,
        b.y - along.y * FIXED_BACK + across.y * off,
        b.z - FIXED_DROP,
    );
    let plan = hypot(pin.x - fixed.x, pin.y - fixed.y);
    let (least, most, rest) = pin_span(plan, pin.z - fixed.z, travel);
    let rod = least - ROD_STOP;
    let sleeve = most + ROD_OVERLAP - rod;
    let limit = least - hypot(RING_REACH, RING_H) / 2.0 - SLEEVE_END_CLEAR;
    if sleeve > limit {
        return Err(ProductionError::Name(format!(
            "carrier {}'s sleeve of {sleeve:.3} can't stop short of its ring bracket at {least:.3}",
            carrier.id
        )));
    }
    let inner = carrier.w / 2.0;
    let outer = off + SLEEVE_D / 2.0 + FIXED_PROUD;
    let mid = (inner + outer) / 2.0 - off;
    Ok(Ram {
        carrier_id: carrier.id.clone(),
        ring_id: ring.id.clone(),
        fixed,
        pin,
        along,
        across,
        yaw: degrees(along.y.atan2(along.x)),
        face_yaw,
        bracket_mid: Vec3::new(fixed.x + across.x * mid, fixed.y + across.y * mid, fixed.z),
        bracket_w: outer - inner,
        sleeve,
        rod,
        least,
        most,
        rest,
    })
}

/// `span_at(ram, 0)`: the unit vector from the fixed pin to the ring pin at rest.
#[must_use]
pub fn rest_unit(ram: &Ram) -> Vec3 {
    let d = Vec3::new(
        ram.pin.x - ram.fixed.x,
        ram.pin.y - ram.fixed.y,
        ram.pin.z - ram.fixed.z,
    );
    let length = (d.x * d.x + d.y * d.y + d.z * d.z).sqrt();
    Vec3::new(d.x / length, d.y / length, d.z / length)
}
