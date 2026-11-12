//! studio/gates/tests/code_quality_crash_test.py's cases, ported: a crashed or failed luau-lsp or selene run fails
//! instead of reading as zero diagnostics, a normal run with diagnostics reads as counts, and a failed luau-lsp run
//! fails the gate and keeps `--rebaseline` from writing. The tools never run: stubs answer as luau-lsp 1.70.1 and
//! selene do.

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::Path;
use std::time::Duration;

use gate::analyze::{Analyzer, FreeSlots, Target};
use gate::error::GateError;
use gate::lint::selene;
use gate::out::{Out, text};
use gate::proc::{Completed, Outcome, Runner};
use gate::record::Analyzed;

const PATH: &str = "studio/a/A.luau";
const ABS: &str = "/repo/studio/a/A.luau";
const OTHER: (&str, &str) = ("studio/a/B.luau", "/repo/studio/a/B.luau");
const INFO: &str = "[INFO] Loading definitions file: @roblox";
const WARN: &str = "[WARN] client does not allow didChangeWatchedFiles registration";
const DEFS_ERROR: &str = "[ERROR] Failed to read definitions file /x.d.luau. Extended types will not be provided";
const SIGSEGV: i32 = -11;
const SIGKILL: i32 = -9;

fn diagnostics() -> Vec<String> {
    vec![
        format!("{PATH}:2:1-21: (W0) TypeError: Expected this to be 'number'"),
        format!("{PATH}:2:7-7: (W0) LocalUnused: x"),
    ]
}

/// Every command gets this finished run (Python's `done`), or per file when `by_file` is set: a batch crashes.
struct Stub {
    run: Completed,
    by_file: BTreeMap<String, Completed>,
}

fn done(stdout: &[String], stderr: &[&str], code: i32) -> Completed {
    Completed {
        code,
        stdout: stdout.join("\n"),
        stderr: stderr.join("\n"),
    }
}

impl Runner for Stub {
    fn run(&self, cmd: &[String], _cwd: &Path, _timeout: Duration) -> Result<Outcome, GateError> {
        if self.by_file.is_empty() {
            return Ok(Outcome::Done(self.run.clone()));
        }
        if cmd.iter().any(|part| part.contains("MoonlightAnalyzeEnd")) {
            return Ok(Outcome::Done(done(&[], &[], SIGSEGV)));
        }
        Ok(Outcome::Done(self.by_file[cmd.last().unwrap()].clone()))
    }
}

fn stub(run: Completed) -> Stub {
    Stub {
        run,
        by_file: BTreeMap::new(),
    }
}

fn analyze(runner: &Stub) -> Analyzed {
    let out = Out::buffers().0;
    let an = Analyzer {
        repo: Path::new("/repo"),
        cwd: Path::new("/"),
        runner,
        slots: &FreeSlots,
        out: &out,
    };
    let target = Target {
        path: PATH.into(),
        absolute: ABS.into(),
    };
    an.file(&target, "sm.json").unwrap()
}

#[test]
fn luau_lsp_runs() {
    assert_eq!(
        analyze(&stub(done(&diagnostics(), &[INFO, WARN], 0))),
        Analyzed::Count(2)
    );
    assert_eq!(analyze(&stub(done(&[], &[INFO, WARN], 0))), Analyzed::Count(0));
    let missing = "Cannot get /repo/studio/a/A.luau: path does not exist";
    assert!(analyze(&stub(done(&[], &[INFO, missing], 1))).is_failed());
    assert!(analyze(&stub(done(&diagnostics()[..1], &[INFO], SIGSEGV))).is_failed());
    assert!(analyze(&stub(done(&diagnostics(), &[INFO, DEFS_ERROR], 0))).is_failed());
}

#[test]
fn a_crashed_batch_reruns_each_file() {
    let runner = Stub {
        run: done(&[], &[], 0),
        by_file: BTreeMap::from([
            (ABS.to_owned(), done(&diagnostics(), &[INFO], 0)),
            (OTHER.1.to_owned(), done(&[], &[], SIGSEGV)),
        ]),
    };
    let (out, stdout, _) = Out::buffers();
    let an = Analyzer {
        repo: Path::new("/repo"),
        cwd: Path::new("/"),
        runner: &runner,
        slots: &FreeSlots,
        out: &out,
    };
    let targets = [
        Target {
            path: PATH.into(),
            absolute: ABS.into(),
        },
        Target {
            path: OTHER.0.into(),
            absolute: OTHER.1.into(),
        },
    ];
    let sentinels: Vec<String> = (0..2).map(|i| format!("/tmp/MoonlightAnalyzeEnd{i}.luau")).collect();
    let records = an.batch(&targets, "sm.json", &sentinels).unwrap();
    assert_eq!(records[ABS], Analyzed::Count(2));
    assert!(records[OTHER.1].is_failed());
    assert_eq!(
        text(&stdout),
        format!(
            "NOTE analyze batch of 2 files from {PATH} analyzed file by file: the luau-lsp run failed (exited {SIGSEGV})\n"
        )
    );
}

fn selene_line(severity: &str) -> String {
    format!(
        r#"{{"type": "Diagnostic", "severity": "{severity}", "code": "unused_variable", "message": "x", "primary_label": {{"filename": "{ABS}", "span": {{"start_line": 0}}}}}}"#
    )
}

fn selene_run(stdout: &[String], stderr: &[&str], code: i32) -> ([u64; 2], Vec<String>) {
    let run = selene::parse(&[ABS.to_owned()], &done(stdout, stderr, code)).unwrap();
    (run.counts[ABS], run.failures)
}

#[test]
fn selene_runs() {
    assert_eq!(
        selene_run(&[selene_line("Error"), selene_line("Warning")], &[], 1),
        ([1, 1], vec![])
    );
    assert_eq!(selene_run(&[], &[], 0), ([0, 0], vec![]));
    assert!(
        !selene_run(&[], &["ERROR: Couldn't read config file: No such file"], 1)
            .1
            .is_empty()
    );
    assert!(!selene_run(&[], &[], 1).1.is_empty());
    assert!(!selene_run(&["thread 'main' panicked".to_owned()], &[], 1).1.is_empty());
    assert!(!selene_run(&[selene_line("Warning")], &[], SIGKILL).1.is_empty());
}
