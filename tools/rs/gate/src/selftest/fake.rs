//! The batch section's fixtures (Python's `SELF_TEST_BATCH_*` and `SELF_TEST_LIVE*`) and its stub luau-lsp
//! (Python's `SelfTestRun`).

use std::path::Path;
use std::sync::Mutex;
use std::time::Duration;

use crate::analyze::attrib::Target;
use crate::analyze::batch::BATCH_SENTINEL_STEM;
use crate::error::GateError;
use crate::proc::{Completed, Outcome, Runner};
use crate::scope::SCOPE_EXT;

/// Python's `SELF_TEST_BATCH_DEPENDENCY`.
pub(crate) const DEPENDENCY: &str = "/repo/studio/a/B.luau [game/S/B]:5:1-4: (W0) TypeError: Cyclic dependencies";
/// Python's `SELF_TEST_LOG`.
pub(crate) const LOG: &str = "[INFO] Loading definitions file: @roblox";
/// Python's `SELF_TEST_LIVE`: name, source and wanted count.
pub(crate) const LIVE: [(&str, &str, u64); 2] = [
    ("A", "--!strict\nlocal x: number = \"a\"\nlocal y = 1\n", 3),
    ("B", "local = \n", 4),
];
/// Python's `SELF_TEST_LIVE_SOURCEMAP`.
pub(crate) const LIVE_SOURCEMAP: &str = "{\"name\": \"Game\", \"className\": \"DataModel\", \"children\": []}";
/// A line naming file `F<i>` in the plan's fixtures.
pub(crate) const PLAN_PREFIX: &str = "studio/a/F";

pub(crate) fn target(path: &str, absolute: &str) -> Target {
    Target {
        path: path.to_owned(),
        absolute: absolute.to_owned(),
    }
}

/// Python's `SELF_TEST_BATCH_SENTINEL` for index `i`.
pub(crate) fn sentinel_line(i: usize) -> String {
    format!("../../tmp/x/{BATCH_SENTINEL_STEM}{i}{SCOPE_EXT}:1:7-24: (W0) LocalUnused: v")
}

/// Python's `SELF_TEST_BATCH_STDOUT`.
pub(crate) fn batch_stdout() -> Vec<String> {
    vec![
        DEPENDENCY.to_owned(),
        "  {any} | {|  |}".to_owned(),
        "studio/a/A.luau:3:1-4: (W0) LocalUnused: x".to_owned(),
        sentinel_line(0),
        DEPENDENCY.to_owned(),
        "studio/a/B.luau:7:1-4: (W0) LocalShadow: y".to_owned(),
        "studio/a/B.luau:8:1-4: (W0) LocalShadow: z".to_owned(),
        sentinel_line(1),
    ]
}

/// Python's `SELF_TEST_BATCH_ALONE`: each file's output analyzed alone.
pub(crate) fn alone(absolute: &str) -> Vec<&'static str> {
    match absolute {
        "/repo/studio/a/A.luau" => vec!["studio/a/A.luau:3:1-4: (W0) LocalUnused: x"],
        _ => vec![
            DEPENDENCY,
            "studio/a/B.luau:7:1-4: (W0) LocalShadow: y",
            "studio/a/B.luau:8:1-4: (W0) LocalShadow: z",
        ],
    }
}

/// Python's `SelfTestRun`: a batch gives `batch` (or times out), a single file its `alone` lines; counts singles.
pub(crate) struct FakeRun {
    pub(crate) batch: Option<Vec<String>>,
    pub(crate) stderr: String,
    pub(crate) singles: Mutex<usize>,
}

impl FakeRun {
    pub(crate) fn new(batch: Option<Vec<String>>, stderr: &str) -> Self {
        Self {
            batch,
            stderr: stderr.to_owned(),
            singles: Mutex::new(0),
        }
    }
}

impl Runner for FakeRun {
    fn run(&self, cmd: &[String], _cwd: &Path, _timeout: Duration) -> Result<Outcome, GateError> {
        if cmd.iter().any(|part| part.contains(BATCH_SENTINEL_STEM)) {
            return Ok(match &self.batch {
                None => Outcome::TimedOut,
                Some(lines) => Outcome::Done(Completed {
                    code: 0,
                    stdout: lines.join("\n"),
                    stderr: self.stderr.clone(),
                }),
            });
        }
        if let Ok(mut singles) = self.singles.lock() {
            *singles += 1;
        }
        let last = cmd.last().map(String::as_str).unwrap_or_default();
        Ok(Outcome::Done(Completed {
            code: 0,
            stdout: alone(last).join("\n"),
            stderr: LOG.to_owned(),
        }))
    }
}
