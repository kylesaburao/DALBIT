//! Ports the study's shared facade pieces (html lines 341 to 521), each drawing inside its own helper scope
//! ([`crate::study::Tower::within`]) so its pieces carry the outermost helper as the node harness attributes them:
//!
//! - [`profiles`]: `eaveProf`, `lipProf`, `railProf` (lines 342 to 350) and `band` (351).
//! - [`bars`]: `bracket` (356), `hbar`, `vbar`, `vline` (362 to 364), `frameBars` (365), `diagBars` (369), `gridBars`
//!   (380) and `ajaCell` (386).
//! - [`recess`]: `louvres` (395), `loggia` (398) and `glassSlices` (408).
//! - [`collar`](mod@collar): `collarGlass` (420), `collar` (444) and `seal` (506); [`stop`]: `collarStop` (474).
//! - [`terrace`]: `plantTerrace` (511).

pub mod bars;
pub mod collar;
pub mod profiles;
pub mod recess;
pub mod stop;
pub mod terrace;

pub use bars::{aja_cell, bracket, diag_bars, frame_bars, grid_bars, hbar, vbar, vline};
pub use collar::{collar, collar_glass, seal};
pub use profiles::{band, eave_prof, lip_prof, rail_prof};
pub use recess::{glass_slices, loggia, louvres};
pub use stop::collar_stop;
pub use terrace::plant_terrace;
