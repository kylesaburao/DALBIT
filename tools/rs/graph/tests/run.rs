//! The executor: a diamond, cache hits on a second run, a changed source rebuilding only its readers, early cutoff,
//! 1 and 4 workers giving identical manifests and outputs, selections, and where the cache and the test pools live.
//! Failures are in `failures.rs`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;

use cache::CACHE_DIR;
use graph::{Executor, Graph, GraphError, Outcome, RunReport, decode};
use support::{
    Counts, POOL_SIZE, SEED, SEED_VALUE, TOOL, add_value, cache, diamond, id, node_in, outcome, parity_node, pool,
    src_in, sum_node, test_dir, value,
};

#[test]
fn diamond_builds_each_node_once() {
    let dir = test_dir("diamond_builds_each_node_once");
    let (pool, counts) = (pool(&dir), Counts::default());
    let graph = diamond(&counts, SEED_VALUE);
    let report = Executor::new(&pool, None, 2).run(&graph, &graph.select_all()).unwrap();
    assert_eq!(value(&report, "d.k.a"), SEED_VALUE + 1);
    assert_eq!(value(&report, "d.k.b"), SEED_VALUE + 2);
    assert_eq!(value(&report, "d.k.c"), SEED_VALUE + 2);
    assert_eq!(value(&report, "d.k.d"), 2 * (SEED_VALUE + 2) + 1);
    assert_eq!(counts.total(), 4);
    assert_eq!(report.summary(), "built 4, from cache 0, cut off 0");
    assert_eq!(report.workers(), 2);
    assert!(pool.probe_held().unwrap().is_empty(), "every slot released");
}

#[test]
fn second_run_reads_the_cache() {
    let dir = test_dir("second_run_reads_the_cache");
    let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
    let graph = diamond(&counts, SEED_VALUE);
    let executor = Executor::new(&pool, Some(&cache), 2);
    let first = executor.run(&graph, &graph.select_all()).unwrap();
    let second = executor.run(&graph, &graph.select_all()).unwrap();
    assert_eq!(counts.total(), 4, "nothing rebuilt");
    assert_eq!(second.summary(), "built 0, from cache 4, cut off 0");
    assert_eq!(second.workers(), 0, "a fully cached run takes no slots");
    assert_eq!(first.manifest(), second.manifest());
    assert_eq!(first.output(&id("d.k.d")), second.output(&id("d.k.d")));
}

#[test]
fn changed_source_rebuilds_only_its_readers() {
    let dir = test_dir("changed_source_rebuilds_only_its_readers");
    let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
    let build = |other: u64| {
        let mut graph = Graph::new();
        add_value(&mut graph, "test.one", 1);
        add_value(&mut graph, "test.two", other);
        graph
            .add_node(sum_node("s.k.a", &[src_in("test.one")], &counts))
            .unwrap();
        graph.add_node(sum_node("s.k.d", &[node_in("s.k.a")], &counts)).unwrap();
        graph
            .add_node(sum_node("s.k.b", &[src_in("test.two")], &counts))
            .unwrap();
        graph.add_node(sum_node("s.k.c", &[node_in("s.k.b")], &counts)).unwrap();
        graph
    };
    let executor = Executor::new(&pool, Some(&cache), 2);
    let graph = build(2);
    executor.run(&graph, &graph.select_all()).unwrap();
    let graph = build(3);
    let report = executor.run(&graph, &graph.select_all()).unwrap();
    assert_eq!(report.summary(), "built 2, from cache 2, cut off 0");
    for (rest, builds) in [("s.k.a", 1), ("s.k.d", 1), ("s.k.b", 2), ("s.k.c", 2)] {
        assert_eq!(counts.of(rest), builds, "{rest}");
    }
    assert_eq!(value(&report, "s.k.c"), 5);
}

#[test]
fn unchanged_output_cuts_off_its_readers() {
    let dir = test_dir("unchanged_output_cuts_off_its_readers");
    let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
    let build = |seed: u64| {
        let mut graph = Graph::new();
        add_value(&mut graph, SEED, seed);
        graph.add_node(parity_node("c.k.a", src_in(SEED), &counts)).unwrap();
        graph.add_node(sum_node("c.k.b", &[node_in("c.k.a")], &counts)).unwrap();
        graph
    };
    let executor = Executor::new(&pool, Some(&cache), 1);
    let graph = build(4);
    let first = executor.run(&graph, &graph.select_all()).unwrap();
    let graph = build(6);
    let second = executor.run(&graph, &graph.select_all()).unwrap();
    assert_eq!(counts.of("c.k.a"), 2, "the parity node rebuilds: its source changed");
    assert_eq!(counts.of("c.k.b"), 1, "its reader is not rebuilt");
    assert_eq!(outcome(&second, "c.k.a"), Outcome::CutOff);
    assert_eq!(outcome(&second, "c.k.b"), Outcome::Hit);
    assert_eq!(second.summary(), "built 0, from cache 1, cut off 1");
    let fp = |report: &RunReport, rest: &str| report.nodes()[&id(rest)].fingerprint;
    assert_ne!(fp(&first, "c.k.a"), fp(&second, "c.k.a"));
    assert_eq!(fp(&first, "c.k.b"), fp(&second, "c.k.b"));
}

/// A wide layered graph: `width` source readers, then layers each reading two nodes of the layer before.
fn layered(counts: &Counts, width: usize, layers: usize) -> Graph {
    let mut graph = Graph::new();
    for column in 0..width {
        let source = format!("test.v{column}");
        add_value(&mut graph, &source, column as u64);
        let node = sum_node(&format!("w.l0.c{column:02}"), &[src_in(&source)], counts);
        graph.add_node(node).unwrap();
    }
    for layer in 1..layers {
        for column in 0..width {
            let next = (column + 1) % width;
            let inputs = [
                node_in(&format!("w.l{}.c{column:02}", layer - 1)),
                node_in(&format!("w.l{}.c{next:02}", layer - 1)),
            ];
            let node = sum_node(&format!("w.l{layer}.c{column:02}"), &inputs, counts);
            graph.add_node(node).unwrap();
        }
    }
    graph
}

#[test]
fn one_and_four_workers_give_identical_results() {
    let (width, layers) = (8, 5);
    let run = |name: &str, workers: usize| {
        let dir = test_dir(name);
        let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
        let graph = layered(&counts, width, layers);
        let report = Executor::new(&pool, Some(&cache), workers)
            .run(&graph, &graph.select_all())
            .unwrap();
        assert_eq!(counts.total(), width * layers, "both runs are cold");
        let dirs = fs::read_dir(cache.by_item().dir())
            .unwrap()
            .collect::<Result<Vec<_>, _>>()
            .unwrap();
        assert_eq!(dirs.len(), width * layers);
        for d in dirs {
            assert_eq!(fs::read_dir(d.path()).unwrap().count(), 1);
        }
        report
    };
    let one = run("identical_one_worker", 1);
    let four = run("identical_four_workers", POOL_SIZE);
    assert_eq!(four.workers(), POOL_SIZE);
    assert_eq!(one.manifest().to_text(), four.manifest().to_text());
    assert_eq!(one.manifest().to_text().lines().count(), width * layers);
    for (id, result) in one.nodes() {
        assert_eq!(result.output, four.nodes()[id].output, "{id}");
    }
    let dir = test_dir("identical_no_cache");
    let graph = layered(&Counts::default(), width, layers);
    let cold = Executor::new(&pool(&dir), None, 3)
        .run(&graph, &graph.select_all())
        .unwrap();
    assert_eq!(cold.manifest(), one.manifest());
}
#[test]
fn selections_evaluate_their_nodes_and_inputs_only() {
    let dir = test_dir("selections_evaluate_their_nodes_and_inputs_only");
    let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
    let mut graph = Graph::new();
    add_value(&mut graph, SEED, 1);
    graph.add_node(sum_node("one.k.a", &[src_in(SEED)], &counts)).unwrap();
    graph
        .add_node(sum_node("one.k.b", &[node_in("two.k.c")], &counts))
        .unwrap();
    graph.add_node(sum_node("two.k.c", &[], &counts)).unwrap();
    graph.add_node(sum_node("two.k.d", &[], &counts)).unwrap();
    graph.add_node(sum_node("onex.k.e", &[], &counts)).unwrap();
    let executor = Executor::new(&pool, Some(&cache), 2);
    let ids = |report: &RunReport| report.nodes().keys().cloned().collect::<Vec<_>>();
    let only = executor
        .run(&graph, &graph.select_only(&format!("{TOOL}.one")).unwrap())
        .unwrap();
    assert_eq!(ids(&only), ["one.k.a", "one.k.b", "two.k.c"].map(id));
    let element = executor
        .run(&graph, &graph.select_element(&id("one.k.b")).unwrap())
        .unwrap();
    assert_eq!(ids(&element), ["one.k.b", "two.k.c"].map(id));
    assert_eq!(
        element.summary(),
        "built 0, from cache 2, cut off 0",
        "inputs that hit aren't rebuilt"
    );
    assert_eq!(counts.of("two.k.c"), 1);
    assert_eq!(counts.of("two.k.d") + counts.of("onex.k.e"), 0);
    let missing = graph.select_only(&format!("{TOOL}.three"));
    assert!(matches!(missing, Err(GraphError::EmptySelection(_))));
    assert!(matches!(graph.select_only("x..y"), Err(GraphError::BadId { .. })));
    let unknown = graph.select_element(&id("one.k.zz"));
    assert!(matches!(unknown, Err(GraphError::UnknownElement(_))));
}
#[test]
fn entries_and_pools_live_under_the_test_roots() {
    let dir = test_dir("entries_and_pools_live_under_the_test_roots");
    let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
    assert!(
        pool.path().starts_with(env!("CARGO_TARGET_TMPDIR")),
        "{}",
        pool.path().display()
    );
    let graph = diamond(&counts, SEED_VALUE);
    let report = Executor::new(&pool, Some(&cache), 2)
        .run(&graph, &graph.select_all())
        .unwrap();
    assert_eq!(cache.dir(), dir.join(CACHE_DIR).join(TOOL));
    let cache = cache.by_item();
    let mut names: Vec<String> = fs::read_dir(cache.dir())
        .unwrap()
        .map(|entry| entry.unwrap().file_name().into_string().unwrap())
        .collect();
    names.sort();
    let mut expected: Vec<String> = Vec::new();
    for (id, result) in report.nodes() {
        let path = cache.entry_path(id.as_str(), &result.fingerprint).unwrap();
        assert!(path.starts_with(dir.join(CACHE_DIR)), "{}", path.display());
        let folder = path.parent().unwrap();
        assert_eq!(fs::read_dir(folder).unwrap().count(), 1);
        assert!(path.is_file());
        expected.push(folder.file_name().unwrap().to_str().unwrap().to_owned());
    }
    expected.sort();
    assert_eq!(names, expected, "one entry per node, nothing else");
}

#[test]
fn reports_decode_outputs() {
    let dir = test_dir("reports_decode_outputs");
    let graph = diamond(&Counts::default(), SEED_VALUE);
    let report = Executor::new(&pool(&dir), None, 1)
        .run(&graph, &graph.select_all())
        .unwrap();
    assert!(report.decode::<u64>(&id("d.k.none")).is_none());
    assert_eq!(
        decode::<u64>(report.output(&id("d.k.a")).unwrap()).unwrap(),
        SEED_VALUE + 1
    );
}
