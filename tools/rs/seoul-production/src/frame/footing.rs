//! A portal footing's rows (package PR2, `seoul_production_rig.rows`' Footings loop): the archive box, plain concrete,
//! below the street, chunked under `Footings`.

use seoul_core::ElementId;
use seoul_core::element::ElementRows;
use seoul_core::facts::RigBox;
use seoul_core::rows::Shape;

use crate::error::ProductionError;
use crate::frame::{CONCRETE, Parts, palette, steel_flags};
use crate::names::rows::model;

/// The footing's one part.
pub fn footing_parts(owner: ElementId, footing: &RigBox) -> Result<ElementRows, ProductionError> {
    let mut parts = Parts::new(owner, &footing.id, model::FOOTINGS)?;
    let (finish, flags) = (palette(CONCRETE), steel_flags());
    parts.part(Shape::Box, footing.c, footing.s, footing.yaw, 0.0, &finish, &flags)?;
    Ok(parts.finish())
}
