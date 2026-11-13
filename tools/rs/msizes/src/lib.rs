//! `msizes`, the Source-size and duplicate check of docs/ops/rojo.md "Rojo quirks" (tools/rs/README.md "msizes"):
//! after a range that deletes and adds files in one folder, some changes may never reach the connected place, and a
//! stale copy of a script can hide beside the synced one. The disk side lists every script Rojo maps from a checkout
//! with its Source size; the place side comes from a Sonnet general-purpose helper's snippet; the compare says what differs.
//!
//! - [`project`]: the mapped roots, from the project file;
//! - [`sourcemap`]: the script instances of `rojo sourcemap`'s JSON;
//! - [`source`]: a script's Source size, as Rojo sets Source;
//! - [`served`]: the file a script is served from, as the project maps it;
//! - [`snippet`]: the place snippet, one page of rows per run;
//! - [`tsv`]: the disk and place TSVs;
//! - [`digest`]: the folder digest and its compare;
//! - [`compare`]: the comparison and its text;
//! - [`disk`]: the disk side's glue (runs rojo, reads files);
//! - [`cli`] and [`error`].

pub mod cli;
pub mod compare;
pub mod digest;
pub mod disk;
pub mod error;
pub mod project;
pub mod served;
pub mod snippet;
pub mod source;
pub mod sourcemap;
pub mod tsv;
