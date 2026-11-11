//! The result cache, the known reds and the times on a temporary repo (its own `cache/`, as its git common dir is its
//! own). Like run_suites_test.rs, the binary runs under `MOONLIGHT_LOCK_HELD`, `MOONLIGHT_FULL_SUITE_HELD` and
//! `MOONLIGHT_POOL_FILE`, so no machine lock file is touched.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

use common::machine_lock::{FULL_SUITE_HELD_ENV, LOCK_HELD_ENV};
use suites::app::POOL_FILE_ENV;
use suites::app::tree_listing;
use suites::closure::{Closure, Manifest};
use suites::discover::Suite;

const BIN: &str = env!("CARGO_BIN_EXE_run_suites");
const PASS: &str = "x/tests/a_pass.sh";
const FAIL: &str = "x/tests/b_fail.sh";
const CLOCK: &str = "x/tests/c_clock.sh";

struct Repo {
    dir: PathBuf,
    out: PathBuf,
}

fn git(dir: &Path, args: &[&str]) {
    let out = Command::new("git").args(args).current_dir(dir).output().unwrap();
    assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
}

fn suite(name: &str) -> Suite {
    Suite {
        name: name.to_owned(),
        cmd: format!("sh studio/{name}"),
    }
}

impl Repo {
    fn new(name: &str) -> Self {
        let base = std::env::temp_dir().join(format!("suites-cache-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&base);
        let dir = base.join("repo");
        let out = base.join("out");
        fs::create_dir_all(dir.join("studio/x/tests")).unwrap();
        fs::create_dir_all(&out).unwrap();
        git(&dir, &["init", "-q", "-b", "main"]);
        git(&dir, &["config", "user.email", "t@t"]);
        git(&dir, &["config", "user.name", "t"]);
        fs::write(dir.join(".gitignore"), "/cache/\n").unwrap();
        fs::write(
            dir.join("studio/x/tests/a_pass.sh"),
            "# sh studio/x/tests/a_pass.sh\necho ok 1\n",
        )
        .unwrap();
        fs::write(
            dir.join("studio/x/tests/b_fail.sh"),
            "# sh studio/x/tests/b_fail.sh\necho FAIL b\nexit 1\n",
        )
        .unwrap();
        fs::write(
            dir.join("studio/x/tests/c_clock.sh"),
            "# sh studio/x/tests/c_clock.sh\nnow=$(date +%s)\necho t\n",
        )
        .unwrap();
        git(&dir, &["add", "."]);
        git(&dir, &["commit", "-q", "-m", "suites"]);
        Self { dir, out }
    }

    fn manifest(&self) -> PathBuf {
        let suites = [PASS, FAIL, CLOCK]
            .iter()
            .map(|n| {
                let closure = Closure {
                    files: BTreeSet::from([format!("studio/{n}")]),
                    ..Closure::default()
                };
                (suite(n), closure)
            })
            .collect();
        let listing = tree_listing(&self.dir).unwrap();
        let m = Manifest::build(&self.dir, &listing, Vec::new(), Vec::new(), suites).unwrap();
        let path = self.out.join("closures.txt");
        fs::write(&path, m.render()).unwrap();
        path
    }

    fn run(&self, args: &[&str], log: &str) -> (Output, String) {
        let log = self.out.join(log);
        let out = Command::new(BIN)
            .args(args)
            .arg("--log")
            .arg(&log)
            .current_dir(&self.dir)
            .env(LOCK_HELD_ENV, std::process::id().to_string())
            .env(FULL_SUITE_HELD_ENV, std::process::id().to_string())
            .env(
                POOL_FILE_ENV,
                std::env::temp_dir().join(format!("suites-test-pool-{}", std::process::id())),
            )
            .output()
            .unwrap();
        let times = fs::read_to_string(format!("{}.times", log.display())).unwrap_or_default();
        (out, times)
    }
}

/// The run's stdout without the pool's waiting and taken lines (two workers of one run can queue behind each other).
fn stdout(out: &Output) -> String {
    suites::parity::mask(&String::from_utf8_lossy(&out.stdout))
}

/// Each suite's source in the times file, sorted (the file is in finish order).
fn sources(times: &str) -> Vec<String> {
    let mut found: Vec<String> = times
        .lines()
        .skip(1)
        .map(|l| {
            let f: Vec<&str> = l.split('\t').collect();
            format!("{} {}", f[0], f[1])
        })
        .collect();
    found.sort();
    found
}

#[test]
fn warm_runs_replay_the_cold_lines() {
    let repo = Repo::new("warm");
    let m = repo.manifest();
    let m = m.to_str().unwrap();
    let args = ["--only", "x/tests/", "--cache", "--closures", m];
    let (cold, times) = repo.run(&args, "cold.log");
    assert_eq!(
        stdout(&cold),
        "PASS x/tests/a_pass.sh (ok 1)\nFAIL x/tests/b_fail.sh (exit 1)\n     FAIL b\nPASS x/tests/c_clock.sh (t)\nDONE 2 \
         passed, 1 failed\n"
    );
    assert_eq!(
        sources(&times),
        [format!("{PASS} run"), format!("{FAIL} run"), format!("{CLOCK} run")]
    );
    let (warm, times) = repo.run(&args, "warm.log");
    assert_eq!(stdout(&warm), stdout(&cold));
    assert_eq!(warm.status.code(), cold.status.code());
    assert_eq!(
        sources(&times),
        [format!("{PASS} hit"), format!("{FAIL} hit"), format!("{CLOCK} run")]
    );
    let status = fs::read_to_string(repo.out.join("warm.log.status")).unwrap();
    assert!(
        status.contains("step 3 of 3") && status.ends_with("done exit 1\n"),
        "{status}"
    );
    let (fresh, times) = repo.run(
        &["--only", "x/tests/", "--cache", "--no-cache", "--closures", m],
        "fresh.log",
    );
    assert_eq!(stdout(&fresh), stdout(&cold));
    assert!(sources(&times).iter().all(|s| s.ends_with(" run")));
}

#[test]
fn a_changed_closure_file_is_a_miss() {
    let repo = Repo::new("miss");
    let m = repo.manifest();
    let args = ["--only", "a_pass", "--cache", "--closures", m.to_str().unwrap()];
    repo.run(&args, "one.log");
    fs::write(
        repo.dir.join("studio/x/tests/a_pass.sh"),
        "# sh studio/x/tests/a_pass.sh\necho ok 2\n",
    )
    .unwrap();
    let m = repo.manifest();
    let args = ["--only", "a_pass", "--cache", "--closures", m.to_str().unwrap()];
    let (out, times) = repo.run(&args, "two.log");
    assert_eq!(stdout(&out), "PASS x/tests/a_pass.sh (ok 2)\nDONE 1 passed, 0 failed\n");
    assert_eq!(sources(&times), [format!("{PASS} run")]);
}

#[test]
fn a_fail_stored_on_main_is_a_known_red() {
    let repo = Repo::new("red");
    let m = repo.manifest();
    let m = m.to_str().unwrap();
    repo.run(&["--only", "b_fail", "--cache", "--closures", m], "main.log");
    git(&repo.dir, &["checkout", "-q", "-b", "topic"]);
    let (out, _) = repo.run(&["--only", "b_fail", "--known-red", "--closures", m], "topic.log");
    let sha = String::from_utf8(
        Command::new("git")
            .args(["rev-parse", "--short=9", "main"])
            .current_dir(&repo.dir)
            .output()
            .unwrap()
            .stdout,
    )
    .unwrap();
    assert_eq!(
        stdout(&out),
        format!(
            "KNOWN RED on main {}: {FAIL}\n     FAIL b\nDONE 0 passed, 0 failed, 1 known red on main\n",
            sha.trim()
        )
    );
    assert_eq!(out.status.code(), Some(0));
    let (plain, _) = repo.run(&["--only", "b_fail", "--closures", m], "plain.log");
    assert_eq!(
        stdout(&plain),
        "FAIL x/tests/b_fail.sh (exit 1)\n     FAIL b\nDONE 0 passed, 1 failed\n"
    );
}
