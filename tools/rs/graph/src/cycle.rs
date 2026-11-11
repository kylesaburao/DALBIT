//! Finding a cycle among nodes: a depth-first walk in id order, each node's inputs in declared order, so the cycle
//! reported is the same on every run.

use std::collections::BTreeMap;

use crate::id::{InputId, NodeId};
use crate::node::Node;

/// A node's state in the walk.
#[derive(Clone, Copy, PartialEq, Eq)]
enum Mark {
    /// On the current path.
    OnPath,
    /// Fully walked: no cycle through it.
    Done,
}

/// The first cycle the walk finds: every node on it in input order (each reads the next, the last reads the first),
/// rotated to start at its smallest id. Inputs that aren't nodes are skipped (validation reports them).
pub fn find_cycle(nodes: &BTreeMap<NodeId, Node>) -> Option<Vec<NodeId>> {
    let mut marks: BTreeMap<&NodeId, Mark> = BTreeMap::new();
    for start in nodes.keys() {
        if marks.contains_key(start) {
            continue;
        }
        // The current path: each node with the index of its next input to walk.
        let mut path: Vec<(&NodeId, usize)> = vec![(start, 0)];
        marks.insert(start, Mark::OnPath);
        while let Some(&(id, next)) = path.last() {
            let inputs = nodes.get(id).map(Node::inputs).unwrap_or_default();
            let Some(input) = inputs.get(next) else {
                marks.insert(id, Mark::Done);
                path.pop();
                continue;
            };
            if let Some(top) = path.last_mut() {
                top.1 += 1;
            }
            let InputId::Node(input) = input else { continue };
            let Some((input, _)) = nodes.get_key_value(input) else {
                continue;
            };
            match marks.get(input) {
                Some(Mark::Done) => {}
                Some(Mark::OnPath) => return Some(cycle_from(&path, input)),
                None => {
                    marks.insert(input, Mark::OnPath);
                    path.push((input, 0));
                }
            }
        }
    }
    None
}

/// The cycle that closes at `back` (a node on `path`), rotated to its smallest id.
fn cycle_from(path: &[(&NodeId, usize)], back: &NodeId) -> Vec<NodeId> {
    let start = path.iter().position(|(id, _)| *id == back).unwrap_or_default();
    let mut cycle: Vec<NodeId> = path[start..].iter().map(|(id, _)| (*id).clone()).collect();
    if let Some(smallest) = cycle.iter().enumerate().min_by(|a, b| a.1.cmp(b.1)).map(|(i, _)| i) {
        cycle.rotate_left(smallest);
    }
    cycle
}
