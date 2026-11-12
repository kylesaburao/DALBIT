//! The cache on a fixture repo with the real tools: an incremental run prints what a `--full` run prints, cold and
//! warm; a warm run on an unchanged tree runs no tool; a changed dependency re-analyzes exactly its dependents; an
//! instance added to the sourcemap re-analyzes exactly the targets that name it; a `.robloxrc` re-analyzes only the
//! targets below it; an instance path two siblings share, or a name with a `/`, analyzes every file; a target
//! requiring through an alias is analyzed every run; and `--rebaseline` then the gate measure once.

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
fn a_sourcemap_change_reanalyzes_only_the_targets_that_name_it() {
    need_tools!();
    let repo = fixture("view");
    let first = run_gate(&repo, &[], &Recorder::default());
    // Untracked, so out of scope: each only adds an instance to the sourcemap.
    write(&repo, "studio/src/Unrelated.luau", "--!strict\nreturn 1\n");
    let unrelated = Recorder::default();
    let second = run_gate(&repo, &[], &unrelated);
    assert_eq!(second.stdout, first.stdout);
    assert_eq!(
        analyzed_names(&unrelated),
        Vec::<String>::new(),
        "an instance no target names keeps every entry"
    );
    // A second instance named Types, in a new folder (so no instance path is shared): User and Str require that
    // name, Chain requires User, and Dyn names it in a string its computed require never reads (so only its view
    // holds it); Types, Lone and the mirror don't name it.
    write(&repo, "studio/src/Sub/Types.luau", "--!strict\nreturn 1\n");
    let named = Recorder::default();
    let third = run_gate(&repo, &[], &named);
    let full = run_gate(&repo, &["--full"], &Recorder::default());
    assert_eq!(third.stdout, full.stdout);
    assert_eq!(
        analyzed_names(&named),
        ["src/Chain.luau", "src/Dyn.luau", "src/Str.luau", "src/User.luau"]
    );
}

#[test]
fn a_robloxrc_reanalyzes_only_the_targets_below_it() {
    need_tools!();
    let repo = fixture("robloxrc");
    run_gate(&repo, &[], &Recorder::default());
    // Above no file any target loads: nothing moves.
    write(&repo, "studio/gates/.robloxrc", "{\"languageMode\": \"strict\"}\n");
    let elsewhere = Recorder::default();
    run_gate(&repo, &[], &elsewhere);
    assert_eq!(analyzed_names(&elsewhere), Vec::<String>::new());
    // Above every target's files, with no .luaurc beside it: luau-lsp reads it, so every target is analyzed again.
    write(&repo, "studio/src/.robloxrc", "{\"languageMode\": \"strict\"}\n");
    let below = Recorder::default();
    let incremental = run_gate(&repo, &[], &below);
    let full = run_gate(&repo, &["--full"], &Recorder::default());
    assert_eq!(incremental.stdout, full.stdout);
    assert!(
        analyzed_names(&below).contains(&"src/Lone.luau".to_owned()),
        "{:?}",
        analyzed_names(&below)
    );
}

/// Runs the gate with `--dump-analyze <repo>/<name>` (and `extra` arguments) and returns the dump's text.
fn dump(repo: &std::path::Path, name: &str, extra: &[&str], runner: &Recorder) -> String {
    let out = repo.join(name);
    let mut argv = extra.to_vec();
    argv.extend(["--dump-analyze", out.to_str().unwrap()]);
    let ran = run_gate(repo, &argv, runner);
    assert_eq!(ran.code, 0, "{}{}", ran.stdout, ran.stderr);
    std::fs::read_to_string(out).unwrap()
}

#[test]
fn a_shared_instance_path_analyzes_every_file() {
    need_tools!();
    let repo = fixture("shadow");
    let before = dump(&repo, "before.json", &[], &Recorder::default());
    // A Script beside the module Types: Rojo lists Types.luau first, so luau-lsp reads the Script's file for the path
    // game/ReplicatedStorage/Src/Types, under Types' own name. Untracked: it only adds an instance.
    write(&repo, "studio/src/Types.server.luau", "local a = 1\nlocal b = 2\n");
    let added = Recorder::default();
    let incremental = dump(&repo, "inc1.json", &[], &added);
    let full = dump(&repo, "full1.json", &["--full"], &Recorder::default());
    assert_eq!(incremental, full);
    assert_ne!(before, full, "the Script's lints are charged to Types");
    assert!(
        analyzed_names(&added).contains(&"src/Lone.luau".to_owned()),
        "every file is analyzed: {:?}",
        analyzed_names(&added)
    );
    // The Script's content edited: no closure holds it, so only analyzing everything sees it.
    write(
        &repo,
        "studio/src/Types.server.luau",
        "local a = 1\nlocal b = 2\nlocal c = 3\n",
    );
    let incremental = dump(&repo, "inc2.json", &[], &Recorder::default());
    let edited = dump(&repo, "full2.json", &["--full"], &Recorder::default());
    assert_eq!(incremental, edited);
    assert_ne!(full, edited, "the edit moves Types' count");
}

#[test]
fn a_name_with_a_slash_analyzes_every_file() {
    need_tools!();
    let repo = fixture("slash");
    let before = dump(&repo, "before.json", &[], &Recorder::default());
    // A project node named "Src/Types" joins to the same path as the module Types in the folder Src; Rojo lists it
    // after Src, so luau-lsp reads Ghost's file for game/ReplicatedStorage/Src/Types, under Types' own name.
    write(
        &repo,
        "studio/other/Ghost.luau",
        "local unused = 1\nlocal alsoUnused = 2\nreturn 0\n",
    );
    let project = std::fs::read_to_string(repo.join("default.project.json")).unwrap();
    let ghost = r#""Src/Types": {"$path": "studio/other/Ghost.luau"}, "Src": "#;
    write(&repo, "default.project.json", &project.replacen(r#""Src": "#, ghost, 1));
    let incremental = dump(&repo, "inc.json", &[], &Recorder::default());
    let full = dump(&repo, "full.json", &["--full"], &Recorder::default());
    assert_eq!(incremental, full);
    assert_ne!(before, full, "Ghost's lints are charged to Types");
}

#[test]
fn a_target_requiring_through_an_alias_has_no_key() {
    need_tools!();
    let repo = fixture("alias");
    // An alias to a folder Rojo doesn't serve: no closure holds its files.
    write(&repo, ".luaurc", "{\"aliases\": {\"ext\": \"./ext\"}}\n");
    write(&repo, "ext/Lib.luau", "--!strict\nreturn { x = 1 }\n");
    write(
        &repo,
        "studio/src/Lone.luau",
        "--!strict\nlocal L = require(\"@ext/Lib\")\nlocal n: number = L.x\nreturn n\n",
    );
    let before = dump(&repo, "before.json", &[], &Recorder::default());
    write(&repo, "ext/Lib.luau", "--!strict\nreturn { x = \"s\" }\n");
    let edited = Recorder::default();
    let incremental = dump(&repo, "inc.json", &[], &edited);
    let full = dump(&repo, "full.json", &["--full"], &Recorder::default());
    assert_eq!(incremental, full);
    assert_ne!(before, full, "the aliased module's type moves Lone's count");
    assert_eq!(analyzed_names(&edited), ["src/Lone.luau"]);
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
