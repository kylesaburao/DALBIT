//! The physical trims on the towers' envelopes (brief 64 item 31.3), one of the detail pass's three packages.
//! Its contract:
//!
//! - **Additive rows only, in its own elements:** every row is a new part in an element of [`KIND`]
//!   (`towers.<Tower>.trim.<b>.<f>.<t>`), Atomic decor that never collides ([`FLAGS`]). It never adds a row
//!   to an element another package or the lowering makes, and never moves, resizes or removes a row.
//! - **Never the show:** it adds nothing to a show run's element (`towers.<Tower>.show.*`) and lays nothing on the lip
//!   rings and chamfer lines the show plays.
//! - **Placed by layer against what stands:** its parts are placed once against [`DetailInputs::fixed`] (the lowered
//!   rows, the earlier game packages' and the glazing's and garden detail's, which never move) by each part's layer
//!   (`game::layers`), in [`detail_rows`], and keep out of [`DetailInputs::stops`].
//! - **Inset strips** come from [`super::strips`], the one owner of that detail.
//!
//! Its items (the plan's section 4, T6 to T10; nothing below the collar's top), each in its own module and its own
//! elements, `b` the item's number ([`names::Item`]), `f` the eave's edge, the mass or the terrace it is on:
//!
//! - [`rafters`]: rafter ends under GUST's junction roof eave;
//! - [`rolls`]: tile ridge rolls on the giwa top of GUST's band under the junction and SKY GATE's under the park;
//! - [`bands`]: joint bands on SKY GATE's corner masses and leg ends;
//! - [`ribs`]: cross ribs under SKY GATE's terrace soffits;
//! - [`lintel`]: the edge trim round SKY GATE's lintel's underside.
//!
//! Every part takes the finish of the row it sits on, read from that row, except the joint bands
//! (`Kit.SeoulTowers.TowerJoint`), and the tag of that row's piece. [`eave`], [`lane`], [`rows`] and [`solids`] are
//! what the items share.

pub mod bands;
pub mod eave;
pub mod lane;
pub mod lintel;
pub mod names;
pub mod rafters;
pub mod ribs;
pub mod rolls;
pub mod rows;
pub mod solids;

use super::park::DECOR;
use super::{DetailInputs, DetailKind, DetailPart, GameOut, RowFlags, detail_rows};
use crate::Result;

/// The package's kind: the element kind its rows go in.
pub const KIND: DetailKind = DetailKind::Trim;
/// Its rows' flags: decor, no collision.
pub const FLAGS: RowFlags = DECOR;

/// The physical trims on the towers' envelopes of the inputs' tower as game rows, by element.
pub fn trim(inputs: &DetailInputs<'_>) -> Result<GameOut> {
    detail_rows(KIND, parts(inputs)?, inputs)
}

/// The package's parts before their placing by layer, item by item.
pub fn parts(inputs: &DetailInputs<'_>) -> Result<Vec<DetailPart>> {
    let mut out = rafters::rafters(inputs);
    out.extend(rolls::rolls(inputs));
    out.extend(bands::bands(inputs)?);
    out.extend(ribs::ribs(inputs));
    out.extend(lintel::lintel(inputs));
    Ok(out)
}

/// The least and greatest of `values`.
fn span(values: impl Iterator<Item = f64>) -> [f64; 2] {
    values.fold([f64::INFINITY, f64::NEG_INFINITY], |[lo, hi], v| [lo.min(v), hi.max(v)])
}
