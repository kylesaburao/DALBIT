//! A PA hang's steel rows (package PR3, `rows`' PA loops, `seoul_production_rig.py:818-820`, and `_write_ram`,
//! `seoul_production_rams.py:215-251`), chunked under `PaSteel`: its carrier (structural) and hanger (stainless), each
//! one box part under its own Meta, then its ram's four parts under the carrier's id with each part's component in the
//! role's place: the fixed bracket, the sleeve (round), the rod (round, stainless) and the ring bracket, the brackets
//! and sleeve in the technical finish. The sleeve and rod carry `PaRamSpan` (the pins' rest distance) and `PaRamRing`
//! (the ring's id), the ring bracket `PaRamRing`. The carrier's Parts index comes back with the rows: `production.pa.<n>`
//! reserves it.

use geom::Vec3;
use seoul_core::ElementId;
use seoul_core::element::ElementRows;
use seoul_core::facts::production::PaHang;
use seoul_core::rows::{AttrValue, Shape, attr_number};

use crate::error::ProductionError;
use crate::frame::{Parts, STEEL_LIGHT, STRUCTURAL, TECHNICAL, palette, steel_flags};
use crate::names::rows::{attr, component, model};
use crate::rig::rams::{FIXED_H, FIXED_RUN, RING_H, RING_REACH, RING_W, ROD_D, Ram, SLEEVE_D, rest_unit};

/// The ram's four parts (`_write_ram`) and their attributes (`rows`).
fn ram_parts(parts: &mut Parts, ram: &Ram) -> Result<(), ProductionError> {
    let (body, polished, flags) = (palette(TECHNICAL), palette(STEEL_LIGHT), steel_flags());
    let u = rest_unit(ram);
    let span = attr_number(ram.rest)?;
    let ring = AttrValue::Str(ram.ring_id.clone());
    parts.member_of(&ram.carrier_id, Some(component::RAM_FIXED_BRACKET))?;
    let size = Vec3::new(FIXED_RUN, ram.bracket_w, FIXED_H);
    parts.part(Shape::Box, ram.bracket_mid, size, ram.yaw, 0.0, &body, &flags)?;
    parts.member_of(&ram.carrier_id, Some(component::RAM_SLEEVE))?;
    let end = ram.fixed + u * ram.sleeve;
    let sleeve = parts.shaped_member(Shape::Cyl, ram.fixed, end, SLEEVE_D, SLEEVE_D, &body, &flags)?;
    parts.member_of(&ram.carrier_id, Some(component::RAM_ROD))?;
    let start = ram.pin + u * -ram.rod;
    let rod = parts.shaped_member(Shape::Cyl, start, ram.pin, ROD_D, ROD_D, &polished, &flags)?;
    parts.member_of(&ram.carrier_id, Some(component::RAM_RING_BRACKET))?;
    let size = Vec3::new(RING_REACH, RING_W, RING_H);
    let bracket = parts.part(Shape::Box, ram.pin, size, ram.face_yaw, 0.0, &body, &flags)?;
    for part in [sleeve, rod] {
        parts.attr(part, attr::PA_RAM_SPAN, span.clone())?;
        parts.attr(part, attr::PA_RAM_RING, ring.clone())?;
    }
    parts.attr(bracket, attr::PA_RAM_RING, ring)?;
    Ok(())
}

/// The hang's rows: its carrier, its hanger and its ram's parts; and the carrier's Parts index.
pub fn pa_parts(owner: ElementId, hang: &PaHang, ram: &Ram) -> Result<(ElementRows, u32), ProductionError> {
    let flags = steel_flags();
    let (c, h) = (&hang.carrier, &hang.hanger);
    let mut parts = Parts::new(owner, &c.id, model::PA_STEEL)?;
    let carrier = parts.member(c.a, c.b, c.w, c.h, &palette(STRUCTURAL), &flags)?;
    parts.member_of(&h.id, None)?;
    parts.member(h.a, h.b, h.w, h.h, &palette(STEEL_LIGHT), &flags)?;
    ram_parts(&mut parts, ram)?;
    Ok((parts.finish(), carrier))
}
