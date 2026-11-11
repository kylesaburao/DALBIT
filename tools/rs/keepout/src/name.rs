//! The names a keep-out carries: its [`KeepOutClass`] (what it protects) and its [`Clearance`] (the named value it was
//! grown by). Both come from the generator's own constant table; this crate only checks their form. Each is checked
//! again when decoded, so a cached keep-out can't carry a bad name.

use std::fmt;

use serde::{Deserialize, Serialize};

use crate::error::{KeepOutError, Result};

/// The characters a class name may hold.
pub const CLASS_CHARS: &str = "abcdefghijklmnopqrstuvwxyz0123456789_-";
/// The characters a clearance's constant name may hold (a constant such as `FIXTURE_CLEAR`, or a dotted Kit path).
pub const CLEARANCE_NAME_CHARS: &str = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.";

/// True when `text` is non-empty and every character is in `allowed`.
fn well_formed(text: &str, allowed: &str) -> bool {
    !text.is_empty() && text.chars().all(|c| allowed.contains(c))
}

/// What a keep-out protects (for example `structure`, `headroom`, `fixture`): a non-empty name of [`CLASS_CHARS`],
/// named by the generator's constant table. Placement rules say which classes they must clear.
#[derive(Clone, PartialEq, Eq, PartialOrd, Ord, Hash, Debug, Serialize, Deserialize)]
#[serde(try_from = "String", into = "String")]
pub struct KeepOutClass(String);

impl KeepOutClass {
    /// Validates `name` as a class.
    pub fn new(name: impl Into<String>) -> Result<Self> {
        let name = name.into();
        if well_formed(&name, CLASS_CHARS) {
            Ok(Self(name))
        } else {
            Err(KeepOutError::BadClass { name })
        }
    }

    /// The name.
    #[must_use]
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

impl TryFrom<String> for KeepOutClass {
    type Error = KeepOutError;

    fn try_from(name: String) -> Result<Self> {
        Self::new(name)
    }
}

impl From<KeepOutClass> for String {
    fn from(class: KeepOutClass) -> Self {
        class.0
    }
}

impl fmt::Display for KeepOutClass {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

/// A clearance: the value a keep-out was grown by (studs) and the name of the constant that holds it, so a report can
/// say which named value held.
#[derive(Clone, PartialEq, Debug, Serialize, Deserialize)]
#[serde(try_from = "RawClearance", into = "RawClearance")]
pub struct Clearance {
    name: String,
    value: f64,
}

/// [`Clearance`]'s encoded form, checked by [`Clearance::new`] on decode.
#[derive(Serialize, Deserialize)]
struct RawClearance {
    name: String,
    value: f64,
}

impl Clearance {
    /// The clearance `value` held by the constant `name`. An error when the name isn't a non-empty name of
    /// [`CLEARANCE_NAME_CHARS`], or the value is negative or not finite.
    pub fn new(name: impl Into<String>, value: f64) -> Result<Self> {
        let name = name.into();
        if !well_formed(&name, CLEARANCE_NAME_CHARS) {
            return Err(KeepOutError::BadClearanceName { name });
        }
        if !(value.is_finite() && value >= 0.0) {
            return Err(KeepOutError::BadClearanceValue { name, value });
        }
        Ok(Self { name, value })
    }

    /// The constant's name.
    #[must_use]
    pub fn name(&self) -> &str {
        &self.name
    }

    /// The value, studs.
    #[must_use]
    pub fn value(&self) -> f64 {
        self.value
    }
}

impl TryFrom<RawClearance> for Clearance {
    type Error = KeepOutError;

    fn try_from(raw: RawClearance) -> Result<Self> {
        Self::new(raw.name, raw.value)
    }
}

impl From<Clearance> for RawClearance {
    fn from(c: Clearance) -> Self {
        Self {
            name: c.name,
            value: c.value,
        }
    }
}

impl fmt::Display for Clearance {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{} = {}", self.name, self.value)
    }
}
