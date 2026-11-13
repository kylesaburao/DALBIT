//! The glazing's finish (move plan F8): [`CLEAR_GLASS`], `Kit.SeoulTowers.Finish.TowerClearGlass`, a transparent
//! finish that is not a see-through material, since Roblox draws no transparent part behind Glass, so the building's
//! own glass would vanish seen through J's panes. Its look is the user's choice, candidate B of b7's design
//! (`docs/detail-notes/66/facade-detail.md` section 10; brief 66 answer 20), and its values live in Kit alone:
//! [`clear_glass_look`] reads them and refuses a see-through material.

use kit::{Key, Kit, Value};
use seoul_core::finishes::FinishKey;
use seoul_core::finishes::swatch::{SEE_THROUGH, TRANSPARENCY};

use crate::lower::finish::entry_finish;
use crate::{FacadeError, Result};

/// The glazing's `Kit.SeoulTowers.Finish` entry.
pub const CLEAR_GLASS: &str = "TowerClearGlass";
/// Why [`clear_glass_look`] fails when Kit's entry is not a clear finish's swatch.
pub const CLEAR_GLASS_UNREAD: &str =
    "Kit.SeoulTowers.Finish.TowerClearGlass is no swatch of a material, a colour, a Transparency and a Reflectance";
/// Why [`clear_glass_look`] refuses a look of a see-through material (F8).
pub const CLEAR_GLASS_SEE_THROUGH: &str = "TowerClearGlass is a see-through material, which F8 rules out";
/// A swatch's reflectance field.
const REFLECTANCE: &str = "Reflectance";
/// A swatch's material and colour items.
const MATERIAL_ITEM: i64 = 1;
const COLOUR_ITEM: i64 = 2;

/// A clear finish's look, as its `Kit.SeoulTowers.Finish` entry gives it.
#[derive(Clone, Debug, PartialEq)]
pub struct ClearGlassLook {
    /// The Enum.Material name.
    pub material: String,
    /// The colour, 0 to 255 a channel.
    pub colour: [u8; 3],
    /// The Transparency.
    pub transparency: f64,
    /// The Reflectance.
    pub reflectance: f64,
}

/// The glazing's finish key, `K:SeoulTowers.TowerClearGlass`.
#[must_use]
pub fn clear_glass() -> FinishKey {
    entry_finish(CLEAR_GLASS)
}

/// [`CLEAR_GLASS`]'s look in `kit`: its material, colour, Transparency and Reflectance, unless the entry is missing or
/// not such a swatch ([`CLEAR_GLASS_UNREAD`]) or its material is a see-through one ([`CLEAR_GLASS_SEE_THROUGH`]).
pub fn clear_glass_look(kit: &Kit) -> Result<ClearGlassLook> {
    let unread = || FacadeError::Junction(CLEAR_GLASS_UNREAD);
    let Ok(Value::Table(t)) = kit.value(&clear_glass().path()) else {
        return Err(unread());
    };
    let number = |field: &str| match t.field(field) {
        Some(Value::Number(n)) => Some(*n),
        _ => None,
    };
    let look = match (t.get(&Key::Index(MATERIAL_ITEM)), t.get(&Key::Index(COLOUR_ITEM))) {
        (Some(Value::Enum(material)), Some(Value::Color3(colour))) => ClearGlassLook {
            material: material.name.clone(),
            colour: colour.to_rgb8().ok_or_else(unread)?,
            transparency: number(TRANSPARENCY).ok_or_else(unread)?,
            reflectance: number(REFLECTANCE).ok_or_else(unread)?,
        },
        _ => return Err(unread()),
    };
    if SEE_THROUGH.contains(&look.material.as_str()) {
        return Err(FacadeError::Junction(CLEAR_GLASS_SEE_THROUGH));
    }
    Ok(look)
}
