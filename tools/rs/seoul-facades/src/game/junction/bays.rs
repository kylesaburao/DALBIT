//! The junction's bays: the panes in each bay of J's faces and their frame (sub-mullions, the three transoms, beads and
//! corner closers) (b7's design, `docs/detail-notes/66/facade-detail.md` section 3), each its table row
//! ([`super::table_parts`]) in its face's bay element (`junction.bay.<face>`).
//!
//! **The hall's sub-mullions** ([`hall_subs`]): with the hall on (`JunctionInputs::hall`), the sub-mullions at its
//! balcony openings (gust-hall's `fsub`, which stand where the openings cut b7's) join their face's bay element here, so
//! the element keeps one writer. Their rows live in the hall's table (`game::hall::table`, read through its loader),
//! which the user accepted with them, so the junction's table stays b7's artifact verbatim; each takes its hall class's
//! finish, layer and flags, is asserted clear of the hall's keep-outs as the hall's facade rows read them, and follows
//! every row of the junction's table in its element.

use super::keys::ClassId;
use super::{Ctx, JunctionPart, Package, table_parts};
use crate::game::hall::keep::{Reader, clear};
use crate::game::hall::keys::{ClassId as HallClass, HallKey};
use crate::game::hall::status::Package as HallPackage;
use crate::game::hall::{frame as hall_frame, table as hall_table};
use crate::{FacadeError, Result};

/// Why [`hall_subs`] fails on a sub-mullion keyed outside the facade's elements.
pub const SUB_OFF_FACADE: &str = "a hall sub-mullion's key is not a facade element's";

/// The package's parts before their set-back: its classes' built rows, in the table's order, then, with the hall on,
/// the hall's sub-mullions.
pub fn parts(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    let mut out = table_parts(ctx, Package::Bays)?;
    if ctx.inputs.hall.is_on() {
        out.extend(hall_subs(ctx)?);
    }
    Ok(out)
}

/// The hall's sub-mullions (module doc), in the hall's table's order, each numbered past the junction's table's rows.
pub fn hall_subs(ctx: &Ctx<'_>) -> Result<Vec<JunctionPart>> {
    let hall = hall_table::table()?;
    let class = hall.class(HallClass::FacadeSub)?;
    let first = super::table::table()?.pieces.len();
    hall.pieces
        .iter()
        .filter(|p| p.class == HallClass::FacadeSub)
        .enumerate()
        .map(|(k, p)| {
            let HallKey::Facade(key) = p.key else {
                return Err(FacadeError::Junction(SUB_OFF_FACADE));
            };
            let local = hall_frame::piece_local(p);
            clear(
                &local,
                Reader::Class(HallPackage::Facade),
                &hall.keep,
                ctx.inputs.coplanar.tol,
            )?;
            Ok(JunctionPart {
                element: ctx.element(key)?,
                solid: hall_frame::solid(ctx.inputs.place, p),
                finish: class.finish.clone(),
                tag: ctx.glow.tag(),
                layer: class.layer,
                flags: class.flags,
                name: None,
                class: ClassId::Sub,
                row: first + k,
            })
        })
        .collect()
}
