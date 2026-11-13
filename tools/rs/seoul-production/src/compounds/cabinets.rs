//! The cabinets (`_cabinet`, `seoul_production_compounds.py:699-730`): each enclosure's body, its base, the door
//! seams and handles on the face toward the compound's centre, side vents, and a drip cap but on the haze cabinet (its
//! top stays clear for the nozzle, a fixture).

use geom::Vec3;
use seoul_core::facts::production::Cabinet;
use seoul_core::rows::{Ref, Shape};

use crate::compounds::detail::{
    CAB_BASE, CAB_HANDLE, CAB_HANDLE_OFF, CAB_HEADER_AT, CAB_ROOF, CAB_SEAM, CAB_VENT, CAB_VENT_SHARE, CAB_VENT_SLATS,
    CABINET_HAZE, Mat, part,
};
use crate::compounds::plan::{bottom, frame};
use crate::compounds::table::CompoundParts;
use crate::compounds::writer::{Local, Look, Writer};
use crate::error::Result;

/// The pair of sides a door's handles and the vents take.
const SIDES: [f64; 2] = [-1.0, 1.0];

/// One cabinet.
fn cabinet(w: &mut Writer, c: &CompoundParts, cab: &Cabinet, model: &Ref) -> Result<()> {
    let (b, f) = (&cab.row, frame(&cab.row));
    let (hu, hv) = (b.s.x / 2.0, b.s.y / 2.0);
    let (low, height) = (bottom(b), b.s.z);
    let id = b.id.as_str();
    w.part(Look::of(id, Mat::Technical), model, Shape::Box, b.c, b.s, [b.yaw, 0.0])?;
    let [base_h, reveal] = CAB_BASE;
    let base = Vec3::new(b.s.x + 2.0 * reveal, b.s.y + 2.0 * reveal, base_h);
    let at = Local::at(f, 0.0, 0.0, low + base_h / 2.0);
    w.local(
        Look::detail(id, part::BASE, Mat::Structural, false),
        model,
        Shape::Box,
        at,
        base,
    )?;
    let front = if f.to_local((c.centre.x, c.centre.y)).1 > 0.0 {
        1.0
    } else {
        -1.0
    };
    let [seam_w, seam_proud] = CAB_SEAM;
    let face_v = front * (hv + seam_proud / 2.0);
    let (door_lo, door_hi) = (low + base_h, low + height * CAB_HEADER_AT);
    let seam = Look::detail(id, part::SEAM, Mat::Structural, true);
    let at = Local::at(f, 0.0, face_v, (door_lo + door_hi) / 2.0);
    w.local(
        seam,
        model,
        Shape::Box,
        at,
        Vec3::new(seam_w, seam_proud, door_hi - door_lo),
    )?;
    let at = Local::at(f, 0.0, face_v, door_hi);
    w.local(seam, model, Shape::Box, at, Vec3::new(b.s.x, seam_proud, seam_w))?;
    let [handle_w, handle_proud, handle_h] = CAB_HANDLE;
    let [slat_h, pitch, drop] = CAB_VENT;
    for side in SIDES {
        let at = Local::at(
            f,
            side * CAB_HANDLE_OFF,
            front * (hv + handle_proud / 2.0),
            (door_lo + door_hi) / 2.0,
        );
        let handle = Look::detail(id, part::HANDLE, Mat::Steel, true);
        w.local(
            handle,
            model,
            Shape::Box,
            at,
            Vec3::new(handle_w, handle_proud, handle_h),
        )?;
        for k in 0..CAB_VENT_SLATS {
            let z = low + height - drop - f64::from(k) * pitch;
            let at = Local::at(f, side * (hu + seam_proud / 2.0), 0.0, z);
            let vent = Look::detail(id, part::VENT, Mat::Structural, true);
            w.local(
                vent,
                model,
                Shape::Box,
                at,
                Vec3::new(seam_proud, b.s.y * CAB_VENT_SHARE, slat_h),
            )?;
        }
    }
    if cab.kind.name() != CABINET_HAZE {
        let [over, t] = CAB_ROOF;
        let at = Local::at(f, 0.0, 0.0, low + height + t / 2.0);
        let roof = Vec3::new(b.s.x + 2.0 * over, b.s.y + 2.0 * over, t);
        w.local(
            Look::detail(id, part::ROOF, Mat::Structural, true),
            model,
            Shape::Box,
            at,
            roof,
        )?;
    }
    Ok(())
}

/// `_cabinets`: every cabinet, in the row's order.
pub fn cabinets(w: &mut Writer, c: &CompoundParts, model: &Ref) -> Result<()> {
    for cab in &c.cabinets {
        cabinet(w, c, cab, model)?;
    }
    Ok(())
}
