//! `mstatus`, one screen of where everything is (brief 62 item 2, tools/rs/README.md "mstatus"): unlanded branches,
//! mjob's jobs, the machine pool and the places. Read-only.
//!
//! - [`gather`]: the thin gatherers, one per source;
//! - [`model`]: the data they gather;
//! - [`select`]: which rows show, in what order;
//! - [`render`] and [`format`]: the screen's text, pure;
//! - [`cli`]: the command line.

pub mod cli;
pub mod format;
pub mod gather;
pub mod model;
pub mod render;
pub mod select;
