//! The cross members' rows (package PR3, `rows`' CrossMembers loop, `seoul_production_rig.py:817`): each trimmed
//! member one box part from its `A` to its `B` in the structural finish, under its own Meta, chunked under
//! `CrossMembers`.

use seoul_core::ElementId;
use seoul_core::element::ElementRows;
use seoul_core::facts::RigBar;

use crate::error::ProductionError;
use crate::frame::{Parts, STRUCTURAL, palette, steel_flags};
use crate::names::rows::model;

/// Every member's part, in order; an error for no members (the element would hold no Meta).
pub fn cross_parts(owner: ElementId, members: &[RigBar]) -> Result<ElementRows, ProductionError> {
    let (first, rest) = members
        .split_first()
        .ok_or_else(|| ProductionError::Name("no cross members".to_owned()))?;
    let (fin, flags) = (palette(STRUCTURAL), steel_flags());
    let mut parts = Parts::new(owner, &first.id, model::CROSS_MEMBERS)?;
    parts.member(first.a, first.b, first.w, first.h, &fin, &flags)?;
    for m in rest {
        parts.member_of(&m.id, None)?;
        parts.member(m.a, m.b, m.w, m.h, &fin, &flags)?;
    }
    Ok(parts.finish())
}
