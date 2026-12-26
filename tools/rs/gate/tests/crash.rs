//! A crashed or failed luau-lsp, selene or StyLua run fails instead of reading as zero diagnostics.
//! Stubs also exercise ordinary diagnostics and lint memo reuse.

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

fn diff(path: &str) -> String {
    format!(
        r#"{{"file":"{path}","mismatches":[{{"expected":"x = 1","expected_end_line":0,"expected_start_line":0,"original":"x=1","original_end_line":0,"original_start_line":0}}]}}"#
    )
}

fn parse_error(path: &str) -> String {
    format!(r#"[{{"type":"parse_error","filename":"{path}","message":"unexpected ]","location":{{"start_line":2}}}}]"#)
}

#[test]
fn stylua_file_mode() {
    use gate::lint::stylua::parse;
    let paths = [PATH.into(), OTHER.0.into()];
    let clean = parse(&paths, &done(&[], &[], 0)).unwrap();
    assert_eq!(clean.hunks[PATH], 0);
    assert!(clean.unparsed.is_empty());

    let error = parse_error(OTHER.0);
    let mixed = parse(&paths, &done(&[diff(PATH)], &[&error], 1)).unwrap();
    assert_eq!(mixed.hunks[PATH], 1);
    assert_eq!(mixed.unparsed[OTHER.0], "stylua: unexpected ] at line 2");
    let both = format!("{}{error}", parse_error(PATH));
    assert_eq!(parse(&paths, &done(&[], &[&both], 0)).unwrap().unparsed.len(), 2);
}

#[derive(Default)]
struct Memo(std::sync::Mutex<BTreeMap<String, gate::lint::LintCounts>>);

impl gate::lint::LintMemo for Memo {
    fn recall(&self, _: &[String]) -> BTreeMap<String, gate::lint::LintCounts> {
        self.0.lock().unwrap().clone()
    }

    fn keep(&self, path: &str, counts: gate::lint::LintCounts) {
        self.0.lock().unwrap().insert(path.into(), counts);
    }
}

struct Formatter(Outcome);

impl Runner for Formatter {
    fn run(&self, cmd: &[String], _: &Path, _: Duration) -> Result<Outcome, GateError> {
        assert!(cmd.ends_with(&[PATH.into(), OTHER.0.into()]));
        match cmd[0].as_str() {
            selene::SELENE_TOOL => Ok(Outcome::Done(done(&[], &[], 0))),
            gate::lint::stylua::STYLUA_TOOL => Ok(self.0.clone()),
            _ => unreachable!(),
        }
    }
}

#[test]
fn failed_formatter_keeps_neither_dirty_path() {
    use gate::lint::lint;
    let paths = [PATH.into(), OTHER.0.into()];
    let repo = Path::new("/repo");
    let memo = Memo::default();
    let failed = [
        done(&[], &[], SIGKILL),
        done(&[diff(PATH)], &[], SIGSEGV),
        done(&[diff(PATH)], &[], 2),
        done(&[diff(PATH)], &[], 0),
        done(&[], &[], 1),
        done(&[], &[&parse_error(PATH)], 1),
        done(&[diff(PATH), "{".into()], &[], 1),
        done(&[diff(PATH)], &["[{"], 1),
        done(&[diff(PATH)], &[&parse_error("unknown")], 1),
        done(&[diff("unknown")], &[], 1),
        done(&[diff(PATH), diff(PATH)], &[], 1),
        done(&[diff(PATH)], &[&parse_error(PATH)], 1),
        done(&["{}".into()], &[], 0),
        done(&[], &["[]"], 0),
        done(&[], &["[{}]"], 0),
        done(&[format!(r#"{{"file":"{PATH}","mismatches":"x"}}"#)], &[], 1),
        done(&[format!(r#"{{"file":"{PATH}","mismatches":[{{}}]}}"#)], &[], 1),
    ];
    for outcome in failed.into_iter().map(Outcome::Done).chain([Outcome::TimedOut]) {
        assert!(
            lint(&Formatter(outcome.clone()), repo, &paths, &memo).is_err(),
            "{outcome:?}"
        );
        assert!(memo.0.lock().unwrap().is_empty());
    }
    let healthy = Formatter(Outcome::Done(done(&[diff(PATH)], &[], 1)));
    let cold = lint(&healthy, repo, &paths, &memo).unwrap();
    assert_eq!(cold.counts[PATH], [0, 0, 1]);
    assert_eq!(cold.counts[OTHER.0], [0, 0, 0]);
    let warm = lint(&Formatter(Outcome::TimedOut), repo, &paths, &memo).unwrap();
    assert_eq!(cold, warm);
}
