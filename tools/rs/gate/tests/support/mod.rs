//! Fixture repos for the gate's tests: a small git tree under the target's temp folder with the real repo's tool
//! configs and definitions, its own machine pool (two slots, never the machine's lock files), and a runner that
//! records each command it runs.

#![allow(dead_code)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::Mutex;
use std::time::Duration;

use gate::error::GateError;
use gate::out::{Out, text};
use gate::proc::{Outcome, Runner, System, which};
use gate::run::{Gate, Settings};

/// The real repo (this crate is tools/rs/gate).
pub fn real_repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

/// The repo-root files a fixture copies.
const COPIED: [&str; 5] = [
    "selene.toml",
    "moonlight.yml",
    "roblox.yml",
    "stylua.toml",
    "tools/luau/globalTypes.None.d.luau",
];
/// The fixture's project: studio/src is ReplicatedStorage.Src, studio/mirror is ReplicatedStorage.Mirror.
const PROJECT: &str = r#"{"name": "Fixture", "tree": {"$className": "DataModel", "ReplicatedStorage": {"$className": "ReplicatedStorage", "Src": {"$path": "studio/src"}, "Mirror": {"$path": "studio/mirror"}}}}"#;
/// The fixture's Luau files.
pub const FILES: [(&str, &str); 7] = [
    ("studio/src/Types.luau", "--!strict\nreturn { x = 1 }\n"),
    (
        "studio/src/User.luau",
        "--!strict\nlocal T = require(script.Parent.Types)\nlocal v: number = T.x\nreturn v\n",
    ),
    (
        "studio/src/Chain.luau",
        "--!strict\nlocal U = require(script.Parent:WaitForChild(\"User\"))\nreturn U\n",
    ),
    (
        "studio/src/Str.luau",
        "--!strict\nlocal T = require(\"./Types\")\nlocal v: number = T.x\nreturn v\n",
    ),
    (
        "studio/src/Lone.luau",
        "local x=1\nlocal y = x:GetAttribute(\"A\")\nreturn y\n",
    ),
    (
        "studio/src/Dyn.luau",
        "--!strict\nlocal N = { T = \"Types\" }\nlocal T = require(script.Parent:WaitForChild(N.T))\nreturn T\n",
    ),
    ("studio/src/tests/Skip.luau", "local skipped = 1\n"),
];
/// The mirror: a link to Types, as DalbitShared mirrors studio/build.
pub const MIRROR: (&str, &str) = ("studio/mirror/Types.luau", "../src/Types.luau");

/// Whether the tools a fixture run needs are installed.
pub fn tools_present() -> bool {
    ["luau-lsp", "rojo", "selene", "stylua", "git"]
        .iter()
        .all(|t| which(t).is_some())
}

fn git(dir: &Path, args: &[&str]) {
    let status = Command::new("git")
        .args([
            "-c",
            "user.name=gate-test",
            "-c",
            "user.email=gate-test@invalid",
            "-c",
            "commit.gpgsign=false",
        ])
        .args(args)
        .current_dir(dir)
        .status()
        .unwrap();
    assert!(status.success(), "git {args:?}");
}

/// A fresh fixture repo named `name`, committed, with origin/main at its commit.
pub fn fixture(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("gate-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    let dir = dir.canonicalize().unwrap();
    let real = real_repo();
    for file in COPIED {
        let to = dir.join(file);
        fs::create_dir_all(to.parent().unwrap()).unwrap();
        fs::copy(real.join(file), to).unwrap();
    }
    fs::write(dir.join("default.project.json"), PROJECT).unwrap();
    fs::create_dir_all(dir.join("studio/gates")).unwrap();
    for (path, source) in FILES {
        write(&dir, path, source);
    }
    fs::create_dir_all(dir.join("studio/mirror")).unwrap();
    std::os::unix::fs::symlink(MIRROR.1, dir.join(MIRROR.0)).unwrap();
    git(&dir, &["init", "-q"]);
    git(&dir, &["add", "-A"]);
    git(&dir, &["commit", "-qm", "fixture"]);
    // The commit is origin/main's too, so a run's default base (the merge-base with it) is the fixture's commit.
    git(
        &dir,
        &["update-ref", &format!("refs/remotes/{}", gate::run::UPSTREAM), "HEAD"],
    );
    dir
}

/// Writes a fixture file.
pub fn write(dir: &Path, path: &str, source: &str) {
    let to = dir.join(path);
    fs::create_dir_all(to.parent().unwrap()).unwrap();
    fs::write(to, source).unwrap();
}

/// Runs the real tools and records each command.
#[derive(Default)]
pub struct Recorder {
    pub commands: Mutex<Vec<Vec<String>>>,
}

impl Runner for Recorder {
    fn run(&self, cmd: &[String], cwd: &Path, timeout: Duration) -> Result<Outcome, GateError> {
        self.commands.lock().unwrap().push(cmd.to_vec());
        System.run(cmd, cwd, timeout)
    }
}

impl Recorder {
    /// The files each luau-lsp analyze run was given (sentinels left out), in order.
    pub fn analyzed(&self) -> Vec<String> {
        let commands = self.commands.lock().unwrap();
        let mut files: Vec<String> = commands
            .iter()
            .filter(|c| c.first().is_some_and(|p| p == "luau-lsp") && c.get(1).is_some_and(|a| a == "analyze"))
            .flat_map(|c| c[5..].to_vec())
            .filter(|f| !f.contains("MoonlightAnalyzeEnd"))
            .collect();
        files.sort();
        files
    }

    /// How many runs of `tool` with arguments other than `--version`.
    pub fn runs_of(&self, tool: &str) -> usize {
        let commands = self.commands.lock().unwrap();
        commands
            .iter()
            .filter(|c| c[0] == tool && c.get(1).is_none_or(|a| a != "--version"))
            .count()
    }
}

/// A run's outcome: exit code, stdout, stderr.
pub struct Ran {
    pub code: i32,
    pub stdout: String,
    pub stderr: String,
}

/// Runs the gate on `repo` with `argv` (the binary's arguments), on the fixture's own two-slot pool.
pub fn run_gate(repo: &Path, argv: &[&str], runner: &dyn Runner) -> Ran {
    let settings = Settings {
        repo: repo.to_owned(),
        pool_path: repo.join("pool.lock"),
        pool_size: Some(2),
        inherited: 0,
        full: false,
        scope: None,
    };
    let (out, stdout, stderr) = Out::buffers();
    let argv: Vec<String> = argv.iter().map(|a| (*a).to_owned()).collect();
    let code = gate::main_with("code_quality", &argv, settings, runner, &out);
    Ran {
        code,
        stdout: text(&stdout),
        stderr: text(&stderr),
    }
}

/// A [`Gate`] for library-level calls.
pub fn gate<'a>(repo: &Path, runner: &'a dyn Runner, out: &'a Out, scope: Option<Vec<String>>) -> Gate<'a> {
    Gate {
        settings: Settings {
            repo: repo.to_owned(),
            pool_path: repo.join("pool.lock"),
            pool_size: Some(2),
            inherited: 0,
            full: false,
            scope,
        },
        runner,
        out,
    }
}
