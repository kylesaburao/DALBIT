//! The executor's failures: a failed build stops its readers and every queued build, every running failure is returned in id order, a
//! panicking build is an error, corrupt cache entries are rebuilt and reported, and worker counts are checked.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::sync::{Arc, Barrier};

use graph::{BuildError, Executor, Graph, GraphError, RunWarning};
use support::{
    Counts, POOL_SIZE, SEED_VALUE, cache, diamond, failing_node, id, node_in, panicking_node, pool, sum_node, test_dir,
};

#[test]
fn a_failed_build_stops_its_readers_and_is_reported() {
    let dir = test_dir("a_failed_build_stops_its_readers");
    let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
    let mut graph = Graph::new();
    graph.add_node(failing_node("e.k.f", &counts, || {}, "boom")).unwrap();
    graph.add_node(sum_node("e.k.g", &[node_in("e.k.f")], &counts)).unwrap();
    let error = Executor::new(&pool, Some(&cache), 1)
        .run(&graph, &graph.select_all())
        .unwrap_err();
    let GraphError::Build(errors) = error else {
        panic!("{error}")
    };
    assert_eq!(errors, vec![(id("e.k.f"), BuildError::failed("boom"))]);
    assert_eq!(counts.of("e.k.g"), 0);
    assert!(pool.probe_held().unwrap().is_empty(), "every slot released");
}

#[test]
fn queued_builds_never_start_after_a_failure() {
    let dir = test_dir("queued_builds_never_start_after_a_failure");
    let (pool, counts) = (pool(&dir), Counts::default());
    let mut graph = Graph::new();
    graph.add_node(failing_node("e.k.a", &counts, || {}, "boom")).unwrap();
    for rest in ["e.k.b", "e.k.c", "e.k.d"] {
        graph.add_node(sum_node(rest, &[], &counts)).unwrap();
    }
    let error = Executor::new(&pool, None, 1)
        .run(&graph, &graph.select_all())
        .unwrap_err();
    let GraphError::Build(errors) = error else {
        panic!("{error}")
    };
    assert_eq!(errors, vec![(id("e.k.a"), BuildError::failed("boom"))]);
    assert_eq!(counts.total(), 1, "only the failing build ran");
}

#[test]
fn running_failures_all_return_in_id_order() {
    let dir = test_dir("running_failures_all_return_in_id_order");
    let (pool, counts) = (pool(&dir), Counts::default());
    // Both failing builds wait for each other, so both are running when the first fails.
    let barrier = Arc::new(Barrier::new(2));
    let mut graph = Graph::new();
    for (rest, reason) in [("e.k.z", "second"), ("e.k.y", "first")] {
        let barrier = Arc::clone(&barrier);
        let node = failing_node(
            rest,
            &counts,
            move || {
                barrier.wait();
            },
            reason,
        );
        graph.add_node(node).unwrap();
    }
    graph.add_node(sum_node("e.k.x", &[node_in("e.k.y")], &counts)).unwrap();
    graph
        .add_node(panicking_node("e.k.w", vec![node_in("e.k.x")], "never runs"))
        .unwrap();
    let error = Executor::new(&pool, None, 2)
        .run(&graph, &graph.select_all())
        .unwrap_err();
    let GraphError::Build(errors) = error else {
        panic!("{error}")
    };
    let expected = vec![
        (id("e.k.y"), BuildError::failed("first")),
        (id("e.k.z"), BuildError::failed("second")),
    ];
    assert_eq!(errors, expected);
    assert_eq!(counts.of("e.k.x"), 0);
}

#[test]
fn a_panicking_build_is_an_error() {
    let dir = test_dir("a_panicking_build_is_an_error");
    let mut graph = Graph::new();
    graph
        .add_node(panicking_node("e.k.p", Vec::new(), "deliberate"))
        .unwrap();
    let error = Executor::new(&pool(&dir), None, 1)
        .run(&graph, &graph.select_all())
        .unwrap_err();
    let GraphError::Build(errors) = error else {
        panic!("{error}")
    };
    assert_eq!(
        errors,
        vec![(id("e.k.p"), BuildError::Panicked("deliberate".to_owned()))]
    );
}

#[test]
fn corrupt_entries_are_rebuilt_and_reported() {
    let dir = test_dir("corrupt_entries_are_rebuilt_and_reported");
    let (pool, cache, counts) = (pool(&dir), cache(&dir), Counts::default());
    let graph = diamond(&counts, SEED_VALUE);
    let executor = Executor::new(&pool, Some(&cache), 1);
    let first = executor.run(&graph, &graph.select_all()).unwrap();
    let fingerprint = first.nodes()[&id("d.k.b")].fingerprint;
    let path = cache.by_item().entry_path(id("d.k.b").as_str(), &fingerprint).unwrap();
    fs::write(&path, b"garbage").unwrap();
    let second = executor.run(&graph, &graph.select_all()).unwrap();
    assert_eq!(counts.of("d.k.b"), 2);
    let warned: Vec<_> = second.warnings().iter().map(ToString::to_string).collect();
    assert!(
        matches!(second.warnings(), [RunWarning::Cache { node, .. }] if *node == id("d.k.b")),
        "{warned:?}"
    );
    assert_eq!(second.manifest(), first.manifest());
}

#[test]
fn worker_counts_are_checked() {
    let dir = test_dir("worker_counts_are_checked");
    let (pool, counts) = (pool(&dir), Counts::default());
    let graph = diamond(&counts, SEED_VALUE);
    let report = Executor::new(&pool, None, POOL_SIZE * 2)
        .run(&graph, &graph.select_all())
        .unwrap();
    assert_eq!(report.workers(), POOL_SIZE);
    let clamped = RunWarning::WorkersClamped {
        asked: POOL_SIZE * 2,
        used: POOL_SIZE,
    };
    assert_eq!(report.warnings(), [clamped]);
    let none = Executor::new(&pool, None, 0).run(&graph, &graph.select_all());
    assert!(matches!(none, Err(GraphError::NoWorkers { .. })));
    assert!(pool.probe_held().unwrap().is_empty(), "every slot released");
}
