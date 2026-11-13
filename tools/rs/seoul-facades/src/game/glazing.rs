//! The window detail on the towers' glass faces (brief 64 item 31.3, "Depth, not a grid"), one of the detail pass's
//! three packages. Its contract:
//!
//! - **Additive rows only, in its own elements:** every row is a new part in an element of [`KIND`]
//!   (`towers.<Tower>.glazing.<b>.<f>.<t>`), Atomic decor that never collides ([`FLAGS`]), at the `b`, `f` and `t` of
//!   the `rooms` or `detail` element it accompanies. It never adds a row to an element another package or the lowering
//!   makes, and never moves, resizes or removes a row.
//! - **Opaque:** Roblox draws no transparent part behind Glass, so no part here is glass.
//! - **Never the show:** it adds nothing to a show run's element (`towers.<Tower>.show.*`), and a part that would come
//!   near a lip ring or chamfer line the show plays is not made ([`sink`]).
//! - **Placed against what stands:** its parts are placed against [`DetailInputs::fixed`] (the lowered rows and the
//!   earlier game packages', which never move) by their layers (`game::layers`), in [`detail_rows`], and keep
//!   out of [`DetailInputs::stops`]: a part with its centre or a corner in a stop's reserved volume is not made.
//! - **From what is built:** each item reads the study's pieces as built ([`DetailInputs::t`], through [`pieces`]) and
//!   the room mapping ([`crate::study::rooms`]), so it follows every draw the study made and makes none of the study's
//!   sequence: its own draws come from [`seed`].
//!
//! The items (the detail plan's section 2), each in its own module, every part counted by [`Item`] in [`Counts`]:
//!
//! | Item | Module | What |
//! |---|---|---|
//! | W2 | [`blind`] | a blind in each lit cell's unlit strip, at the lit panel's front plane |
//! | W3 | [`silhouette`] | a partition or furniture silhouette in some rooms, between the glass and the lit panel |
//! | W4 | [`loggia`] | a balcony's balustrade infill, slab-edge fascia and, with no hanji, door frame |
//! | W5 | [`louvre`] | the stiles of a louvre face |
//! | W6 | [`sill`] | GUST: a sill under each range of blades at a tier's foot |
//! | W7 | [`closer`] | NEEDLE: a closer over the step at a course joint, where the fixed rows leave it open |
//! | W8 | [`transom`] | SKY GATE: transoms across its mullioned frames, on the tteulsal module |
//!
//! It adds no grid to GUST or NEEDLE, no floor lines and no mullions, and nothing where the study shows no rooms
//! (the collar's glass, NEEDLE's fin glass and sky stop).

pub mod blind;
pub mod closer;
pub mod loggia;
pub mod louvre;
pub mod pieces;
pub mod seed;
pub mod silhouette;
pub mod sill;
pub mod sink;
pub mod transom;
pub mod walk;

use super::park::DECOR;
use super::{DetailInputs, DetailKind, DetailPart, GameOut, RowFlags, detail_rows};
use crate::Result;
use crate::names::Builder;
pub use sink::{Counts, Item};

/// The package's kind: the element kind its rows go in.
pub const KIND: DetailKind = DetailKind::Glazing;
/// Its rows' flags: decor, no collision.
pub const FLAGS: RowFlags = DECOR;

/// The package's parts before their placing by layer, each with its item, and what was counted.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Glazed {
    /// The parts, in the items' order.
    pub parts: Vec<(Item, DetailPart)>,
    /// The counts.
    pub counts: Counts,
}

/// The study's drawing calls the package reads by site, each of which draws on its tower ([`super::drawn`]).
pub(crate) const CALLS: [(Builder, u32); 2] = [sill::BLADES, transom::MULLIONS];

/// The window detail on the towers' glass faces of the inputs' tower as game rows, by element.
pub fn glazing(inputs: &DetailInputs<'_>) -> Result<GameOut> {
    let parts = glazed(inputs)?.parts.into_iter().map(|(_, part)| part).collect();
    detail_rows(KIND, parts, inputs)
}

/// The package's parts before their placing by layer and their counts (module doc).
pub fn glazed(inputs: &DetailInputs<'_>) -> Result<Glazed> {
    let mut sink = sink::Sink::new(inputs);
    walk::rooms(&mut sink)?;
    loggia::loggias(&mut sink);
    louvre::stiles(&mut sink);
    sill::sills(&mut sink);
    closer::closers(&mut sink);
    transom::transoms(&mut sink);
    Ok(sink.done())
}
