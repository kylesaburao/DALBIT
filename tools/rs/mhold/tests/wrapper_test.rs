//! The wrapper `bin/mhold`'s guards, on copies of it in a test folder with stand-ins for the cargo target cap and for
//! cargo on `PATH`, so the machine's shared folder, its targets and the real cargo are never touched.
//!
//! - `the_shared_folder_itself_is_refused`: with `CARGO_TARGET_DIR` at its `SHARED_TARGET` as written, with one or two
//!   trailing `/` and in its `TMP_LINK` form, the wrapper exits with its `REFUSED_EXIT`, prints one stderr line naming
//!   the rule and the allowed route and nothing on stdout, and runs no cap; at a folder inside `SHARED_TARGET` it goes
//!   on. It catches a caller whose `CARGO_TARGET_DIR` points its cargo runs at the target every checkout would share.
//!   The copy sits outside any git repo, so a wrapper that goes on stops at `git rev-parse`, before any build.
//! - `the_cap_runs_from_its_checkout_off_its_output`: in a fixture checkout with a folder of the test's own as
//!   `CARGO_TARGET_DIR`, the wrapper runs its `CAP` as `--quiet --shared <that folder>` from its checkout, the cap's
//!   stdout and stderr land in `CAP_LOG` there, nothing reaches the wrapper's stdout, and the build runs after it. It
//!   catches cap lines on the stdout that belongs to the command the wrapper runs, and a cap run from another
//!   checkout, which keeps that checkout's targets instead of the wrapper's.
//! - `a_rerun_with_the_same_binary_leaves_no_temp_link`: in a fixture checkout whose cargo stand-in builds a binary
//!   (a script that records each run), with a `mv` first on `PATH` that fails like GNU's when its source and target
//!   are one file, the wrapper run twice over unchanged sources succeeds both times, runs the binary both times and
//!   leaves no `<binary>.<pid>` temp link beside its link. It catches a refresh of the binary's link that moves a temp
//!   link onto the link it already shares an inode with, which fails every rerun on Linux.
//!
//! Run: cargo test -p mhold --test wrapper_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

use support::test_dir;

/// The wrapper under test, relative to the workspace.
const WRAPPER: &str = "bin/mhold";
/// The wrapper's line naming the prebuilt cache's helper it sources, beside it.
const PREBUILT_KEY: &str = "PREBUILT=";
/// The wrapper's lines naming its binary, its trees folder, the machine's shared build folder, the link and the folder
/// it reads as one (`/tmp` and `/private/tmp`), its refusal's exit code, the cap and the cap's log.
const BIN_KEY: &str = "BIN_NAME=";
const TREES_KEY: &str = "TREES_DIR=";
const SHARED_KEY: &str = "SHARED_TARGET=";
const TMP_LINK_KEY: &str = "TMP_LINK=";
const TMP_REAL_KEY: &str = "TMP_REAL=";
const REFUSED_EXIT_KEY: &str = "REFUSED_EXIT=";
const CAP_KEY: &str = "CAP=";
const CAP_LOG_KEY: &str = "CAP_LOG=";
/// The refusal's line: what it says is wrong, the rule it names and its allowed route.
const REFUSAL_WHAT: &str = "CARGO_TARGET_DIR is the shared folder";
const REFUSAL_RULE: &str = "docs/BUILDER.md";
const REFUSAL_ROUTE: &str = "leave CARGO_TARGET_DIR unset";
const REFUSAL_OWN: &str = "or use a folder of your own";
/// Stops git's search for a repo above a folder.
const GIT_CEILING_ENV: &str = "GIT_CEILING_DIRECTORIES";
/// git's variables that name a repo outright, removed so a run outside any repo stays outside one.
const GIT_REPO_ENVS: [&str; 2] = ["GIT_DIR", "GIT_WORK_TREE"];
/// The stand-ins' folder, put first on `PATH`, and the file the cap's stand-in records each run in (its env variable).
const STUBS: &str = "stubs";
const RECORD_ENV: &str = "MHOLD_WRAPPER_TEST_RECORD";
const RECORD: &str = "cap-runs";
/// What the cap's stand-in prints on stdout and on stderr.
const CAP_OUT: &str = "cap stand-in stdout";
const CAP_ERR: &str = "cap stand-in stderr";
/// cargo's stand-in: its exit code, which the wrapper passes on when it reaches its build.
const CARGO: &str = "cargo";
const CARGO_EXIT: i32 = 3;
/// The fixture checkout, and the test's own target folder in the test folder.
const CHECKOUT: &str = "checkout";
const OWN_TARGET: &str = "own-target";

/// The wrapper's values, read from its own lines.
struct Wrapper {
    text: String,
    bin: String,
    trees: String,
    shared: String,
    tmp_link: String,
    tmp_real: String,
    refused_exit: i32,
    cap: String,
    cap_log: String,
}

/// The real workspace, `tools/rs`: the parent of this crate's folder.
fn workspace() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap().to_path_buf()
}

/// The value after `key` on the first line that starts with it, up to whitespace or a comment.
fn value(text: &str, key: &str) -> String {
    text.lines()
        .find_map(|line| {
            let rest = line.trim_start().strip_prefix(key)?;
            rest.split(|c: char| c.is_whitespace() || c == '#')
                .next()
                .map(str::to_owned)
        })
        .unwrap_or_else(|| panic!("{WRAPPER} has no {key} line"))
}

/// Writes the wrapper's copy at `copy`, with a copy of the prebuilt cache's helper it sources (its `PREBUILT=` line)
/// beside it.
fn install(copy: &Path, text: &str) {
    write(copy, text, 0o755);
    for key in [PREBUILT_KEY, "TREE_PATH="] {
        let helper = value(text, key);
        let real = workspace().join(WRAPPER).with_file_name(&helper);
        write(&copy.with_file_name(&helper), &fs::read_to_string(real).unwrap(), 0o755);
    }
}

fn wrapper() -> Wrapper {
    let text = fs::read_to_string(workspace().join(WRAPPER)).unwrap();
    Wrapper {
        bin: value(&text, BIN_KEY),
        trees: value(&text, TREES_KEY),
        shared: value(&text, SHARED_KEY),
        tmp_link: value(&text, TMP_LINK_KEY),
        tmp_real: value(&text, TMP_REAL_KEY),
        refused_exit: value(&text, REFUSED_EXIT_KEY).parse().unwrap(),
        cap: value(&text, CAP_KEY),
        cap_log: value(&text, CAP_LOG_KEY),
        text,
    }
}

fn write(path: &Path, text: &str, mode: u32) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
    fs::set_permissions(path, fs::Permissions::from_mode(mode)).unwrap();
}

/// Writes the stand-ins in `dir`: the cap, which records its working folder and arguments and prints a line on each
/// stream, and cargo, which exits with [`CARGO_EXIT`].
fn stubs(dir: &Path, wrapper: &Wrapper) -> PathBuf {
    let stubs = dir.join(STUBS);
    write(
        &stubs.join(&wrapper.cap),
        &format!(
            "#!/bin/sh\npwd -P >> \"${RECORD_ENV}\"\nprintf '%s\\n' \"$*\" >> \"${RECORD_ENV}\"\n\
             echo '{CAP_OUT}'\necho '{CAP_ERR}' >&2\n"
        ),
        0o755,
    );
    write(&stubs.join(CARGO), &format!("#!/bin/sh\nexit {CARGO_EXIT}\n"), 0o755);
    stubs
}

/// Runs the wrapper's copy `copy` in `dir` with `target` as `CARGO_TARGET_DIR`, the stand-ins first on `PATH`, and no
/// git repo above `dir`.
fn run(copy: &Path, dir: &Path, target: &str) -> Output {
    let stubs = dir.join(STUBS);
    let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
    let mut command = Command::new("zsh");
    command
        .arg(copy)
        .current_dir(dir)
        .env("PATH", path)
        .env("CARGO_TARGET_DIR", target)
        .env(RECORD_ENV, dir.join(RECORD))
        .env(GIT_CEILING_ENV, fs::canonicalize(dir.parent().unwrap()).unwrap());
    for name in GIT_REPO_ENVS {
        command.env_remove(name);
    }
    command.output().unwrap()
}

#[test]
fn the_shared_folder_itself_is_refused() {
    let wrapper = wrapper();
    let dir = test_dir("wrapper-refuse");
    stubs(&dir, &wrapper);
    let copy = dir.join(&wrapper.bin);
    install(&copy, &wrapper.text);
    let shared = &wrapper.shared;
    let linked = shared.replacen(&wrapper.tmp_real, &wrapper.tmp_link, 1);
    assert_ne!(
        &linked, shared,
        "{WRAPPER}'s SHARED_TARGET {shared} is not under {}",
        wrapper.tmp_real
    );
    let forms = [
        shared.clone(),
        format!("{shared}/"),
        format!("{shared}//"),
        linked.clone(),
        format!("{linked}/"),
    ];
    for form in &forms {
        let out = run(&copy, &dir, form);
        let stderr = String::from_utf8_lossy(&out.stderr);
        assert_eq!(
            out.status.code(),
            Some(wrapper.refused_exit),
            "{WRAPPER} with CARGO_TARGET_DIR={form} wasn't refused: {stderr}"
        );
        assert!(
            out.stdout.is_empty(),
            "{WRAPPER} with CARGO_TARGET_DIR={form} wrote to stdout"
        );
        let lines: Vec<&str> = stderr.lines().collect();
        assert_eq!(
            lines.len(),
            1,
            "{WRAPPER}'s refusal for {form} isn't one line: {stderr}"
        );
        let line = lines[0];
        assert!(
            line.starts_with(&format!("{}: {REFUSAL_WHAT}", wrapper.bin)),
            "{WRAPPER}: {line}"
        );
        for part in [REFUSAL_RULE, REFUSAL_ROUTE, REFUSAL_OWN] {
            assert!(line.contains(part), "{WRAPPER}'s refusal doesn't say {part:?}: {line}");
        }
        assert!(
            !dir.join(RECORD).exists(),
            "{WRAPPER} with CARGO_TARGET_DIR={form} ran its cap before refusing"
        );
    }
    let inside = format!("{shared}/{}", wrapper.trees);
    let out = run(&copy, &dir, &inside);
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert!(
        !stderr.contains(REFUSAL_WHAT),
        "{WRAPPER} refused a folder inside the shared folder, {inside}: {stderr}"
    );
    assert!(
        out.status.code() != Some(CARGO_EXIT) && !dir.join(RECORD).exists(),
        "{WRAPPER} at {inside} went past `git rev-parse` outside any repo: {stderr}"
    );
}

#[test]
fn the_cap_runs_from_its_checkout_off_its_output() {
    let wrapper = wrapper();
    let dir = test_dir("wrapper-cap");
    stubs(&dir, &wrapper);
    let top = dir.join(CHECKOUT);
    let copy = top.join("tools/rs").join(WRAPPER);
    install(&copy, &wrapper.text);
    let init = Command::new("git")
        .args(["init", "-q"])
        .current_dir(&top)
        .status()
        .unwrap();
    assert!(init.success(), "git init in {}", top.display());
    let target = dir.join(OWN_TARGET);
    // Run from the test folder, outside the checkout, so a cap run from the working folder shows.
    let out = run(&copy, &dir, &target.to_string_lossy());
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert_eq!(
        out.status.code(),
        Some(CARGO_EXIT),
        "{WRAPPER} didn't reach its build after the cap: {stderr}"
    );
    assert!(
        out.stdout.is_empty(),
        "{WRAPPER} wrote to stdout: {}",
        String::from_utf8_lossy(&out.stdout)
    );
    for line in [CAP_OUT, CAP_ERR] {
        assert!(
            !stderr.contains(line),
            "{WRAPPER} let the cap's {line:?} through: {stderr}"
        );
    }
    let record = fs::read_to_string(dir.join(RECORD)).unwrap();
    let lines: Vec<&str> = record.lines().collect();
    let expected = [
        fs::canonicalize(&top).unwrap().to_string_lossy().into_owned(),
        format!("--quiet --shared {}", target.display()),
    ];
    assert_eq!(
        lines, expected,
        "{WRAPPER} didn't run {} once, from its checkout, over its folder",
        wrapper.cap
    );
    let log = fs::read_to_string(target.join(&wrapper.cap_log)).unwrap();
    for line in [CAP_OUT, CAP_ERR] {
        assert!(
            log.contains(line),
            "{} lacks the cap's {line:?}: {log}",
            wrapper.cap_log
        );
    }
}

/// What the built binary's stand-in prints.
const BUILT_OUT: &str = "built stand-in";
/// A `mv` that fails like GNU's when its source and target are the same file, and otherwise moves.
const GNU_MV: &str = "#!/bin/sh\nfor a; do src=$dst; dst=$a; done\nif [ \"$src\" -ef \"$dst\" ]; then\n  \
    echo \"mv: '$src' and '$dst' are the same file\" >&2\n  exit 1\nfi\nexec /bin/mv \"$@\"\n";

#[test]
fn a_rerun_with_the_same_binary_leaves_no_temp_link() {
    let wrapper = wrapper();
    let dir = test_dir("wrapper-same-file");
    let stubs = stubs(&dir, &wrapper);
    // cargo's stand-in makes the binary in the release folder of its target, as a hard link would find it.
    let cargo = format!(
        "#!/bin/sh\nmkdir -p \"$CARGO_TARGET_DIR/release\"\nprintf '#!/bin/sh\\necho {BUILT_OUT}\\n' > \
         \"$CARGO_TARGET_DIR/release/{}\"\nchmod +x \"$CARGO_TARGET_DIR/release/{}\"\n",
        wrapper.bin, wrapper.bin
    );
    write(&stubs.join(CARGO), &cargo, 0o755);
    write(&stubs.join("mv"), GNU_MV, 0o755);
    let top = dir.join(CHECKOUT);
    let copy = top.join("tools/rs").join(WRAPPER);
    install(&copy, &wrapper.text);
    let init = Command::new("git")
        .args(["init", "-q"])
        .current_dir(&top)
        .status()
        .unwrap();
    assert!(init.success(), "git init in {}", top.display());
    let target = dir.join(OWN_TARGET);
    for round in 1..=2 {
        let out = run(&copy, &dir, &target.to_string_lossy());
        let stderr = String::from_utf8_lossy(&out.stderr);
        assert!(out.status.success(), "{WRAPPER} (run {round}) failed: {stderr}");
        assert_eq!(
            String::from_utf8_lossy(&out.stdout).trim(),
            BUILT_OUT,
            "{WRAPPER} (run {round})"
        );
        let mut left = Vec::new();
        for entry in walk(&target) {
            let name = entry.file_name().unwrap().to_string_lossy().into_owned();
            let after = name.strip_prefix(&format!("{}.", wrapper.bin));
            if after.is_some_and(|rest| !rest.is_empty() && rest.chars().all(|c| c.is_ascii_digit())) {
                left.push(entry);
            }
        }
        assert!(left.is_empty(), "{WRAPPER} (run {round}) left temp links {left:?}");
    }
}

/// Every file under `dir`.
fn walk(dir: &Path) -> Vec<PathBuf> {
    let mut files = Vec::new();
    for entry in fs::read_dir(dir).unwrap() {
        let path = entry.unwrap().path();
        if path.is_dir() {
            files.extend(walk(&path));
        } else {
            files.push(path);
        }
    }
    files
}
