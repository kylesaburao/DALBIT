//! The coordinator's state: which nodes are ready, done or failed, the cache reads and writes, and the jobs handed to
//! workers. Only the coordinator thread touches it.

use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;
use std::time::Duration;

use cache::{Cache, Fingerprint, Lookup, Replaced};

use crate::codec::Output;
use crate::error::GraphError;
use crate::graph::Graph;
use crate::id::{InputId, NodeId};
use crate::key::node_fingerprint;
use crate::node::{BuildError, BuildFn, BuildInputs};
use crate::report::{NodeResult, Outcome, RunReport, RunWarning};

/// A build handed to a worker.
pub(crate) struct Job {
    pub id: NodeId,
    pub fingerprint: Fingerprint,
    pub build: BuildFn,
    pub inputs: BuildInputs,
}

/// A worker's answer to one job.
pub(crate) enum Reply {
    /// The build ran: its result and time.
    Ran {
        id: NodeId,
        fingerprint: Fingerprint,
        result: Result<Output, BuildError>,
        time: Duration,
    },
    /// The run was stopping, so the job never started.
    Skipped,
}

/// The run's progress.
pub(crate) struct State<'g> {
    graph: &'g Graph,
    cache: Option<Cache>,
    /// Per node still to do, its node inputs not yet done (distinct).
    remaining: BTreeMap<NodeId, usize>,
    /// Per node, the evaluated nodes that read it (distinct).
    dependants: BTreeMap<NodeId, Vec<NodeId>>,
    /// Nodes whose inputs are all done, taken in id order.
    ready: BTreeSet<NodeId>,
    done: BTreeMap<NodeId, NodeResult>,
    warnings: Vec<RunWarning>,
    errors: Vec<(NodeId, BuildError)>,
    fatal: Option<GraphError>,
}

impl<'g> State<'g> {
    /// The state for evaluating `eval` (closed under inputs).
    pub fn new(graph: &'g Graph, cache: Option<&'g Cache>, eval: &BTreeSet<NodeId>) -> Self {
        let mut remaining = BTreeMap::new();
        let mut dependants: BTreeMap<NodeId, Vec<NodeId>> = BTreeMap::new();
        for id in eval {
            let inputs: BTreeSet<&NodeId> = graph
                .node(id)
                .map(|node| node.inputs())
                .unwrap_or_default()
                .iter()
                .filter_map(|input| match input {
                    InputId::Node(input) => Some(input),
                    InputId::Source(_) => None,
                })
                .collect();
            for input in &inputs {
                dependants.entry((*input).clone()).or_default().push(id.clone());
            }
            remaining.insert(id.clone(), inputs.len());
        }
        let ready = remaining
            .iter()
            .filter(|(_, n)| **n == 0)
            .map(|(id, _)| id.clone())
            .collect();
        Self {
            graph,
            cache: cache.map(Cache::by_item),
            remaining,
            dependants,
            ready,
            done: BTreeMap::new(),
            warnings: Vec::new(),
            errors: Vec::new(),
            fatal: None,
        }
    }

    /// True once a build failed or the run hit a fatal error: no new node starts.
    pub fn stopping(&self) -> bool {
        !self.errors.is_empty() || self.fatal.is_some()
    }

    /// The smallest ready node, taken.
    pub fn next_ready(&mut self) -> Option<NodeId> {
        self.ready.pop_first()
    }

    /// Records a fatal error (the first one is kept).
    pub fn fail(&mut self, error: GraphError) {
        self.fatal.get_or_insert(error);
    }

    /// A ready node: from the cache when its fingerprint hits (`None`), else the job that builds it.
    pub fn evaluate(&mut self, id: &NodeId) -> Result<Option<Job>, GraphError> {
        let node = self
            .graph
            .node(id)
            .ok_or_else(|| GraphError::UnknownElement(id.clone()))?;
        let mut hashes = Vec::with_capacity(node.inputs().len());
        let mut values = BTreeMap::new();
        for input in node.inputs() {
            let (hash, value): (Fingerprint, Arc<[u8]>) = match input {
                InputId::Node(input_id) => {
                    let result = self
                        .done
                        .get(input_id)
                        .ok_or_else(|| GraphError::Unevaluated(vec![input_id.clone()]))?;
                    (result.output_hash, Arc::clone(&result.output))
                }
                InputId::Source(source_id) => {
                    let source = self
                        .graph
                        .source(source_id)
                        .ok_or_else(|| GraphError::MissingInputs(vec![(id.clone(), input.clone())]))?;
                    (source.fingerprint, Arc::from(source.value.as_bytes()))
                }
            };
            hashes.push(hash);
            values.insert(input.clone(), value);
        }
        let fingerprint = node_fingerprint(node, &hashes);
        if let Some(cache) = &self.cache {
            match cache.get(id.as_str(), &fingerprint)? {
                Lookup::Hit { bytes, digest } => {
                    let result = NodeResult {
                        fingerprint,
                        output_hash: digest,
                        output: bytes.into(),
                        outcome: Outcome::Hit,
                        build_time: Duration::ZERO,
                    };
                    self.record(id, result);
                    return Ok(None);
                }
                Lookup::Corrupt(warning) => self.warnings.push(RunWarning::Cache {
                    node: id.clone(),
                    warning,
                }),
                Lookup::Miss => {}
            }
        }
        Ok(Some(Job {
            id: id.clone(),
            fingerprint,
            build: Arc::clone(node.build_fn()),
            inputs: BuildInputs::new(values),
        }))
    }

    /// Takes a worker's reply: a built output is cached and recorded (also while stopping, since it is good), a
    /// failure is kept for the report.
    pub fn receive(&mut self, reply: Reply) {
        let Reply::Ran {
            id,
            fingerprint,
            result,
            time,
        } = reply
        else {
            return;
        };
        let output = match result {
            Ok(output) => output.into_bytes(),
            Err(error) => {
                self.errors.push((id, error));
                return;
            }
        };
        let hash = Fingerprint::of_bytes(&output);
        let mut outcome = Outcome::Built;
        if let Some(cache) = &self.cache {
            match cache.put(id.as_str(), &fingerprint, &output) {
                Ok(Replaced::Same) => outcome = Outcome::CutOff,
                Ok(Replaced::Corrupt(warning)) => self.warnings.push(RunWarning::Cache {
                    node: id.clone(),
                    warning,
                }),
                Ok(Replaced::Nothing | Replaced::Different) => {}
                Err(error) => self.fail(error.into()),
            }
        }
        let result = NodeResult {
            fingerprint,
            output_hash: hash,
            output: output.into(),
            outcome,
            build_time: time,
        };
        self.record(&id, result);
    }

    /// Records a done node and readies the readers whose last input it was.
    fn record(&mut self, id: &NodeId, result: NodeResult) {
        self.done.insert(id.clone(), result);
        for reader in self.dependants.get(id).map(Vec::as_slice).unwrap_or_default() {
            if let Some(count) = self.remaining.get_mut(reader) {
                *count = count.saturating_sub(1);
                if *count == 0 {
                    self.ready.insert(reader.clone());
                }
            }
        }
    }

    /// The node inputs of `id` (distinct, in id order).
    fn node_inputs(&self, id: &NodeId) -> Vec<NodeId> {
        let inputs: BTreeSet<&NodeId> = self
            .graph
            .node(id)
            .map(|node| node.inputs())
            .unwrap_or_default()
            .iter()
            .filter_map(|input| match input {
                InputId::Node(input) => Some(input),
                InputId::Source(_) => None,
            })
            .collect();
        inputs.into_iter().cloned().collect()
    }

    /// The report, or the run's error: a fatal error first, then every build error in id order, then any node left
    /// unevaluated.
    pub fn into_report(mut self, mut warnings: Vec<RunWarning>, workers: usize) -> Result<RunReport, GraphError> {
        if let Some(fatal) = self.fatal {
            return Err(fatal);
        }
        if !self.errors.is_empty() {
            self.errors.sort_by(|a, b| a.0.cmp(&b.0));
            return Err(GraphError::Build(self.errors));
        }
        let unevaluated: Vec<NodeId> = self
            .remaining
            .keys()
            .filter(|id| !self.done.contains_key(*id))
            .cloned()
            .collect();
        if !unevaluated.is_empty() {
            return Err(GraphError::Unevaluated(unevaluated));
        }
        self.warnings.sort_by(|a, b| warning_key(a).cmp(&warning_key(b)));
        warnings.append(&mut self.warnings);
        let inputs = self.done.keys().map(|id| (id.clone(), self.node_inputs(id))).collect();
        Ok(RunReport {
            nodes: self.done,
            warnings,
            workers,
            inputs,
        })
    }
}

/// Orders cache warnings by node.
fn warning_key(warning: &RunWarning) -> Option<&NodeId> {
    match warning {
        RunWarning::Cache { node, .. } => Some(node),
        RunWarning::WorkersClamped { .. } => None,
    }
}
