//! Ports the study's shared facade pieces (html lines 369 to 748), each drawing inside its own helper scope
//! ([`crate::study::Tower::within`]) so its pieces carry the outermost helper as the node harness attributes them:
//!
//! - [`profiles`]: `eaveProf`, `lipProf`, `railProf` (lines 370 to 378) and `band` (379).
//! - [`bars`]: `bracket` (384), `hbar`, `vbar`, `vline` (390 to 392), `frameBars` (393), `diagBars` (397), `gridBars`
//!   (408) and `ajaCell` (414).
//! - [`recess`]: `louvres` (423), `loggia` (426) and `glassSlices` (436).
//! - [`collar`](mod@collar): `collarGlass` (448), `collar` (472) and `seal` (733); [`stop`]: `collarStop` (502).
//! - [`terrace`]: `plantTerrace` (738).
//! - [`seat`]: `collarSeat` (539), the junction seat, passage and doors each builder draws last.

pub mod bars;
pub mod collar;
pub mod profiles;
pub mod recess;
pub mod seat;
pub mod stop;
pub mod terrace;

pub use bars::{aja_cell, bracket, diag_bars, frame_bars, grid_bars, hbar, vbar, vline};
pub use collar::{collar, collar_glass, seal};
pub use profiles::{band, eave_prof, lip_prof, rail_prof};
pub use recess::{glass_slices, loggia, louvres};
pub use seat::collar_seat;
pub use stop::collar_stop;
pub use terrace::plant_terrace;
