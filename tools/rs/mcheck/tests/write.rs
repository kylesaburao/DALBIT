//! The journal write through the binary: concurrent writers with one name, a trailing half-written line, refused
//! texts and usage errors, the writer's resolution, and each kind's line.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::thread;

use mcheck::error::{USAGE_EXIT, WRITTEN_EXIT};
use support::{int, journal, lines, run, test_dir};

/// Writers running at once, and the calls each makes.
const THREADS: usize = 8;
const CALLS: usize = 12;

#[test]
fn concurrent_writers_with_one_name_get_strictly_increasing_seqs_and_whole_lines() {
    let root = test_dir("concurrent");
    let handles: Vec<_> = (0..THREADS)
        .map(|thread| {
            let root = root.clone();
            thread::spawn(move || {
                for call in 0..CALLS {
                    let text = format!("thread {thread} call {call}");
                    let output = run(&root, &["note", "t1", &text, "--writer", "w"]);
                    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
                }
            })
        })
        .collect();
    for handle in handles {
        handle.join().unwrap();
    }
    let lines = lines(&root, "w");
    let file = journal(&root, "w");
    let physical = file.file_stem().unwrap().to_str().unwrap();
    assert_eq!(fs::read_dir(file.parent().unwrap()).unwrap().count(), 1);
    assert_eq!(lines.len(), THREADS * CALLS);
    for (index, line) in lines.iter().enumerate() {
        assert!(mcheck::json::is_object(line), "{line}");
        let seq = int(line, "seq");
        assert_eq!(seq, index as u64 + 1, "{line}");
        assert!(line.starts_with(&format!(
            "{{\"id\":\"{physical}:{seq}\",\"writer\":\"{physical}\",\"seq\":{seq},"
        )));
    }
}

#[test]
fn a_trailing_half_written_line_is_left_alone_and_the_new_line_starts_fresh() {
    let root = test_dir("partial");
    assert!(run(&root, &["note", "t", "first", "--writer", "w"]).status.success());
    let file = journal(&root, "w");
    let whole = fs::read_to_string(&file).unwrap();
    let partial = "{\"id\":\"w:5\",\"writer\":\"w\",\"se";
    fs::write(&file, format!("{whole}{partial}")).unwrap();
    let output = run(&root, &["note", "t", "after the cut", "--writer", "w"]);
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT));
    let lines = lines(&root, "w");
    assert_eq!(lines.len(), 3);
    assert_eq!(lines[1], partial);
    assert_eq!(int(&lines[2], "seq"), 2);
    assert!(lines[2].ends_with("\"text\":\"after the cut\"}"));
    let text = fs::read_to_string(journal(&root, "w")).unwrap();
    assert!(text.ends_with("}\n"));
}

#[test]
fn a_text_with_a_newline_is_refused_and_nothing_is_written() {
    let root = test_dir("newline");
    for args in [
        ["note", "t", "two\nlines", "--writer", "w"],
        ["block", "t", "cr\rhere", "--writer", "w"],
    ] {
        let output = run(&root, &args);
        assert_eq!(output.status.code(), Some(USAGE_EXIT));
        assert!(String::from_utf8_lossy(&output.stderr).contains("line break"));
    }
    let output = run(&root, &["start", "t", "--owner", "w", "--title", "a\nb"]);
    assert_eq!(output.status.code(), Some(USAGE_EXIT));
    assert!(!journal(&root, "w").exists());
}

#[test]
fn usage_errors_exit_two() {
    let root = test_dir("usage");
    for args in [
        vec![],
        vec!["launch", "t"],
        vec!["start", "t", "--title", "x"],
        vec!["step", "t", "build", "3/2"],
        vec!["step", "t", "build", "1/0"],
        vec!["done", "t", "maybe"],
        vec!["done", "t", "pass", "--sha", "main"],
        vec!["note", "bad task", "x"],
        vec!["note", "t", "x", "--writer", "a/b"],
        vec!["note", "t", "x", "--writer", "w", "--writer", "v"],
        vec!["start", "t", "--owner", "w", "--title", "x", "--expect", "0"],
        vec!["needs-user", "--clear", "w:1", "extra"],
    ] {
        let output = run(&root, &args);
        assert_eq!(output.status.code(), Some(USAGE_EXIT), "{args:?}");
    }
    assert!(!root.join("status").exists());
}

#[test]
fn the_writer_comes_from_the_flag_the_env_the_start_owner_or_anon() {
    let root = test_dir("writer");
    let start = [
        "start", "63/x", "--owner", "b4", "--title", "the x", "--expect", "40m", "--log", "run.log",
    ];
    assert_eq!(run(&root, &start).status.code(), Some(WRITTEN_EXIT));
    let started = &lines(&root, "b4")[0];
    assert!(started.contains("\"kind\":\"start\",\"owner\":\"b4\",\"title\":\"the x\",\"log\":\""));
    assert!(started.contains("/run.log\",\"expect_s\":2400,\"cwd\":\""));
    assert!(started.contains(",\"host_pid\":"));
    assert_eq!(
        run(&root, &["step", "63/x", "build", "2/5"]).status.code(),
        Some(WRITTEN_EXIT)
    );
    assert_eq!(
        run(&root, &["done", "63/x", "pass", "--sha", "00a901f6a"])
            .status
            .code(),
        Some(WRITTEN_EXIT)
    );
    let b4 = lines(&root, "b4");
    assert_eq!(b4.len(), 3);
    assert!(b4[1].ends_with("\"kind\":\"step\",\"stage\":\"build\",\"n\":2,\"total\":5}"));
    assert!(b4[2].ends_with("\"kind\":\"done\",\"result\":\"pass\",\"sha\":\"00a901f6a\"}"));
    assert_eq!(
        run(&root, &["note", "no-start", "hello"]).status.code(),
        Some(WRITTEN_EXIT)
    );
    assert_eq!(lines(&root, "anon").len(), 1);
    let output = support::command(&root, Some(&root), None, &["needs-user", "upload the decal"])
        .env(mcheck::call::WRITER_ENV, "main")
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT));
    let needs = &lines(&root, "main")[0];
    assert!(needs.contains("\"seq\":1,\"t\":"));
    let id = mcheck::json::plain_string_field(needs, "id").unwrap();
    assert!(needs.ends_with(&format!(
        "\"kind\":\"needs-user\",\"nid\":\"{id}\",\"text\":\"upload the decal\"}}"
    )));
    assert!(!needs.contains("\"task\""));
    for nid in [id, "main:1"] {
        let clear = ["needs-user", "--clear", nid, "--writer", "main"];
        assert_eq!(run(&root, &clear).status.code(), Some(WRITTEN_EXIT));
        assert!(
            lines(&root, "main")
                .last()
                .unwrap()
                .ends_with(&format!("\"kind\":\"needs-user-clear\",\"nid\":\"{nid}\"}}"))
        );
    }
}

#[test]
fn a_writer_with_a_dot_keeps_its_whole_name_and_dot_names_are_refused() {
    let root = test_dir("dotted");
    for writer in ["a", "a.b", "a.c", "A"] {
        let output = run(&root, &["note", "t", writer, "--writer", writer]);
        assert_eq!(output.status.code(), Some(WRITTEN_EXIT));
    }
    for writer in ["a", "a.b", "a.c", "A"] {
        let lines = lines(&root, writer);
        assert_eq!(lines.len(), 1, "{writer}");
        let path = journal(&root, writer);
        let physical = path.file_stem().unwrap().to_str().unwrap();
        assert!(physical.starts_with(&format!("{writer}-")));
        let writer = physical;
        assert!(lines[0].starts_with(&format!("{{\"id\":\"{writer}:1\",\"writer\":\"{writer}\",")));
    }
    for writer in [".", ".."] {
        let output = run(&root, &["note", "t", "x", "--writer", writer]);
        assert_eq!(output.status.code(), Some(USAGE_EXIT), "{writer}");
    }
}

#[test]
fn torn_final_newline_reserves_the_completed_event_id() {
    let root = test_dir("torn-lf");
    assert!(run(&root, &["note", "t", "first", "--writer", "w"]).status.success());
    let path = journal(&root, "w");
    let text = fs::read_to_string(&path).unwrap();
    fs::write(&path, text.trim_end()).unwrap();
    assert!(run(&root, &["done", "t", "pass", "--writer", "w"]).status.success());
    let events = lines(&root, "w");
    assert_eq!(events.len(), 2);
    assert_eq!(int(&events[0], "seq"), 1);
    assert_eq!(int(&events[1], "seq"), 2);
    assert!(events[1].contains("\"kind\":\"done\""));
}

#[test]
fn independent_roots_and_a_lost_file_get_distinct_names() {
    let writer = "x".repeat(mcheck::names::WRITER_MAX);
    let mut names = std::collections::BTreeSet::new();
    for name in ["new-a", "new-b"] {
        let root = test_dir(name);
        for _ in 0..2 {
            assert!(
                run(&root, &["note", "task", "hello", "--writer", &writer])
                    .status
                    .success()
            );
            let path = journal(&root, &writer);
            let physical = path.file_stem().unwrap().to_str().unwrap();
            assert!(mcheck::names::is_writer(physical));
            assert_eq!(physical.len(), mcheck::names::WRITER_MAX);
            assert!(names.insert(physical.to_owned()));
            fs::remove_file(path).unwrap();
        }
    }
}
