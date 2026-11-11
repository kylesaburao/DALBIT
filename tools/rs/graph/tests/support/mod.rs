//! Shared helpers for the graph tests: fresh folders and small explicit pools under the target's temp dir (never the
//! machine's real lock files), ids, and counting nodes that sum their inputs.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};

use common::machine_lock::Pool;
use graph::{
    BuildError, Cache, Fingerprint, FingerprintBuilder, Graph, InputId, Node, NodeId, Outcome, RunReport, SourceId,
    code_fingerprint, encode,
};

/// The tool every test node belongs to (and the cache folder's name).
pub const TOOL: &str = "testgen";
/// The test pools' size: enough for the widest test run.
pub const POOL_SIZE: usize = 4;
/// The kind of the summing nodes.
pub const SUM: &str = "sum";
/// The kind of the parity nodes.
pub const PARITY: &str = "parity";

/// An empty folder for the test `name`.
pub fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("graph-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// A pool of [`POOL_SIZE`] slots in the test's own folder.
pub fn pool(dir: &Path) -> Pool {
    Pool::new(dir.join("pool.lock"), Some(POOL_SIZE), 0).unwrap()
}

/// The test's cache, under `<dir>/cache/<TOOL>/`.
pub fn cache(dir: &Path) -> Cache {
    Cache::open(dir, TOOL).unwrap()
}

/// A node id `<TOOL>.<rest>`.
pub fn id(rest: &str) -> NodeId {
    NodeId::new(format!("{TOOL}.{rest}")).unwrap()
}

/// A source id.
pub fn src(text: &str) -> SourceId {
    SourceId::new(text).unwrap()
}

/// A node input.
pub fn node_in(rest: &str) -> InputId {
    InputId::Node(id(rest))
}

/// A source input.
pub fn src_in(text: &str) -> InputId {
    InputId::Source(src(text))
}

/// Adds a source holding `value`, fingerprinted by its text the way a caller would.
pub fn add_value(graph: &mut Graph, text: &str, value: u64) {
    let fingerprint = Fingerprint::of_bytes(value.to_string().as_bytes());
    graph
        .add_source(src(text), fingerprint, encode(&value).unwrap())
        .unwrap();
}

/// How many times each node's build ran.
#[derive(Clone, Default)]
pub struct Counts(Arc<Mutex<BTreeMap<String, usize>>>);

impl Counts {
    pub fn bump(&self, id: &NodeId) {
        *self.0.lock().unwrap().entry(id.to_string()).or_default() += 1;
    }

    /// Builds of the node `<TOOL>.<rest>`.
    pub fn of(&self, rest: &str) -> usize {
        self.0.lock().unwrap().get(&id(rest).to_string()).copied().unwrap_or(0)
    }

    pub fn total(&self) -> usize {
        self.0.lock().unwrap().values().sum()
    }
}

fn params(kind: &str) -> Fingerprint {
    FingerprintBuilder::new("test.params").str(kind).finish()
}

/// A node whose output is 1 plus the sum of its inputs (each a u64), counting its builds.
pub fn sum_node(rest: &str, inputs: &[InputId], counts: &Counts) -> Node {
    let node_id = id(rest);
    let (reads, counts, me) = (inputs.to_vec(), counts.clone(), node_id.clone());
    Node::new(
        node_id,
        SUM,
        code_fingerprint().unwrap(),
        params(SUM),
        inputs.to_vec(),
        move |inputs| {
            counts.bump(&me);
            let mut total = 1u64;
            for input in &reads {
                total += inputs.get::<u64>(input)?;
            }
            Ok(encode(&total)?)
        },
    )
}

/// A node whose output is its one input's parity, counting its builds.
pub fn parity_node(rest: &str, input: InputId, counts: &Counts) -> Node {
    let node_id = id(rest);
    let (read, counts, me) = (input.clone(), counts.clone(), node_id.clone());
    Node::new(
        node_id,
        PARITY,
        code_fingerprint().unwrap(),
        params(PARITY),
        vec![input],
        move |inputs| {
            counts.bump(&me);
            Ok(encode(&(inputs.get::<u64>(&read)? % 2))?)
        },
    )
}

/// A node that fails with `reason` after `wait` (run before failing), counting its builds.
pub fn failing_node(rest: &str, counts: &Counts, wait: impl Fn() + Send + Sync + 'static, reason: &str) -> Node {
    let node_id = id(rest);
    let (counts, me, reason) = (counts.clone(), node_id.clone(), reason.to_owned());
    Node::new(
        node_id,
        "fail",
        code_fingerprint().unwrap(),
        params("fail"),
        Vec::new(),
        move |_| {
            counts.bump(&me);
            wait();
            Err(BuildError::failed(reason.clone()))
        },
    )
}

/// The source every diamond reads, and its value.
pub const SEED: &str = "test.seed";
pub const SEED_VALUE: u64 = 10;

/// `seed -> d.k.a -> (d.k.b, d.k.c) -> d.k.d`.
pub fn diamond(counts: &Counts, seed: u64) -> Graph {
    let mut graph = Graph::new();
    add_value(&mut graph, SEED, seed);
    graph.add_node(sum_node("d.k.a", &[src_in(SEED)], counts)).unwrap();
    graph.add_node(sum_node("d.k.b", &[node_in("d.k.a")], counts)).unwrap();
    graph.add_node(sum_node("d.k.c", &[node_in("d.k.a")], counts)).unwrap();
    graph
        .add_node(sum_node("d.k.d", &[node_in("d.k.b"), node_in("d.k.c")], counts))
        .unwrap();
    graph
}

/// A node's output decoded as a u64.
pub fn value(report: &RunReport, rest: &str) -> u64 {
    report.decode::<u64>(&id(rest)).unwrap().unwrap()
}

/// A node's outcome.
pub fn outcome(report: &RunReport, rest: &str) -> Outcome {
    report.nodes()[&id(rest)].outcome
}

/// A node that panics with `message`.
pub fn panicking_node(rest: &str, inputs: Vec<InputId>, message: &'static str) -> Node {
    let params = Fingerprint::of_bytes(message.as_bytes());
    Node::new(
        id(rest),
        "panic",
        code_fingerprint().unwrap(),
        params,
        inputs,
        move |_| panic!("{message}"),
    )
}
