//! `code_quality merge-baseline-lower` on fixture baselines in a temp folder (never the real baseline), ported from
//! tools/gate/tests/merge_baseline_lower_test.py: a merge that keeps a higher count, loses strict, prefers too-complex
//! over a number, drops a one-sided entry or writes a format the gate doesn't (the output is compared with the gate's
//! own baseline writer on the expected records) fails; so does a wrong argument count that isn't refused, and an
//! entry lacking a key on both sides that is written.

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

use gate::baseline::render_to;
use gate::merge::{SUBCOMMAND, main, merge};
use gate::out::{Out, text};
use gate::py::json::{Value, dumps};
use gate::record::{ANALYZE, KEYS, LITERALS, STRICT, STYLUA_HUNKS, TOO_COMPLEX};

/// A baseline entry: strict as given, every count 0 but the ones named.
fn entry(strict: bool, counts: &[(&str, Value)]) -> Value {
    Value::Object(
        KEYS.iter()
            .map(|key| {
                let value = if *key == STRICT {
                    Value::Bool(strict)
                } else {
                    counts
                        .iter()
                        .find(|(k, _)| k == key)
                        .map_or(Value::Int(0), |(_, v)| v.clone())
                };
                ((*key).to_owned(), value)
            })
            .collect(),
    )
}

fn n(count: i128) -> Value {
    Value::Int(count)
}

fn folder(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("gate-merge").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn write_side(path: &Path, entries: &[(&str, Value)]) {
    let object = Value::Object(entries.iter().map(|(p, e)| ((*p).to_owned(), e.clone())).collect());
    fs::write(path, dumps(&object)).unwrap();
}

/// Runs the subcommand with `args`: (exit code, stdout).
fn run(args: &[&str]) -> (i32, String) {
    let (out, stdout, _) = Out::buffers();
    let args: Vec<String> = args.iter().map(|a| (*a).to_owned()).collect();
    let code = main(&args, &out).unwrap();
    (code, text(&stdout))
}

#[test]
fn lower_per_entry_in_the_gates_format() {
    let dir = folder("lower");
    let (ours, theirs, out) = (dir.join("ours.json"), dir.join("theirs.json"), dir.join("out.json"));
    write_side(
        &ours,
        &[
            (
                "studio/a.luau",
                entry(false, &[(LITERALS, n(3)), (ANALYZE, n(2)), (STYLUA_HUNKS, n(9))]),
            ),
            (
                "studio/b.luau",
                entry(true, &[(ANALYZE, Value::Str(TOO_COMPLEX.into()))]),
            ),
            ("studio/only_ours.luau", entry(true, &[])),
        ],
    );
    write_side(
        &theirs,
        &[
            (
                "studio/a.luau",
                entry(true, &[(LITERALS, n(5)), (ANALYZE, n(1)), (STYLUA_HUNKS, n(9))]),
            ),
            ("studio/b.luau", entry(true, &[(ANALYZE, n(4))])),
            ("studio/only_theirs.luau", entry(false, &[(LITERALS, n(2))])),
        ],
    );
    let want = vec![
        (
            "studio/a.luau".to_owned(),
            entry(true, &[(LITERALS, n(3)), (ANALYZE, n(1)), (STYLUA_HUNKS, n(9))]),
        ),
        ("studio/b.luau".to_owned(), entry(true, &[(ANALYZE, n(4))])),
        ("studio/only_ours.luau".to_owned(), entry(true, &[])),
        ("studio/only_theirs.luau".to_owned(), entry(false, &[(LITERALS, n(2))])),
    ];
    let (code, printed) = run(&[ours.to_str().unwrap(), theirs.to_str().unwrap(), out.to_str().unwrap()]);
    assert_eq!(code, 0, "{printed}");
    assert_eq!(
        printed,
        format!("wrote {}: 4 entries, 2 taken lower than ours\n", out.display())
    );
    let mut expected = Vec::new();
    render_to(&want, &mut expected).unwrap();
    assert_eq!(fs::read(&out).unwrap(), expected);
}

#[test]
fn a_wrong_argument_count_is_refused() {
    let (code, printed) = run(&["ours.json"]);
    assert_eq!(code, 2);
    assert!(
        printed.starts_with("usage: code_quality merge-baseline-lower"),
        "{printed}"
    );
}

#[test]
fn an_entry_lacking_a_key_on_both_sides_writes_nothing() {
    let dir = folder("missing");
    let (ours, theirs, out) = (dir.join("ours.json"), dir.join("theirs.json"), dir.join("out.json"));
    let partial = Value::Object(vec![(STRICT.to_owned(), Value::Bool(true))]);
    write_side(&ours, &[("studio/a.luau", partial.clone())]);
    write_side(&theirs, &[("studio/a.luau", partial)]);
    let (code, printed) = run(&[ours.to_str().unwrap(), theirs.to_str().unwrap(), out.to_str().unwrap()]);
    assert_eq!(code, 1);
    assert!(
        printed.starts_with("FAIL 1 entries lack a key on both sides (first: studio/a.luau)"),
        "{printed}"
    );
    assert!(!out.exists());
}

#[test]
fn help_gives_the_git_stage_commands() {
    let (code, printed) = run(&["--help"]);
    assert_eq!(code, 0);
    assert!(
        printed.contains("git show :2:studio/gates/code_quality_baseline.json"),
        "{printed}"
    );
    assert!(
        printed.contains("git show :3:studio/gates/code_quality_baseline.json"),
        "{printed}"
    );
}

#[test]
fn the_binary_dispatches_the_subcommand() {
    let (out, stdout, _) = Out::buffers();
    let settings = gate::run::Settings {
        repo: PathBuf::from("/nonexistent"),
        pool_path: PathBuf::from("/nonexistent/pool.lock"),
        pool_size: Some(1),
        inherited: 0,
        full: false,
        scope: None,
    };
    let argv = [SUBCOMMAND.to_owned()];
    let code = gate::main_with("code_quality", &argv, settings, &gate::proc::System, &out);
    assert_eq!(code, 2);
    assert!(text(&stdout).starts_with("usage: code_quality merge-baseline-lower"));
    assert!(merge(&vec![], &vec![]).unwrap().is_empty());
}
