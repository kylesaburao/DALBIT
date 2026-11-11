//! The shared build engine (brief 62): a generator's output as a graph of element nodes, each keyed by a
//! fingerprint, read from the computed-result cache when the key matches, and built in parallel on the machine pool
//! otherwise, with results that never depend on the worker count or the cache state.
//!
//! # Nodes and sources
//!
//! A [`Node`] is an element: a [`NodeId`] (`<tool>.<section>.<kind>.<key>`, the key possibly dotted), a kind (its
//! build function's name), a code fingerprint (the caller's `CODE_HASH`, below), a parameters fingerprint (built
//! with [`FingerprintBuilder`]), its ordered inputs (other nodes, or source items by [`SourceId`]) and a pure build
//! function from [`BuildInputs`] to an [`Output`], the bytes of a serde value ([`encode`], [`decode`]). A source
//! item (an archive object, a Kit field, a constant) is added with its value and the fingerprint of its own text,
//! which the caller supplies.
//!
//! # Fingerprints and early cutoff
//!
//! `fingerprint(node) = sha256(kind, code, params, each input's output hash in input order)` ([`node_fingerprint`]),
//! where a node input's output hash is the sha256 of its output bytes and a source's is its supplied fingerprint.
//! Because readers key on output hashes, a node rebuilt to the same bytes ([`Outcome::CutOff`]) leaves its readers'
//! fingerprints unchanged, so they come from the cache.
//!
//! # Running
//!
//! [`Graph`] validates duplicate ids, missing inputs and cycles (a cycle error names every node on it in order).
//! [`Graph::select_all`], [`Graph::select_only`] (a section prefix) and [`Graph::select_element`] choose the nodes;
//! [`Executor::run`] evaluates them and their inputs, returning a [`RunReport`] in id order with per-node outcomes and
//! times, a summary line (`built N, from cache M, cut off K`; [`RunReport::summary_with_timing`] adds the slowest nodes and the
//! critical path) and the [`Manifest`] (id, fingerprint, output hash per
//! node, one line each), the seed of the pages' Elements table and the expected diff.
//!
//! # The code hash
//!
//! [`CODE_HASH`] is the hash of the sources of this crate and of every path dependency in its `[dependencies]`
//! closure, and of the workspace's `Cargo.lock`, made by `build.rs` with [`cache::code_closure_of`] (the folders, read
//! from the manifests, never listed by hand) and [`cache::code_hash_with_files`]. A generator crate does the same in its
//! own `build.rs`, so its hash covers every crate its outputs depend on, and passes the result
//! ([`Fingerprint::from_hex`] of its `env!("CODE_HASH")`) as its nodes' code fingerprint, so a code change in that
//! closure, or a dependency's version change, misses the cache for its own nodes only.
//!
//! # Keep-out tiles
//!
//! Keep-outs reach fill nodes through tiles, a pattern built from ordinary nodes. A coarse grid's tile is one node
//! whose inputs are every keep-out producer whose bounds touch it ([`tile_inputs`], sorted, so the tile's
//! fingerprint changes exactly when a keep-out entering it changes). A fill node takes as inputs the tiles its own
//! region touches (its region comes from its placement inputs, never from the keep-outs), so a new keep-out in its
//! region rebuilds it and nothing else does. [`Bounds`] is the small trait the producers' and tile's boxes
//! implement, so this crate needs no geometry crate.

mod codec;
mod cycle;
mod error;
mod exec;
mod graph;
mod id;
mod key;
mod node;
mod report;
mod tiles;
mod timing;

pub use cache::{Cache, Fingerprint, FingerprintBuilder};
pub use codec::{CodecError, Output, decode, encode};
pub use error::GraphError;
pub use exec::Executor;
pub use graph::{Graph, Selection, Source};
pub use id::{
    ID_CHARS, InputId, NODE_MIN_SEGMENTS, NodeId, PREFIX_MIN_SEGMENTS, SEGMENT_SEPARATOR, SOURCE_MIN_SEGMENTS, SourceId,
};
pub use key::{NODE_DOMAIN, node_fingerprint};
pub use node::{BuildError, BuildFn, BuildInputs, Node};
pub use report::{MANIFEST_SEPARATOR, Manifest, ManifestEntry, NodeResult, Outcome, RunReport, RunWarning};
pub use tiles::{AXES, Bounds, tile_inputs};
pub use timing::{CriticalPath, SLOWEST_SHOWN};

/// The code hash of the sources of this crate and its path-dependency closure and the workspace's `Cargo.lock`, in hex
/// (made by `build.rs`).
pub const CODE_HASH: &str = env!("CODE_HASH");

/// [`CODE_HASH`] as a fingerprint.
pub fn code_fingerprint() -> Result<Fingerprint, cache::CacheError> {
    Fingerprint::from_hex(CODE_HASH)
}
