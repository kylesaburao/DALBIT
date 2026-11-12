//! The deck (layer 3, package P16; `seoul_roof_deck*.py`): the pale oak boards on the lattice's tops, under the skin.
//!
//! - [`consts`]: its Python constants, Kit.Detail rules and a board's sizes.
//! - [`cover`] and [`bays`]: per lobe its cover outline (through [`crate::tower_offset`]) and its runs' bays (node
//!   `roof.deck_cover.l<k>`).
//! - [`board`] and [`window`]: one board's coordinates, region and window; [`pieces`]: its boxes and wedges.
//! - [`fit`]: a run's boards fitted to S as chords; [`joints`]: the joints gate's rules along a run.
//! - [`lift`] and [`lay`]: the boards lifted once off what they meet and capped under the skin, then laid.
//! - [`run`]: a bay's run, its rows and facts (node `roof.deck_run.l<k>.p<pass>.b<bay:03>`).

pub mod bays;
pub mod board;
pub mod consts;
pub mod cover;
pub mod fit;
pub mod joints;
pub mod lay;
pub mod lift;
pub mod pieces;
pub mod run;
pub mod window;
