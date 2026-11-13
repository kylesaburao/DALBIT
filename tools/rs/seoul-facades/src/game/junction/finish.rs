//! The glazing's finish (move plan F8): [`CLEAR_GLASS`], a transparent finish that is not a see-through material, since
//! Roblox draws no transparent part behind Glass, so the building's own glass would vanish seen through J's panes. It
//! is the one new `Kit.SeoulTowers.Finish` entry b7's design proposes; Kit holds none until the user chooses its look
//! in a test place (answer 3), so [`clear_glass_look`] gives its values only to a test with the switch on.

use seoul_core::finishes::swatch::SEE_THROUGH;

use super::Switch;
use crate::{FacadeError, Result};

/// The glazing's finish key.
pub const CLEAR_GLASS: &str = "K:SeoulTowers.TowerClearGlass";
/// Why [`clear_glass_look`] gives no values: Kit has no entry until the user chooses the look.
pub const CLEAR_GLASS_AWAITS: &str = "TowerClearGlass awaits the user's look";
/// Why [`clear_glass_look`] refuses a look of a see-through material (F8).
pub const CLEAR_GLASS_SEE_THROUGH: &str = "TowerClearGlass is a see-through material, which F8 rules out";

/// A clear finish's look, as a `Kit.SeoulTowers.Finish` entry gives it.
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

/// [`CLEAR_GLASS`]'s look: with `switch` on, the `fixture` a test gives, unless its material is a see-through one
/// ([`CLEAR_GLASS_SEE_THROUGH`]); otherwise [`CLEAR_GLASS_AWAITS`], until the user's look is Kit's entry.
pub fn clear_glass_look(switch: Switch, fixture: Option<&ClearGlassLook>) -> Result<ClearGlassLook> {
    match fixture {
        Some(look) if switch.is_on() => {
            if SEE_THROUGH.contains(&look.material.as_str()) {
                return Err(FacadeError::Junction(CLEAR_GLASS_SEE_THROUGH));
            }
            Ok(look.clone())
        }
        _ => Err(FacadeError::Junction(CLEAR_GLASS_AWAITS)),
    }
}
