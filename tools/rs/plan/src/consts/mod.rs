//! render_plan.py's module-level constants, one module per section of the Python file, each value under its Python
//! name with a `render_plan.py:LINE` comment.
//!
//! A literal is a `const`; a value Python computes is a [`std::sync::LazyLock`] static, computed on first use from the
//! constants it names (deref it: `*AXIS_X`). A Python lower-case module temporary (`club_e`, `_tm`) is ported under
//! its name upper-cased (`CLUB_E`, `_TM`), its comment naming the Python one; a name Python sets twice keeps both
//! values (the first under a descriptive name, [`layout::LOUNGE_Y_TWO_GROUPS`]). Functions run after the module has
//! loaded, so they see a name's last value.

pub mod core_kitchen;
pub mod furniture;
pub mod layout;
pub mod levels;
pub mod lower;
pub mod palette;
pub mod settled;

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
