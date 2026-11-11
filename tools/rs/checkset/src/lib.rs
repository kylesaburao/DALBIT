//! `checkset`, the crates `check.sh` tests for a change (tools/rs/README.md "Build and check"): each changed crate and
//! every workspace crate that depends on one, transitively; everything when a workspace-wide file changed; nothing when
//! no crate changed.
//!
//! - [`metadata`]: the workspace's crates, their folders and path dependencies, read from `cargo metadata`;
//! - [`select`]: the pure selection from changed paths, and its printed line and `cargo test` arguments;
//! - [`error`]: what can stop it.
//!
//! The binary gathers the changed paths with git and prints the selection (its doc comment has the format).

pub mod error;
pub mod metadata;
pub mod select;
