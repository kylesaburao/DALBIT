//! A run's results: [`RunReport`] (every evaluated node's [`NodeResult`] in id order, the warnings and the summary
//! line) and the [`Manifest`] (id, fingerprint and output hash per node), the seed of the Elements table and the
//! expected diff.

use std::collections::BTreeMap;
use std::fmt;
use std::sync::Arc;
use std::time::Duration;

use cache::{CacheWarning, Fingerprint};
use serde::de::DeserializeOwned;

use crate::codec::{CodecError, decode};
use crate::id::NodeId;

/// How a node's output was had. The three are disjoint, so their counts sum to the nodes evaluated.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub enum Outcome {
    /// Read from the cache at its exact fingerprint.
    Hit,
    /// Built, with an output new to the cache (no entry before, a different one, or no cache).
    Built,
    /// Built, and the output's hash equals the entry it replaced: its readers' fingerprints don't change, so they
    /// come from the cache (early cutoff).
    CutOff,
}

/// One evaluated node's result.
#[derive(Debug, Clone)]
pub struct NodeResult {
    /// The node's fingerprint (its cache key).
    pub fingerprint: Fingerprint,
    /// The sha256 of its output bytes, which its readers key on.
    pub output_hash: Fingerprint,
    /// The output bytes.
    pub output: Arc<[u8]>,
    /// How it was had.
    pub outcome: Outcome,
    /// Time in the build function (zero for a hit). Never part of a manifest or anything compared.
    pub build_time: Duration,
}

/// Something a run reports without failing.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum RunWarning {
    /// A corrupt cache entry of this node, not used (the node was built).
    Cache {
        /// The node.
        node: NodeId,
        /// The cache's warning.
        warning: CacheWarning,
    },
    /// More workers were asked for than the pool has slots; the run used the pool's size.
    WorkersClamped {
        /// Workers asked for.
        asked: usize,
        /// Workers used (the pool's size).
        used: usize,
    },
}

impl fmt::Display for RunWarning {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Cache { node, warning } => write!(f, "graph: {node}: {warning}"),
            Self::WorkersClamped { asked, used } => {
                write!(f, "graph: {asked} workers asked of a pool of {used}; using {used}")
            }
        }
    }
}

/// A finished run: every evaluated node's result in id order, the warnings, and the workers used.
#[derive(Debug, Clone)]
pub struct RunReport {
    pub(crate) nodes: BTreeMap<NodeId, NodeResult>,
    pub(crate) warnings: Vec<RunWarning>,
    pub(crate) workers: usize,
    /// Per evaluated node, the evaluated nodes it reads (distinct, in id order); the edges the critical path follows.
    pub(crate) inputs: BTreeMap<NodeId, Vec<NodeId>>,
}

impl RunReport {
    /// Every evaluated node's result, in id order.
    pub fn nodes(&self) -> &BTreeMap<NodeId, NodeResult> {
        &self.nodes
    }

    /// The warnings, in the order found (cache warnings by node id).
    pub fn warnings(&self) -> &[RunWarning] {
        &self.warnings
    }

    /// The workers the run had (0 when nothing needed building).
    pub fn workers(&self) -> usize {
        self.workers
    }

    /// A node's output bytes.
    pub fn output(&self, id: &NodeId) -> Option<&[u8]> {
        self.nodes.get(id).map(|result| &result.output[..])
    }

    /// A node's output decoded as a `T` (`None` when the node wasn't evaluated).
    pub fn decode<T: DeserializeOwned>(&self, id: &NodeId) -> Option<Result<T, CodecError>> {
        self.output(id).map(decode)
    }

    /// How many nodes had `outcome`.
    pub fn count(&self, outcome: Outcome) -> usize {
        self.nodes.values().filter(|result| result.outcome == outcome).count()
    }

    /// The summary line: `built N, from cache M, cut off K`.
    pub fn summary(&self) -> String {
        format!(
            "built {}, from cache {}, cut off {}",
            self.count(Outcome::Built),
            self.count(Outcome::Hit),
            self.count(Outcome::CutOff)
        )
    }

    /// The manifest of every evaluated node.
    pub fn manifest(&self) -> Manifest {
        Manifest {
            entries: self
                .nodes
                .iter()
                .map(|(id, result)| ManifestEntry {
                    id: id.clone(),
                    fingerprint: result.fingerprint,
                    output_hash: result.output_hash,
                })
                .collect(),
        }
    }
}

/// One manifest line.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord)]
pub struct ManifestEntry {
    /// The node.
    pub id: NodeId,
    /// Its fingerprint.
    pub fingerprint: Fingerprint,
    /// Its output's hash.
    pub output_hash: Fingerprint,
}

/// Separates a manifest line's fields.
pub const MANIFEST_SEPARATOR: &str = " ";

/// Every evaluated node's id, fingerprint and output hash, sorted by id. Its text form ([`Manifest::to_text`]) is one
/// line per node, `<id> <fingerprint hex> <output hash hex>`, stable across runs, worker counts and cache states.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Manifest {
    entries: Vec<ManifestEntry>,
}

impl Manifest {
    /// The entries, sorted by id.
    pub fn entries(&self) -> &[ManifestEntry] {
        &self.entries
    }

    /// The text form, each line ended by a newline.
    pub fn to_text(&self) -> String {
        self.to_string()
    }
}

impl fmt::Display for Manifest {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        for entry in &self.entries {
            writeln!(
                f,
                "{}{MANIFEST_SEPARATOR}{}{MANIFEST_SEPARATOR}{}",
                entry.id, entry.fingerprint, entry.output_hash
            )?;
        }
        Ok(())
    }
}
