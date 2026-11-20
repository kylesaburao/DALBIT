//! The computed-result cache (docs/ops/rules.md "Computed-result cache", brief 62 order item 4), shared by every
//! tool that caches what it computes:
//! - [`Fingerprint`] and [`FingerprintBuilder`]: sha256 keys built from typed, length-prefixed fields;
//! - [`code_hash_with_files`]: a fingerprint of a crate's sources and named files, for its `build.rs`, so a code change
//!   is a miss. Every crate that uses a code hash from its `build.rs` includes the workspace's `Cargo.lock`
//!   ([`CARGO_LOCK`], [`WORKSPACE_LOCK`]), so a dependency's version change is a miss too; [`code_hash`] is the
//!   sources alone;
//! - [`shared_root`] and [`Cache::open_shared`]: the one shared cache every worktree and job uses, `cache/` at the main
//!   checkout's root (the parent of `git rev-parse --git-common-dir`), so every tool opens it with
//!   `Cache::open_shared(<any folder of the repo>, tool)`;
//! - [`code_dirs_of`] and [`code_closure_of`]: the folders a crate's code hash covers, read from its manifest: its own
//!   `src` and that of every path dependency in its `[dependencies]` closure, with the manifests read, so a
//!   `build.rs` hashes the whole build path without listing it;
//! - [`Cache`]: entries at `<worktree>/cache/<tool>/<item>.<fingerprint hex>.bin`, used only on an exact fingerprint
//!   match. A write goes to a temp file in the same folder, is flushed and renamed into place, and deletes the item's
//!   other entries, so each item has at most one entry and a stale one can't be read; [`Cache::put_keyed`] is the
//!   write for an item whose name carries its fingerprint: it lists and deletes nothing. A missing folder is a miss
//!   and a corrupt entry is a miss reported as a [`CacheWarning`]; deleting `cache/` costs only a rebuild.
//!
//! An entry file is a header ([`ENTRY_MAGIC`], the payload's length and sha256) and the payload, so corruption is
//! found on read and a hit carries its payload's hash.

mod closure;
mod code_hash;
mod entry;
mod error;
mod fingerprint;
mod manifest;
mod name;
mod store;

pub use closure::{CARGO_TOML, CodeClosure, MANIFEST_DIR_VAR, SRC_DIR, code_closure_of, code_dirs_of};
pub use code_hash::{CARGO_LOCK, WORKSPACE_LOCK, code_hash, code_hash_with_files};
pub use entry::{ENTRY_MAGIC, HEADER_BYTES};
pub use error::{CacheError, CacheWarning, CorruptReason};
pub use fingerprint::{FINGERPRINT_BYTES, FINGERPRINT_HEX_LEN, Fingerprint, FingerprintBuilder, SHORT_HEX_LEN};
pub use name::{ENTRY_SUFFIX, ITEM_CHARS, MAX_ITEM_BYTES, TEMP_SUFFIX, TOOL_CHARS};
pub use store::{CACHE_DIR, Cache, Lookup, Replaced, shared_root};
