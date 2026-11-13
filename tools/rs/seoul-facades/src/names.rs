//! Every name the crate keys on, each in one table (`docs/ops/rules.md` "Code quality": no magic strings).
//!
//! - [`Mat`]: the study's material keys, as its `Tower` stores and its export writes them.
//! - [`StudyTower`]: the three towers the port builds by the study's export keys, with its names and build order, and
//!   the one mapping to `seoul_core`'s `TowerKey`, which names a tower everywhere else.
//! - [`Builder`], [`Helper`], [`StudyFn`]: where a piece comes from in the study (the node harness's attribution) and
//!   the study functions the port follows, with their lines.
//! - [`ElementId`], [`ElementPart`], [`ElementKind`] and [`ShowRole`]: `towers.<tower>.<kind>.<b>.<f>.<t>`,
//!   `towers.<tower>` for the tower's container and `towers.<tower>.show.<role>.<n>` for a show run, the tower by its
//!   `TowerKey`.
//! - [`check`], [`keep_out`], [`game_object`], [`question`]: the Towers check ids and keep-out classes (the plan's
//!   section 9), the game objects that replace study pieces (section 6) and the user's questions (section 13b).
//! - [`doors`]: the stadium door leaves' Model, tag and attributes (`SeoulNames.StadiumDoors`).
//! - [`DETAIL_B`], [`DetailOwner`], [`detail_b`]: GUST's `Detail` element `b` ranges, one owner each.

mod checks;
mod detail;
pub mod doors;
mod element;
mod mat;
mod source;
mod tower;

pub use checks::{check, game_object, keep_out, question};
pub use detail::{DETAIL_B, DetailOwner, detail_b, detail_range};
pub use element::{
    ATTR_ELEMENT_ID, ELEMENT_ROOT, ELEMENT_SEP, ElementId, ElementKind, ElementPart, SHOW_KIND, ShowRole,
};
pub use mat::Mat;
pub use source::{Builder, Helper, StudyFn};
pub use tower::{GENERIC_KEY, STUDY_BUILD_ORDER, StudyTower};

/// Declares a fieldless enum whose values each have one name, from one table: `as_str`, `from_key`, `parse`, `ALL`
/// and `Display` all read the same arms.
macro_rules! named_enum {
    (
        $(#[$meta:meta])*
        $vis:vis enum $name:ident {
            $( $(#[$vmeta:meta])* $variant:ident => $key:expr, )+
        }
    ) => {
        $(#[$meta])*
        #[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, serde::Serialize, serde::Deserialize)]
        $vis enum $name {
            $( $(#[$vmeta])* $variant, )+
        }

        impl $name {
            /// Every value, in the table's order.
            pub const ALL: &'static [Self] = &[$(Self::$variant,)+];

            /// The value's name.
            pub const fn as_str(self) -> &'static str {
                match self {
                    $( Self::$variant => $key, )+
                }
            }

            /// The value named `key`, if the table holds it.
            pub fn from_key(key: &str) -> Option<Self> {
                Self::ALL.iter().copied().find(|value| value.as_str() == key)
            }

            /// The value named `key`, or [`crate::FacadeError::UnknownKey`].
            pub fn parse(key: &str) -> crate::Result<Self> {
                Self::from_key(key).ok_or_else(|| crate::FacadeError::UnknownKey {
                    table: stringify!($name),
                    key: key.to_owned(),
                })
            }
        }

        impl std::fmt::Display for $name {
            fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
                f.write_str(self.as_str())
            }
        }
    };
}
pub(crate) use named_enum;
