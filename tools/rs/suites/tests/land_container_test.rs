//! land.sh's container check (`container_step`) on a fixture repo, with stubs for `docker` and the machine-pool
//! holder. The driver sources land.sh's functions (every line before its trap loop), points HOLD at a stub that runs
//! its command after `--`, puts a stub `docker` first on PATH and calls `container_step` in the fixture checkout with
//! the caller's variables set as step 3 leaves them. Nothing real runs: no daemon, no build, no suites.
//!
//! - `a_range_without_tooling_prints_nothing`: only a studio file changed, so no line and no docker call.
//! - `each_tooling_pattern_selects_the_range`: a `tools/`, `docker/`, `.claude/hooks/` or `*.sh` path each reach the
//!   check (the no-compose skip line shows it ran).
//! - `inside_the_container_is_skipped`: MOONLIGHT_CONTAINER=1 gives the one skip line and no docker call.
//! - `no_docker_is_skipped`: with no `docker` on PATH, the one skip line.
//! - `a_stopped_daemon_is_skipped`: `docker info` failing gives the one skip line.
//! - `no_compose_file_is_skipped`: the tree has no docker/compose.yaml.
//! - `a_pass_runs_the_build_then_the_same_checks`: the build and the run go through the holder, the run names the
//!   suites list and check.sh (with the checkout's own CARGO_TARGET_DIR in the container's cache volume), MOONLIGHT_ROOT
//!   is the main checkout's parent, and the line says what ran.
//! - `a_checkout_outside_the_root_is_mounted`: with MOONLIGHT_ROOT elsewhere the run adds `-v <checkout>:<checkout>`;
//!   inside the root it adds none.
//! - `a_failed_build_or_check_stops_naming_its_phase`: `container: FAIL at build` and `... at checks` with the last
//!   line, exit 1.
//!
//! Run: cargo test -p suites --test land_container_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::Command;

const SKIP_PREFIX: &str = "container: skipped";
const SYSTEM_PATH: &str = "/usr/bin:/bin";

/// `zsh -c DRIVER x <land.sh> <fixture> <stubs> <changed file> <suites_line>`; the run array is the two suites words.
const DRIVER: &str = r#"
set -u
land_sh=$1 repo=$2 stubs=$3 file=$4 suites_line=$5
source =(sed '/^for sig in \$STOP_SIGNALS/,$d' $land_sh)
HOLD=$stubs/hold
cd $repo
tested=$(git rev-parse HEAD)
mkdir -p $(dirname $file)
print x > $file
git add -A && git -c user.name=f -c user.email=f@f commit -q -m c
run=(tools/rs/bin/run_suites --only a/b.sh)
logs=$stubs/logs; mkdir -p $logs
container_step $logs
rc=$?
print -r -- "LINE:$container_line"
exit $rc
"#;

struct Fixture {
    dir: PathBuf,
    repo: PathBuf,
    stubs: PathBuf,
}

fn stub(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
    fs::set_permissions(path, fs::Permissions::from_mode(0o755)).unwrap();
}

fn git(dir: &Path, args: &[&str]) {
    let st = Command::new("git")
        .current_dir(dir)
        .args(args)
        .env("GIT_CONFIG_GLOBAL", "/dev/null")
        .status()
        .unwrap();
    assert!(st.success());
}

/// A repo (in `<dir>/main`, so its main checkout's parent is `<dir>`) with one commit; the stubs' folder, whose `hold`
/// runs the command after `--` and records it, and whose `bin` holds `docker` unless `docker` is false.
/// `docker_body` is the stub's shell after its recording line.
fn fixture(name: &str, compose: bool, docker: bool, docker_body: &str) -> Fixture {
    let dir = std::env::temp_dir().join(format!("land-container-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    let repo = dir.join("main");
    fs::create_dir_all(&repo).unwrap();
    git(&repo, &["init", "-q", "-b", "main"]);
    fs::write(repo.join("seed"), "x").unwrap();
    if compose {
        fs::create_dir_all(repo.join("docker")).unwrap();
        fs::write(repo.join("docker/compose.yaml"), "").unwrap();
    }
    git(&repo, &["add", "-A"]);
    git(
        &repo,
        &[
            "-c",
            "user.name=f",
            "-c",
            "user.email=f@f",
            "commit",
            "-q",
            "-m",
            "seed",
        ],
    );
    let stubs = dir.join("stubs");
    stub(
        &stubs.join("hold"),
        "#!/bin/zsh\nprint -r -- \"HOLD $MOONLIGHT_ROOT: $*\" >> ${0:h}/calls\nshift 3\n\"$@\"\n",
    );
    if docker {
        stub(
            &stubs.join("bin/docker"),
            &format!("#!/bin/zsh\nprint -r -- \"DOCKER $MOONLIGHT_ROOT: $*\" >> ${{0:h:h}}/calls\n{docker_body}\n"),
        );
    }
    Fixture { dir, repo, stubs }
}

/// Runs the driver; its stdout and exit code. The stub `docker` is on PATH only when the fixture made it.
fn drive(f: &Fixture, file: &str, container_env: bool) -> (String, i32) {
    drive_in(f, file, container_env, None)
}

/// As `drive`, with MOONLIGHT_ROOT set to `root` when given.
fn drive_in(f: &Fixture, file: &str, container_env: bool, root: Option<&str>) -> (String, i32) {
    let land_sh = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../land.sh");
    let mut cmd = Command::new("zsh");
    cmd.args(["-c", DRIVER, "x"])
        .arg(&land_sh)
        .arg(&f.repo)
        .arg(&f.stubs)
        .arg(file)
        .arg("suites: ok (listed by which_suites); tools/rs/check.sh: passed")
        .env("PATH", format!("{}:{SYSTEM_PATH}", f.stubs.join("bin").display()))
        .env_remove("MOONLIGHT_ROOT")
        .env_remove("MOONLIGHT_CONTAINER");
    // the zsh binary and git sit in SYSTEM_PATH; `commands[docker]` must not find a real docker there
    if let Some(root) = root {
        cmd.env("MOONLIGHT_ROOT", root);
    }
    if container_env {
        cmd.env("MOONLIGHT_CONTAINER", "1");
    }
    let out = cmd.output().unwrap();
    (
        String::from_utf8_lossy(&out.stdout).into_owned(),
        out.status.code().unwrap(),
    )
}

fn line_of(out: &str) -> &str {
    out.lines().find_map(|l| l.strip_prefix("LINE:")).unwrap()
}

fn calls(f: &Fixture) -> String {
    fs::read_to_string(f.stubs.join("calls")).unwrap_or_default()
}

fn skipped(out: &str, why: &str) {
    assert_eq!(line_of(out), format!("{SKIP_PREFIX} ({why})"));
}

#[test]
fn a_range_without_tooling_prints_nothing() {
    let f = fixture("none", true, true, "exit 0");
    let (out, rc) = drive(&f, "studio/x/One.luau", false);
    assert_eq!((rc, line_of(&out)), (0, ""));
    assert_eq!(calls(&f), "");
}

#[test]
fn each_tooling_pattern_selects_the_range() {
    for file in [
        "tools/a.py",
        "docker/Dockerfile",
        ".claude/hooks/h.py",
        "studio/x/run.sh",
    ] {
        let f = fixture("pat", false, true, "exit 0");
        let (out, rc) = drive(&f, file, false);
        assert_eq!(rc, 0, "{file}");
        skipped(&out, "no docker/compose.yaml in this tree");
    }
}

#[test]
fn inside_the_container_is_skipped() {
    let f = fixture("in", true, true, "exit 0");
    let (out, rc) = drive(&f, "tools/a.py", true);
    assert_eq!(rc, 0);
    skipped(&out, "already in the container");
    assert_eq!(calls(&f), "");
}

#[test]
fn no_docker_is_skipped() {
    let f = fixture("nodocker", true, false, "");
    let (out, rc) = drive(&f, "tools/a.py", false);
    assert_eq!(rc, 0);
    skipped(&out, "no docker on this machine");
}

#[test]
fn a_stopped_daemon_is_skipped() {
    let f = fixture("down", true, true, "[[ $1 == info ]] && exit 1\nexit 0");
    let (out, rc) = drive(&f, "tools/a.py", false);
    assert_eq!(rc, 0);
    skipped(&out, "docker is installed but not running");
}

#[test]
fn no_compose_file_is_skipped() {
    let f = fixture("nocompose", false, true, "exit 0");
    let (out, rc) = drive(&f, "tools/a.py", false);
    assert_eq!(rc, 0);
    skipped(&out, "no docker/compose.yaml in this tree");
}

#[test]
fn a_pass_runs_the_build_then_the_same_checks() {
    let f = fixture("pass", true, true, "exit 0");
    let (out, rc) = drive(&f, "tools/a.py", false);
    assert_eq!(rc, 0, "{out}");
    let log = calls(&f);
    let root = f.dir.canonicalize().unwrap();
    let root = root.display();
    let build = log
        .lines()
        .position(|l| l.contains("slots build -- docker compose -f docker/compose.yaml build"))
        .unwrap();
    let check = log
        .lines()
        .position(|l| l.contains("slots check -- docker compose -f docker/compose.yaml run --rm moonlight zsh -lc"))
        .unwrap();
    assert!(build < check, "{log}");
    assert!(log.contains(&format!("HOLD {root}: ")), "{log}");
    assert!(
        log.contains(&format!(
            "tools/rs/bin/run_suites --only a/b.sh --known-red && \
             CARGO_TARGET_DIR=$MOONLIGHT_MAIN/cache/container-check-targets/{} ./tools/rs/check.sh",
            format!("{root}/main").replace('/', "-")
        )),
        "{log}"
    );
    assert_eq!(
        line_of(&out),
        "container: passed (build; tools/rs/bin/run_suites --only a/b.sh --known-red; ./tools/rs/check.sh)"
    );
}

#[test]
fn a_failed_build_or_check_stops_naming_its_phase() {
    let build = fixture(
        "failbuild",
        true,
        true,
        "[[ $1 == info ]] && exit 0\nprint -r -- \"boom build\"\nexit 3",
    );
    let (out, rc) = drive(&build, "tools/a.py", false);
    assert_eq!(rc, 1, "{out}");
    assert!(
        out.contains("STOPPED at step 3: container: FAIL at build: boom build"),
        "{out}"
    );
    let checks = fixture(
        "failcheck",
        true,
        true,
        "[[ $1 == info ]] && exit 0\n[[ $4 == build ]] && exit 0\nprint -r -- \"boom run\"\nexit 3",
    );
    let (out, rc) = drive(&checks, "tools/a.py", false);
    assert_eq!(rc, 1, "{out}");
    assert!(
        out.contains("STOPPED at step 3: container: FAIL at checks: boom run"),
        "{out}"
    );
}

#[test]
fn a_checkout_outside_the_root_is_mounted() {
    let f = fixture("mount", true, true, "exit 0");
    let (_, rc) = drive_in(&f, "tools/a.py", false, Some("/nonexistent-root"));
    assert_eq!(rc, 0);
    let repo = f.repo.canonicalize().unwrap();
    let mount = format!("-v {0}:{0} moonlight", repo.display());
    assert!(calls(&f).contains(&mount), "{}", calls(&f));
    let inside = fixture("nomount", true, true, "exit 0");
    drive(&inside, "tools/a.py", false);
    assert!(!calls(&inside).contains(" -v "), "{}", calls(&inside));
}
