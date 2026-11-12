//! The garden detail on the towers' parks and terraces (brief 64 item 31.3), one of the detail pass's three packages.
//! Its contract:
//!
//! - **Additive rows only, in its own elements:** every row is a new part in an element of [`KIND`]
//!   (`towers.<Tower>.garden_fit.<b>.<f>.<t>`), Atomic decor that never collides ([`FLAGS`]). It never adds a row
//!   to an element another package or the lowering makes, and never moves, resizes or removes a row.
//! - **Never the show:** it adds nothing to a show run's element (`towers.<Tower>.show.*`) and lays nothing on the lip
//!   rings and chamfer lines the show plays.
//! - **Set back against what stands:** its parts are placed against [`DetailInputs::fixed`] (the lowered rows and the
//!   earlier game packages', which never move) by `lower::set_back::set_back_against`, in [`detail_rows`], and keep
//!   out of [`DetailInputs::stops`].
//! - **Inset strips** come from [`super::strips`], the one owner of that detail.
//!
//! It makes no part yet.

use super::park::DECOR;
use super::{DetailInputs, DetailKind, DetailPart, GameOut, RowFlags, detail_rows};
use crate::Result;

/// The package's kind: the element kind its rows go in.
pub const KIND: DetailKind = DetailKind::GardenFit;
/// Its rows' flags: decor, no collision.
pub const FLAGS: RowFlags = DECOR;

/// The garden detail on the towers' parks and terraces of the inputs' tower as game rows, by element.
pub fn garden_fit(inputs: &DetailInputs<'_>) -> Result<GameOut> {
    detail_rows(KIND, parts(inputs), inputs)
}

/// The package's parts before their set-back. It makes none yet.
fn parts(_inputs: &DetailInputs<'_>) -> Vec<DetailPart> {
    Vec::new()
}
