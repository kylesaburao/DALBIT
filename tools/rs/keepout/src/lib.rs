//! Keep-outs for every plan generator (brief 62 item 3; `docs/ops/rules.md` "Construction architecture" points 1, 3
//! and 6): whatever must stay clear reserves its volume, clearance included, before anything that must clear it is
//! placed, and later pieces are cut or chosen against those volumes, so a clearance holds by construction. Pure, no
//! I/O; deterministic (every answer in key order, never hash order); errors are typed, never panics.
//!
//! - [`name`]: a keep-out's [`KeepOutClass`] (what it protects) and [`Clearance`] (the named value it was grown by),
//!   both named by the generator's own constant table.
//! - [`keepout`]: [`KeepOut`] (owner, class, inflated solid, clearance), [`Entry`] (a keep-out with its key: its owner
//!   and its index among the owner's keep-outs in the producer's list) and [`number`], which keys producers' lists.
//! - [`registry`]: [`Registry`], keep-outs indexed by `spatial::Grid3`, and [`KeepOutSource`], what placement and
//!   checks query (a registry, or a plain list of keep-outs or entries).
//! - [`tiles`]: keep-out tiles, how keep-outs reach fill nodes through the graph ([`TileGrid`], [`TileKey`],
//!   [`tile_node_id`], [`TileKeepOuts`], [`merge_tiles`]).
//! - [`place`]: placement against keep-outs ([`clear_linear`], [`clear_panel`], [`first_clear`]) and the one overlap
//!   predicate they and the checks share ([`clash`], [`clash_prepared`] on solids prepared once).
//! - [`check`]: [`violations`], the assertion checks run over a placed solid.
//!
//! Keep-outs are graph node outputs: [`KeepOut`], [`Entry`] and [`TileKeepOuts`] are serde values for
//! `graph::encode` and `graph::decode` (through geom's `serde` feature, which this crate turns on). Decoding checks the
//! owner id, the class and the clearance again; the solid is decoded as stored.
//!
//! **Keys.** An entry's key is `(owner, index)`, the index counting the owner's keep-outs before it in its producer's
//! list. An owner's keep-outs come from one producer list: two lists with one owner are an error, so a key names one
//! keep-out wherever it appears, and a list's position among the producers changes nothing.

pub mod check;
pub mod error;
pub mod keepout;
pub mod name;
pub mod place;
pub mod registry;
pub mod tiles;

pub use check::{Violation, violations};
pub use error::{KeepOutError, Result};
pub use keepout::{Entry, KeepOut, bounds_of, number};
pub use name::{CLASS_CHARS, CLEARANCE_NAME_CHARS, Clearance, KeepOutClass};
pub use place::{Cleared, clash, clash_prepared, clear_linear, clear_panel, first_clear};
pub use registry::{Hit, KeepOutSource, Registry};
pub use tiles::{
    MAX_TILE_INDEX, MAX_TILE_KEY, MAX_TILES_PER_BOX, TILE_KIND, TileGrid, TileKeepOuts, TileKey, merge_tiles,
    tile_node_id,
};
