//! Where a run's time went: [`RunReport::slowest`], [`RunReport::critical_path`] (the longest chain of built nodes
//! through the graph's input edges) and [`RunReport::summary_with_timing`], which prints both after the counts.

use std::collections::{BTreeMap, BTreeSet};
use std::time::Duration;

use crate::id::NodeId;
use crate::report::{NodeResult, Outcome, RunReport};

/// How many of the slowest nodes the timing summary lists.
pub const SLOWEST_SHOWN: usize = 10;

/// The heading of the slowest-nodes lines.
const SLOWEST_HEADING: &str = "slowest nodes:";
/// The start of the critical-path line.
const CRITICAL_HEADING: &str = "critical path";
/// Separates the nodes on the critical-path line.
const PATH_SEPARATOR: &str = " -> ";
/// Milliseconds in a second, for printing times.
const MS_PER_SECOND: f64 = 1000.0;

/// The chain of built nodes whose summed build time is largest. Cached nodes count as zero time.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CriticalPath {
    /// The sum of the chain's build times.
    pub total: Duration,
    /// The built nodes on the chain, each reading the one before it (cached nodes between them are not listed).
    pub nodes: Vec<NodeId>,
}

/// A node's time on a path: zero for a hit.
fn cost(result: &NodeResult) -> Duration {
    match result.outcome {
        Outcome::Hit => Duration::ZERO,
        Outcome::Built | Outcome::CutOff => result.build_time,
    }
}

/// A time as milliseconds with one decimal.
fn millis(time: Duration) -> String {
    format!("{:.1} ms", time.as_secs_f64() * MS_PER_SECOND)
}

impl RunReport {
    /// The `n` slowest built nodes (cut-off nodes were built too), longest build time first, ties by node id.
    pub fn slowest(&self, n: usize) -> Vec<&NodeResult> {
        self.slowest_with_ids(n).into_iter().map(|(_, result)| result).collect()
    }

    fn slowest_with_ids(&self, n: usize) -> Vec<(&NodeId, &NodeResult)> {
        let mut built: Vec<(&NodeId, &NodeResult)> = self
            .nodes
            .iter()
            .filter(|(_, result)| result.outcome != Outcome::Hit)
            .collect();
        built.sort_by(|a, b| b.1.build_time.cmp(&a.1.build_time).then_with(|| a.0.cmp(b.0)));
        built.truncate(n);
        built
    }

    /// The critical path: the longest chain by summed build time over the evaluated nodes' input edges, found in
    /// topological order in time linear in nodes and edges. `None` when nothing was built (the total would be zero).
    /// Equal totals resolve to the smaller node id, so the answer is deterministic.
    pub fn critical_path(&self) -> Option<CriticalPath> {
        let mut waiting: BTreeMap<&NodeId, usize> = BTreeMap::new();
        let mut readers: BTreeMap<&NodeId, Vec<&NodeId>> = BTreeMap::new();
        for (id, inputs) in &self.inputs {
            let present = inputs.iter().filter(|input| self.nodes.contains_key(*input));
            let mut count = 0;
            for input in present {
                readers.entry(input).or_default().push(id);
                count += 1;
            }
            waiting.insert(id, count);
        }
        let mut ready: BTreeSet<&NodeId> = waiting.iter().filter(|(_, n)| **n == 0).map(|(id, _)| *id).collect();
        // Per node: the best total ending at it, and the input that chain came through.
        let mut best: BTreeMap<&NodeId, (Duration, Option<&NodeId>)> = BTreeMap::new();
        while let Some(id) = ready.pop_first() {
            let own = self.nodes.get(id).map(cost).unwrap_or_default();
            let through = self
                .inputs
                .get(id)
                .map(Vec::as_slice)
                .unwrap_or_default()
                .iter()
                .filter_map(|input| best.get(input).map(|(total, _)| (*total, input)))
                .max_by(|a, b| a.0.cmp(&b.0).then_with(|| b.1.cmp(a.1)));
            let (before, via) = match through {
                Some((total, input)) => (total, Some(input)),
                None => (Duration::ZERO, None),
            };
            best.insert(id, (before + own, via));
            for reader in readers.get(id).map(Vec::as_slice).unwrap_or_default() {
                if let Some(count) = waiting.get_mut(reader) {
                    *count = count.saturating_sub(1);
                    if *count == 0 {
                        ready.insert(reader);
                    }
                }
            }
        }
        let (end, total) = best
            .iter()
            .map(|(id, (total, _))| (*id, *total))
            .max_by(|a, b| a.1.cmp(&b.1).then_with(|| b.0.cmp(a.0)))?;
        if total.is_zero() {
            return None;
        }
        let mut chain = Vec::new();
        let mut at = Some(end);
        while let Some(id) = at {
            chain.push(id);
            at = best.get(id).and_then(|(_, via)| *via);
        }
        chain.reverse();
        let nodes = chain
            .into_iter()
            .filter(|id| self.nodes.get(*id).is_some_and(|result| result.outcome != Outcome::Hit))
            .cloned()
            .collect();
        Some(CriticalPath { total, nodes })
    }

    /// [`RunReport::summary`] and, when something was built, the [`SLOWEST_SHOWN`] slowest nodes one per line
    /// (`  <id> <ms>`) and the critical path on one line (`critical path <ms>: <id> -> <id> ...`).
    pub fn summary_with_timing(&self) -> String {
        let mut text = self.summary();
        let slowest = self.slowest_with_ids(SLOWEST_SHOWN);
        if slowest.is_empty() {
            return text;
        }
        text.push('\n');
        text.push_str(SLOWEST_HEADING);
        for (id, result) in slowest {
            text.push_str(&format!("\n  {id} {}", millis(result.build_time)));
        }
        if let Some(path) = self.critical_path() {
            let ids: Vec<&str> = path.nodes.iter().map(NodeId::as_str).collect();
            text.push_str(&format!(
                "\n{CRITICAL_HEADING} {}: {}",
                millis(path.total),
                ids.join(PATH_SEPARATOR)
            ));
        }
        text
    }
}

#[cfg(test)]
mod tests {
    use std::sync::Arc;

    use cache::Fingerprint;

    use super::*;

    const MS: u64 = 1;
    const TEST_ID_PREFIX: &str = "t.s.k.";

    fn nid(key: &str) -> NodeId {
        NodeId::new(format!("{TEST_ID_PREFIX}{key}")).unwrap()
    }

    fn result(outcome: Outcome, ms: u64) -> NodeResult {
        NodeResult {
            fingerprint: Fingerprint::of_bytes(&[]),
            output_hash: Fingerprint::of_bytes(&[]),
            output: Arc::from(Vec::new()),
            outcome,
            build_time: Duration::from_millis(ms * MS),
        }
    }

    /// A report from `(key, outcome, ms, inputs)` rows.
    fn report(rows: &[(&str, Outcome, u64, &[&str])]) -> RunReport {
        RunReport {
            nodes: rows.iter().map(|r| (nid(r.0), result(r.1, r.2))).collect(),
            warnings: Vec::new(),
            workers: 1,
            inputs: rows
                .iter()
                .map(|r| (nid(r.0), r.3.iter().map(|k| nid(k)).collect()))
                .collect(),
        }
    }

    fn keys(ids: &[NodeId]) -> Vec<&str> {
        ids.iter().map(|id| id.key()).collect()
    }

    #[test]
    fn slowest_orders_by_time_then_id_and_skips_hits() {
        let r = report(&[
            ("c", Outcome::Built, 5, &[]),
            ("a", Outcome::Built, 5, &[]),
            ("b", Outcome::CutOff, 9, &[]),
            ("h", Outcome::Hit, 99, &[]),
            ("d", Outcome::Built, 1, &[]),
        ]);
        let order: Vec<String> = r
            .slowest(3)
            .iter()
            .map(|n| n.build_time.as_millis().to_string())
            .collect();
        assert_eq!(order, ["9", "5", "5"]);
        assert_eq!(r.slowest(10).len(), 4);
        let ids: Vec<&str> = r.slowest_with_ids(3).iter().map(|(id, _)| id.key()).collect();
        assert_eq!(ids, ["b", "a", "c"]);
    }

    #[test]
    fn critical_path_of_a_chain() {
        let r = report(&[
            ("a", Outcome::Built, 2, &[]),
            ("b", Outcome::Built, 3, &["a"]),
            ("c", Outcome::Built, 4, &["b"]),
        ]);
        let path = r.critical_path().unwrap();
        assert_eq!(path.total, Duration::from_millis(9));
        assert_eq!(keys(&path.nodes), ["a", "b", "c"]);
    }

    #[test]
    fn critical_path_of_a_diamond_takes_the_heavier_side() {
        let r = report(&[
            ("a", Outcome::Built, 1, &[]),
            ("b", Outcome::Built, 2, &["a"]),
            ("c", Outcome::Built, 7, &["a"]),
            ("d", Outcome::Built, 1, &["b", "c"]),
        ]);
        let path = r.critical_path().unwrap();
        assert_eq!(path.total, Duration::from_millis(9));
        assert_eq!(keys(&path.nodes), ["a", "c", "d"]);
    }

    #[test]
    fn critical_path_ties_go_to_the_smaller_id() {
        let r = report(&[
            ("a", Outcome::Built, 4, &[]),
            ("b", Outcome::Built, 4, &[]),
            ("z", Outcome::Built, 1, &["a", "b"]),
        ]);
        assert_eq!(keys(&r.critical_path().unwrap().nodes), ["a", "z"]);
    }

    #[test]
    fn hits_count_zero_and_are_not_listed() {
        let r = report(&[
            ("a", Outcome::Hit, 50, &[]),
            ("b", Outcome::Hit, 50, &["a"]),
            ("c", Outcome::Built, 3, &["b"]),
            ("x", Outcome::Built, 2, &[]),
        ]);
        let path = r.critical_path().unwrap();
        assert_eq!(path.total, Duration::from_millis(3));
        assert_eq!(keys(&path.nodes), ["c"]);
    }

    #[test]
    fn all_hits_have_no_path_and_no_timing_lines() {
        let r = report(&[("a", Outcome::Hit, 5, &[]), ("b", Outcome::Hit, 5, &["a"])]);
        assert_eq!(r.critical_path(), None);
        assert_eq!(r.summary_with_timing(), r.summary());
    }

    #[test]
    fn summary_keeps_its_line_and_adds_timing_lines() {
        let r = report(&[("a", Outcome::Built, 2, &[]), ("b", Outcome::Built, 3, &["a"])]);
        let text = r.summary_with_timing();
        let lines: Vec<&str> = text.lines().collect();
        assert_eq!(lines[0], r.summary());
        assert_eq!(lines[1], SLOWEST_HEADING);
        assert_eq!(lines[2], "  t.s.k.b 3.0 ms");
        assert_eq!(lines[3], "  t.s.k.a 2.0 ms");
        assert_eq!(lines[4], "critical path 5.0 ms: t.s.k.a -> t.s.k.b");
        assert_eq!(lines.len(), 5);
        assert!(!text.contains("FAIL") && !text.contains("WARN"));
    }

    #[test]
    fn summary_lists_at_most_the_slowest_shown() {
        let keys: Vec<String> = (0..SLOWEST_SHOWN as u64 + 3).map(|i| format!("n{i:02}")).collect();
        let rows: Vec<(&str, Outcome, u64, &[&str])> = keys
            .iter()
            .enumerate()
            .map(|(i, k)| (k.as_str(), Outcome::Built, i as u64 + 1, &[] as &[&str]))
            .collect();
        let text = report(&rows).summary_with_timing();
        assert_eq!(text.lines().count(), 1 + 1 + SLOWEST_SHOWN + 1);
    }
}
