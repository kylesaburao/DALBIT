//! A node's fingerprint, its cache key: `sha256(kind, code, params, each input's output hash in input order)`.

use cache::{Fingerprint, FingerprintBuilder};

use crate::node::Node;

/// The domain of a node fingerprint.
pub const NODE_DOMAIN: &str = "graph.node";

/// The fingerprint of `node` given its inputs' hashes in its declared input order: a node input's output hash, a
/// source's supplied fingerprint. Keying on output hashes (not input fingerprints) is the early cutoff: an input
/// rebuilt to the same bytes leaves its readers' fingerprints unchanged.
pub fn node_fingerprint(node: &Node, input_hashes: &[Fingerprint]) -> Fingerprint {
    let mut builder = FingerprintBuilder::new(NODE_DOMAIN)
        .str(node.kind())
        .fingerprint(node.code())
        .fingerprint(node.params())
        .u64(input_hashes.len() as u64);
    for hash in input_hashes {
        builder = builder.fingerprint(hash);
    }
    builder.finish()
}
