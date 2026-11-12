//! The cache on a fixture repo with the real tools: an incremental run prints what a `--full` run prints, cold and
//! warm; a warm run on an unchanged tree runs no tool; a changed dependency re-analyzes exactly its dependents; and
//! `--rebaseline` then the gate measure once.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use support::{FILES, Recorder, fixture, run_gate, tools_present, write};

/// Skips a test (with a line saying so) when the tools aren't installed.
macro_rules! need_tools {
    () => {
        if !tools_present() {
            eprintln!("SKIP: luau-lsp, rojo, selene, stylua or git is not installed");
            return;
        }
    };
}

fn analyzed_names(recorder: &Recorder) -> Vec<String> {
    recorder
        .analyzed()
        .iter()
        .map(|f| {
            f.rsplit('/')
                .take(2)
                .collect::<Vec<_>>()
                .into_iter()
                .rev()
                .collect::<Vec<_>>()
                .join("/")
        })
        .collect()
}

#[test]
fn incremental_prints_what_full_prints() {
    need_tools!();
    let repo = fixture("parity");
    let full = run_gate(&repo, &["--full"], &Recorder::default());
    let cold = Recorder::default();
    let first = run_gate(&repo, &[], &cold);
    let warm = Recorder::default();
    let second = run_gate(&repo, &[], &warm);
    assert_eq!(first.stdout, full.stdout);
    assert_eq!(second.stdout, full.stdout);
    assert_eq!((first.code, second.code), (full.code, full.code));
    assert_eq!(full.stderr, "");
    assert_eq!(first.stderr, "");
    assert_eq!(second.stderr, "");
    assert!(full.stdout.starts_with("7 files in scope\n"), "{}", full.stdout);
    assert!(full.stdout.contains("FAIL new studio/src/User.luau"), "{}", full.stdout);
    assert!(!cold.analyzed().is_empty());
    assert_eq!(warm.analyzed(), Vec::<String>::new(), "a warm run analyzes nothing");
    assert_eq!(
        (warm.runs_of("selene"), warm.runs_of("stylua")),
        (0, 0),
        "a warm run lints nothing"
    );
}

#[test]
fn a_changed_dependency_reanalyzes_its_dependents() {
    need_tools!();
    let repo = fixture("dependents");
    let warmup = run_gate(
        &repo,
        &["--dump-analyze", repo.join("before.json").to_str().unwrap()],
        &Recorder::default(),
    );
    assert_eq!(warmup.code, 0, "{}{}", warmup.stdout, warmup.stderr);
    write(&repo, FILES[0].0, "--!strict\nreturn { x = \"text\" }\n");
    let after = Recorder::default();
    let incremental = run_gate(
        &repo,
        &["--dump-analyze", repo.join("incremental.json").to_str().unwrap()],
        &after,
    );
    let full = run_gate(
        &repo,
        &["--full", "--dump-analyze", repo.join("full.json").to_str().unwrap()],
        &Recorder::default(),
    );
    let read = |name: &str| std::fs::read_to_string(repo.join(name)).unwrap();
    assert_eq!(read("incremental.json"), read("full.json"));
    assert_ne!(
        read("before.json"),
        read("full.json"),
        "the type change moves a dependent's count"
    );
    assert_eq!(
        incremental.stdout.replace("incremental.json", "x"),
        full.stdout.replace("full.json", "x")
    );
    // Types changed: its dependents through a name (User), through a chain (Chain) and through a string require
    // (Str) are analyzed again with it; Lone and Dyn (a computed require luau-lsp can't resolve) are not.
    assert_eq!(
        analyzed_names(&after),
        ["src/Chain.luau", "src/Str.luau", "src/Types.luau", "src/User.luau"]
    );
}

#[test]
fn rebaseline_then_the_gate_measure_once() {
    need_tools!();
    let repo = fixture("onepass");
    let first = Recorder::default();
    let rebaseline = run_gate(&repo, &["--rebaseline"], &first);
    assert!(!first.analyzed().is_empty());
    let second = Recorder::default();
    let gate = run_gate(&repo, &[], &second);
    assert_eq!(second.analyzed(), Vec::<String>::new());
    assert_eq!((second.runs_of("selene"), second.runs_of("stylua")), (0, 0));
    assert_eq!(
        rebaseline.code, 1,
        "new files carry debt, so nothing is written: {}",
        rebaseline.stdout
    );
    assert!(rebaseline.stdout.contains("NOT written"));
    assert_eq!(gate.code, 1);
}

#[test]
fn per_file_analyzes_every_file_and_agrees() {
    need_tools!();
    let repo = fixture("perfile");
    let batched = run_gate(
        &repo,
        &["--dump-analyze", repo.join("batched.json").to_str().unwrap()],
        &Recorder::default(),
    );
    let recorder = Recorder::default();
    let per_file = run_gate(
        &repo,
        &[
            "--per-file",
            "--dump-analyze",
            repo.join("perfile.json").to_str().unwrap(),
        ],
        &recorder,
    );
    assert_eq!((batched.code, per_file.code), (0, 0));
    let read = |name: &str| std::fs::read_to_string(repo.join(name)).unwrap();
    assert_eq!(read("batched.json"), read("perfile.json"));
    assert_eq!(
        recorder.analyzed().len(),
        7,
        "every path alone, the mirror and its real file each once"
    );
}

/// Runs the real tools, except that every luau-lsp analyze run crashes (SIGSEGV).
struct CrashingAnalyze;

impl gate::proc::Runner for CrashingAnalyze {
    fn run(
        &self,
        cmd: &[String],
        cwd: &std::path::Path,
        timeout: std::time::Duration,
    ) -> Result<gate::proc::Outcome, gate::error::GateError> {
        if cmd[0] == "luau-lsp" && cmd.get(1).is_some_and(|a| a == "analyze") {
            return Ok(gate::proc::Outcome::Done(gate::proc::Completed {
                code: -11,
                stdout: String::new(),
                stderr: String::new(),
            }));
        }
        gate::proc::System.run(cmd, cwd, timeout)
    }
}

#[test]
fn a_failed_luau_lsp_run_fails_the_gate_and_writes_nothing() {
    need_tools!();
    let repo = fixture("crashed");
    let scope = Some(vec![FILES[0].0.to_owned()]);
    let (out, stdout, _) = gate::out::Out::buffers();
    let recorded = support::gate(&repo, &Recorder::default(), &out, scope.clone())
        .run(true, false, false)
        .unwrap();
    assert_eq!(recorded, 0, "{}", gate::out::text(&stdout));
    let baseline = repo.join(gate::baseline::BASELINE);
    let before = std::fs::read(&baseline).unwrap();
    for rebaseline in [false, true] {
        let (out, stdout, _) = gate::out::Out::buffers();
        let mut run = support::gate(&repo, &CrashingAnalyze, &out, scope.clone());
        run.settings.full = true;
        let code = run.run(rebaseline, false, false).unwrap();
        let printed = gate::out::text(&stdout);
        assert_eq!(code, 1, "{printed}");
        let want = format!(
            "FAIL analyze {}: luau-lsp failed: exited -11 (its baseline is kept)",
            FILES[0].0
        );
        assert!(printed.contains(&want), "{printed}");
        assert_eq!(std::fs::read(&baseline).unwrap(), before, "the baseline is untouched");
    }
}
