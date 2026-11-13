//! The hangers' rows (package PR3, `rows`' Hangers loop and `_saddles`, `seoul_production_rig.py:753-760`, `814-815`),
//! chunked under `Hangers`: every ring hanger one box part from its `A` to its `B`, then every saddle one wedge at its
//! row's centre, size and angles; all in the structural finish (answer 139: bronze hangers), each under its own Meta.

use seoul_core::ElementId;
use seoul_core::element::ElementRows;
use seoul_core::facts::Hanger;
use seoul_core::rows::Shape;

use crate::error::ProductionError;
use crate::frame::{Parts, STRUCTURAL, palette, steel_flags};
use crate::names::rows::model;

/// The hangers' parts, then their saddles'; an error for no hangers (the element would hold no Meta).
pub fn hanger_parts(owner: ElementId, hangers: &[Hanger]) -> Result<ElementRows, ProductionError> {
    let first = hangers
        .first()
        .ok_or_else(|| ProductionError::Name("no ring hangers".to_owned()))?;
    let (fin, flags) = (palette(STRUCTURAL), steel_flags());
    let mut parts = Parts::new(owner, &first.bar.id, model::HANGERS)?;
    for h in hangers {
        let b = &h.bar;
        parts.member_of(&b.id, None)?;
        parts.member(b.a, b.b, b.w, b.h, &fin, &flags)?;
    }
    for s in hangers.iter().filter_map(|h| h.saddle.as_ref()) {
        parts.member_of(&s.id, None)?;
        let angles = [s.angles.x, s.angles.y, s.angles.z];
        parts.turned(Shape::Wedge, s.c, s.size, angles, &fin, &flags)?;
    }
    Ok(parts.finish())
}
