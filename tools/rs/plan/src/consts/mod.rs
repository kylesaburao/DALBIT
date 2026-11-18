//! render_plan.py's module-level constants, one module per section of the Python file, each value under its Python
//! name with a `render_plan.py:LINE` comment.
//!
//! A literal is a `const`; a value Python computes is a [`std::sync::LazyLock`] static, computed on first use from the
//! constants it names (deref it: `*AXIS_X`). A Python lower-case module temporary (`club_e`, `_tm`) is ported under
//! its name upper-cased (`CLUB_E`, `_TM`), its comment naming the Python one; a name Python sets twice keeps both
//! values (the first under a descriptive name, [`layout::LOUNGE_Y_TWO_GROUPS`]). Functions run after the module has
//! loaded, so they see a name's last value.

pub mod ceiling;
pub mod core_kitchen;
pub mod dining;
pub mod door_plates;
pub mod eclipse;
pub mod extras;
pub mod furniture;
pub mod hwa_extras;
pub mod hwa_seating;
pub mod layout;
pub mod levels;
pub mod lower;
pub mod palette;
pub mod restrooms;
pub mod rig;
pub mod settled;
pub mod shapes;
pub mod umbra;
pub mod wraps;

/// Declares `pub static NAME: LazyLock<T>` items, each computed from its expression on first use.
macro_rules! lazy {
    ($($(#[$meta:meta])* $name:ident: $t:ty = $e:expr;)*) => {
        $(
            $(#[$meta])*
            pub static $name: std::sync::LazyLock<$t> = std::sync::LazyLock::new(|| $e);
        )*
    };
}
pub(crate) use lazy;

pub use self::ceiling::*;
pub use self::core_kitchen::*;
pub use self::dining::*;
pub use self::door_plates::*;
pub use self::eclipse::*;
pub use self::extras::*;
pub use self::furniture::*;
pub use self::hwa_extras::*;
pub use self::hwa_seating::*;
pub use self::layout::*;
pub use self::levels::*;
pub use self::lower::*;
pub use self::palette::*;
pub use self::restrooms::*;
pub use self::rig::*;
pub use self::settled::*;
pub use self::shapes::*;
pub use self::umbra::*;
pub use self::wraps::*;
