//! [`Swatch`]: what a finish key gives a part, `seoul_rows_finish.Finishes.swatch`'s `(material, transparency)`, and
//! [`Swatch::opaque`], its `opaque`.

use kit::{Key, Value};
use serde::{Deserialize, Serialize};

use crate::finishes::error::FinishError;

/// A swatch's transparency field (`seoul_rows_finish.py` `TRANSPARENCY`, line 41).
pub const TRANSPARENCY: &str = "Transparency";
/// Enum.Material names that show what lies behind (`seoul_rows_finish.py` `SEE_THROUGH`, line 46).
pub const SEE_THROUGH: [&str; 2] = ["Glass", "ForceField"];
/// Enum.Material names that light themselves (`seoul_rows_finish.py` `SELF_LIT`, line 47).
pub const SELF_LIT: [&str; 1] = ["Neon"];
/// The enum a swatch's first item is from.
const MATERIAL_ENUM: &str = "Material";
/// A swatch's material item, the first.
const MATERIAL_INDEX: i64 = 1;
/// The transparency of a swatch without the field.
const CLEAR_NONE: f64 = 0.0;

/// A finish key's material (an Enum.Material name) and transparency.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Swatch {
    /// The Enum.Material name.
    pub material: String,
    /// The transparency (0 when the swatch has no Transparency field).
    pub transparency: f64,
}

impl Swatch {
    /// The swatch of a Kit value for `key`: a table whose first item is an Enum.Material item (its Transparency
    /// field a number when present), or a bare Enum.Material item (a `Kit.Palette.<entry>[1]` reference, transparency
    /// 0).
    pub fn of_value(key: &str, value: &Value) -> Result<Self, FinishError> {
        let not = |reason: String| FinishError::NotASwatch {
            key: key.to_owned(),
            reason,
        };
        let (item, transparency) = match value {
            Value::Table(t) => {
                let item = t
                    .get(&Key::Index(MATERIAL_INDEX))
                    .ok_or_else(|| not("a table without a first item".to_owned()))?;
                let transparency = match t.field(TRANSPARENCY) {
                    None => CLEAR_NONE,
                    Some(Value::Number(n)) => *n,
                    Some(other) => return Err(not(format!("its {TRANSPARENCY} is a {}", other.type_name()))),
                };
                (item, transparency)
            }
            other => (other, CLEAR_NONE),
        };
        match item {
            Value::Enum(e) if e.enum_type == MATERIAL_ENUM => Ok(Self {
                material: e.name.clone(),
                transparency,
            }),
            other => Err(not(format!("its material is a {}", other.type_name()))),
        }
    }

    /// Whether a part of it hides what lies inside it: no transparency, and a material neither see-through nor
    /// self-lit (`Finishes.opaque`).
    #[must_use]
    pub fn opaque(&self) -> bool {
        self.transparency == CLEAR_NONE
            && !SEE_THROUGH.contains(&self.material.as_str())
            && !SELF_LIT.contains(&self.material.as_str())
    }
}
