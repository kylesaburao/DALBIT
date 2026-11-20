//! `checkset`, the crates `check.sh` tests for a change (tools/rs/README.md "Build and check"): each changed crate and
//! every workspace crate that depends on one, transitively; everything when a workspace-wide file changed, unless the
//! change to the manifest and lock only adds crates; nothing when no crate changed.
//!
//! - [`additive`]: whether a manifest and lock change only adds crates, and which;
//! - [`toml`]: the strict TOML subset reader it compares with;
//! - [`metadata`]: the workspace's crates, their folders and path dependencies, read from `cargo metadata`;
//! - [`data`]: the data map, from each data and oracle file to the test programs that read it;
//! - [`select`]: the pure selection from changed paths, and its printed line, check.sh's steps and `cargo test`
//!   arguments;
//! - [`sources`]: the test sources a tests-only change scans, read from disk;
//! - [`error`]: what can stop it.
//!
//! The binary gathers the changed paths with git and prints the selection (its doc comment has the format).

pub mod additive;
pub mod data;
pub mod error;
pub mod metadata;
pub mod select;
pub mod sources;
pub mod toml;
