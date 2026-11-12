//! A skin element's rows (`seoul_roof_skin.build` for one element) and its keep-outs: each part a Parts row with its
//! Meta row (its strip's sourceId, the Roof's group, its kind's component, its model's name), a new `Skin<NN>` model
//! every `CHUNK` parts counted within the element; plates, ends and caps structural in `P:<SKIN>` (Stainless), raised
//! tiles decor in the same, a crest seam's strip decor in `K:SeoulTowers.TowerAccentMetal<T>`. Each plate (not a
//! raised tile or a seam's strip) reserves `skin-inner`: its solid grown by COPLANAR_SET, the deck's tops stopping
//! under it.

use geom::Frame;
use graph::NodeId;
use keepout::{Clearance, KeepOut};
use seoul_core::assemble::ledger::CHUNK;
use seoul_core::consts::RoofDims;
use seoul_core::consts::towers::TOWERS_TABLE;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishKey, FinishSet};
use seoul_core::rows::names::{FINISH_KIT, FINISH_KIT_SEP, FINISH_PALETTE, FLAG_DECOR, FLAG_STRUCTURAL};
use seoul_core::rows::{ElementWriter, PartSpec, Ref, Shape as RowShape, Stream};
use seoul_core::{ElementId, ElementRows, SeoulError};

use crate::error::RoofError;
use crate::names::keepout::{SKIN_INNER, class, row};
use crate::names::rows::{GROUP, chunk_model, model};
use crate::skin::part::{PartKind, Shape, SkinPart};

/// The accent metal finish entry's stem (`Kit.SeoulTowers.Finish.TowerAccentMetal<T>`).
pub const ACCENT_STEM: &str = "TowerAccentMetal";

/// The skin's finish, `P:<SKIN>`.
#[must_use]
pub fn skin_finish() -> String {
    format!("{FINISH_PALETTE}{}", RoofDims::SKIN)
}

/// A tower's accent metal finish, `K:SeoulTowers.TowerAccentMetal<T>`.
#[must_use]
pub fn accent_finish(t: TowerKey) -> String {
    format!("{FINISH_KIT}{TOWERS_TABLE}{FINISH_KIT_SEP}{ACCENT_STEM}{}", t.key())
}

/// The finish keys a skin element may write: the skin's and every tower's accent metal.
pub fn finish_keys(towers: &[TowerKey]) -> Result<Vec<FinishKey>, RoofError> {
    let mut out = vec![FinishKey::parse(&skin_finish()).map_err(SeoulError::from)?];
    for &t in towers {
        out.push(FinishKey::parse(&accent_finish(t)).map_err(SeoulError::from)?);
    }
    Ok(out)
}

/// A part's finish and flags.
fn look(kind: PartKind) -> (String, char) {
    let finish = match kind {
        PartKind::CrestSeam(t) => accent_finish(t),
        _ => skin_finish(),
    };
    (finish, if kind.structural() { FLAG_STRUCTURAL } else { FLAG_DECOR })
}

/// A part's row shape.
const fn row_shape(s: Shape) -> RowShape {
    match s {
        Shape::Box => RowShape::Box,
        Shape::Wedge => RowShape::Wedge,
        Shape::Cylinder => RowShape::Cyl,
    }
}

/// One skin element's rows from its parts, in build order.
pub fn rows(id: &NodeId, declared: FinishSet, parts: &[SkinPart]) -> Result<ElementRows, RoofError> {
    let mut w = ElementWriter::with_finishes(ElementId::new(id.as_str())?, declared);
    let (mut model_ref, mut name, mut in_model, mut models) = (Ref::None, String::new(), CHUNK, 0u32);
    for p in parts {
        if in_model >= CHUNK {
            models += 1;
            name = chunk_model(model::SKIN, models);
            model_ref = w.model(&name, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
            in_model = 0;
        }
        in_model += 1;
        let meta = w.meta(&p.tag.strip.source_id(), GROUP, p.kind.component(), &name)?;
        let a = Frame::from_axes(p.centre, p.x_axis, p.y_axis)?.row_angles();
        let (finish, flag) = look(p.kind);
        let flags = flag.to_string();
        w.part(&PartSpec {
            shape: row_shape(p.shape),
            centre: p.centre,
            size: p.size,
            angles: [a.yaw, a.pitch, a.roll],
            finish: &finish,
            meta,
            flags: &flags,
            model: model_ref.clone(),
        })?;
    }
    Ok(w.finish())
}

/// Whether a part is a plate the deck stops under (module doc).
const fn is_plate(kind: PartKind) -> bool {
    !matches!(kind, PartKind::Raised | PartKind::CrestSeam(_))
}

/// Each plate's `skin-inner` keep-out (module doc), owned by `owner`.
pub fn keep_outs(owner: &NodeId, parts: &[SkinPart], coplanar_set: f64) -> Result<Vec<KeepOut>, RoofError> {
    let c = class(SKIN_INNER)?;
    let name = row(SKIN_INNER)
        .ok_or(RoofError::Fact("skin-inner has no keep-out row"))?
        .clearance;
    let clear = Clearance::new(name, coplanar_set)?;
    parts
        .iter()
        .filter(|p| is_plate(p.kind))
        .map(|p| Ok(KeepOut::inflated(owner.clone(), c.clone(), &p.solid()?, clear.clone())?))
        .collect()
}
