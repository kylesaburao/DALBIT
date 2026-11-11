//! [`Graph`]: the nodes and source items of one tool's build, validated (no duplicate ids, no missing inputs, no
//! cycles), and the [`Selection`] of nodes a run evaluates.

use std::collections::{BTreeMap, BTreeSet};

use cache::Fingerprint;

use crate::codec::Output;
use crate::error::GraphError;
use crate::id::{InputId, NodeId, PREFIX_MIN_SEGMENTS, SourceId, check_segments};
use crate::node::Node;

/// A source item: its fingerprint (the hash of its own text, from the caller) and its encoded value.
#[derive(Debug, Clone)]
pub struct Source {
    /// The fingerprint readers key on.
    pub fingerprint: Fingerprint,
    /// The value readers decode.
    pub value: Output,
}

/// The nodes a run evaluates: these roots and, through them, every node they read, directly or not.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Selection {
    roots: BTreeSet<NodeId>,
}

impl Selection {
    /// The selected nodes (their inputs are evaluated too).
    pub fn roots(&self) -> &BTreeSet<NodeId> {
        &self.roots
    }
}

/// A build graph: nodes and source items by id.
#[derive(Debug, Default)]
pub struct Graph {
    nodes: BTreeMap<NodeId, Node>,
    sources: BTreeMap<SourceId, Source>,
}

impl Graph {
    /// An empty graph.
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds a node; an id already added is [`GraphError::DuplicateNode`].
    pub fn add_node(&mut self, node: Node) -> Result<(), GraphError> {
        if self.nodes.contains_key(node.id()) {
            return Err(GraphError::DuplicateNode(node.id().clone()));
        }
        self.nodes.insert(node.id().clone(), node);
        Ok(())
    }

    /// Adds a source item with the fingerprint of its own text and its encoded value; an id already added is
    /// [`GraphError::DuplicateSource`].
    pub fn add_source(&mut self, id: SourceId, fingerprint: Fingerprint, value: Output) -> Result<(), GraphError> {
        if self.sources.contains_key(&id) {
            return Err(GraphError::DuplicateSource(id));
        }
        self.sources.insert(id, Source { fingerprint, value });
        Ok(())
    }

    /// The node with this id.
    pub fn node(&self, id: &NodeId) -> Option<&Node> {
        self.nodes.get(id)
    }

    /// The source item with this id.
    pub fn source(&self, id: &SourceId) -> Option<&Source> {
        self.sources.get(id)
    }

    /// Every node, in id order.
    pub fn nodes(&self) -> impl Iterator<Item = &Node> {
        self.nodes.values()
    }

    /// Checks every input exists ([`GraphError::MissingInputs`], all of them) and there is no cycle
    /// ([`GraphError::Cycle`]).
    pub fn validate(&self) -> Result<(), GraphError> {
        let mut missing = Vec::new();
        for node in self.nodes.values() {
            for input in node.inputs() {
                let present = match input {
                    InputId::Node(id) => self.nodes.contains_key(id),
                    InputId::Source(id) => self.sources.contains_key(id),
                };
                if !present {
                    missing.push((node.id().clone(), input.clone()));
                }
            }
        }
        if !missing.is_empty() {
            missing.sort();
            missing.dedup();
            return Err(GraphError::MissingInputs(missing));
        }
        match crate::cycle::find_cycle(&self.nodes) {
            Some(cycle) => Err(GraphError::Cycle(cycle)),
            None => Ok(()),
        }
    }

    /// Every node.
    pub fn select_all(&self) -> Selection {
        Selection {
            roots: self.nodes.keys().cloned().collect(),
        }
    }

    /// Every node whose id starts with the segments of `prefix` (a section, `<tool>.<section>`, or any deeper
    /// prefix); a prefix matching no node is [`GraphError::EmptySelection`].
    pub fn select_only(&self, prefix: &str) -> Result<Selection, GraphError> {
        check_segments(prefix, PREFIX_MIN_SEGMENTS, "prefix")?;
        let roots: BTreeSet<NodeId> = self.nodes.keys().filter(|id| id.has_prefix(prefix)).cloned().collect();
        if roots.is_empty() {
            return Err(GraphError::EmptySelection(prefix.to_owned()));
        }
        Ok(Selection { roots })
    }

    /// The one node `id`; an id the graph doesn't hold is [`GraphError::UnknownElement`].
    pub fn select_element(&self, id: &NodeId) -> Result<Selection, GraphError> {
        if !self.nodes.contains_key(id) {
            return Err(GraphError::UnknownElement(id.clone()));
        }
        Ok(Selection {
            roots: BTreeSet::from([id.clone()]),
        })
    }

    /// The selection's roots and every node they read, directly or not (the graph validated).
    pub fn closure(&self, selection: &Selection) -> BTreeSet<NodeId> {
        let mut seen: BTreeSet<NodeId> = BTreeSet::new();
        let mut stack: Vec<&NodeId> = selection.roots.iter().collect();
        while let Some(id) = stack.pop() {
            if !seen.insert(id.clone()) {
                continue;
            }
            for input in self.nodes.get(id).map(Node::inputs).unwrap_or_default() {
                if let InputId::Node(input) = input {
                    stack.push(input);
                }
            }
        }
        seen
    }
}
