//! The wrapper `bin/numerics` builds under machine-pool slots and leaves only its binary's output on stdout, on a copy
//! of it in a fixture checkout with stand-ins for its holder (the `HOLD=` line, `bin/mhold`), for cargo and for the
//! cargo target cap on `PATH`, so the machine's pool, its shared build folder and the real cargo are never touched.
//!
//! - `the_build_runs_under_slots_and_stdout_is_the_binarys`: run from a folder inside the fixture checkout with a folder
//!   of the test's own as `CARGO_TARGET_DIR`, the wrapper calls its holder once as `slots <HOLD_PROFILE> --quiet`, with
//!   the checkout folder's tree lock still free (the slots come before it); cargo runs inside that holder with
//!   `BUILD_PHASE_ENV` set; the binary runs outside it, in the working folder; and the wrapper's stdout is the binary's
//!   one line, with nothing on stderr. The holder's stand-in prints a pool line on stdout unless it is given `--quiet`,
//!   and the cap's stand-in prints on both streams, so a build outside the hold, a missing `--quiet`, a cap line on the
//!   caller's output or a binary run from the checkout's root each fail it.
//! - `the_shared_target_is_refused`: with `CARGO_TARGET_DIR` the wrapper's `SHARED_TARGET` itself (a trailing `/`
//!   added), it exits with `REFUSED_EXIT` and one line on stderr before any stand-in runs.
//! - `a_rerun_with_the_same_binary_leaves_no_temp_link`: with a `mv` first on `PATH` that fails like GNU's when its
//!   source and target are one file, and a cargo stand-in that leaves an existing binary as it is, the wrapper run
//!   twice succeeds both times and leaves no `<binary>.<pid>` temp link in its tree's folder. It catches a refresh of
//!   the binary's link that moves a temp link onto the link it already shares an inode with, which fails every rerun
//!   on Linux.
//!
//! Run: cargo test -p numerics --test wrapper_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

/// The wrapper under test, relative to the workspace.
const WRAPPER: &str = "bin/numerics";
/// The wrapper's line naming the prebuilt cache's helper it sources, beside it.
const PREBUILT_KEY: &str = "PREBUILT=";
/// The wrapper's lines naming its binary, its trees folder, the mark that stands for `/` in a checkout folder's name, a
/// checkout folder's lock, its holder, the holder's profile, its build phase's variable and the cap.
const BIN_KEY: &str = "BIN_NAME=";
const TREES_KEY: &str = "TREES_DIR=";
const MARK_KEY: &str = "PATH_MARK=";
const TREE_LOCK_KEY: &str = "TREE_LOCK=";
const HOLD_KEY: &str = "HOLD=";
const HOLD_PROFILE_KEY: &str = "HOLD_PROFILE=";
const BUILD_PHASE_KEY: &str = "BUILD_PHASE_ENV=";
const CAP_KEY: &str = "CAP=";
/// The wrapper's lines naming the shared build folder and the refusal's exit code.
const SHARED_KEY: &str = "SHARED_TARGET=";
const REFUSED_KEY: &str = "REFUSED_EXIT=";
/// The holder's argument that drops its pool lines.
const QUIET: &str = "--quiet";
/// git's variables that name a repo outright, removed so the fixture checkout is the repo the wrapper finds.
const GIT_REPO_ENVS: [&str; 2] = ["GIT_DIR", "GIT_WORK_TREE"];
/// The stand-ins' folder, put first on `PATH`, and the binary's stand-in that cargo's stand-in installs.
const STUBS: &str = "stubs";
const BIN_STAND_IN: &str = "binary";
const CARGO: &str = "cargo";
/// The stand-ins' environment: the records folder, the marker the holder's stand-in sets for its command, the binary's
/// stand-in for cargo's to install, and the tree lock the holder's stand-in tries.
const RECORDS_ENV: &str = "NUMERICS_WRAPPER_TEST_RECORDS";
const HELD_ENV: &str = "NUMERICS_WRAPPER_TEST_HELD";
const BIN_SOURCE_ENV: &str = "NUMERICS_WRAPPER_TEST_BIN";
const TREE_LOCK_ENV: &str = "NUMERICS_WRAPPER_TEST_TREE_LOCK";
/// The records, one line per run of a stand-in: the holder's arguments before `--`, the tree lock as it found it, and
/// cargo's and the binary's view of the hold.
const RECORDS: &str = "records";
const HOLD_RECORD: &str = "hold";
const LOCK_RECORD: &str = "lock";
const CARGO_RECORD: &str = "cargo";
const RUN_RECORD: &str = "run";
/// What the holder's stand-in records for the tree lock and sets as its marker, and what cargo's stand-in records for a
/// set `BUILD_PHASE_ENV`.
const FREE: &str = "free";
const HELD: &str = "held";
const SET: &str = "set";
/// The pool line the holder's stand-in prints without `--quiet`, and the cap's stand-in's lines.
const POOL_LINE: &str = "pool stand-in: slots taken";
const CAP_OUT: &str = "cap stand-in stdout";
const CAP_ERR: &str = "cap stand-in stderr";
/// The fixture checkout, the folder in it the wrapper runs from, and the test's own target folder.
const CHECKOUT: &str = "checkout";
const WORKING: &str = "studio";
const OWN_TARGET: &str = "own-target";

/// The wrapper's values, read from its own lines.
struct Wrapper {
    text: String,
    bin: String,
    trees: String,
    mark: String,
    tree_lock: String,
    hold: String,
    hold_profile: String,
    build_phase: String,
    cap: String,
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
        mark: value(&text, MARK_KEY),
        tree_lock: value(&text, TREE_LOCK_KEY),
        hold: value(&text, HOLD_KEY),
        hold_profile: value(&text, HOLD_PROFILE_KEY),
        build_phase: value(&text, BUILD_PHASE_KEY),
        cap: value(&text, CAP_KEY),
        text,
    }
}

/// An empty folder for the test `name`, under cargo's temp folder for this crate's tests.
fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("numerics-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn write(path: &Path, text: &str, mode: u32) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
    fs::set_permissions(path, fs::Permissions::from_mode(mode)).unwrap();
}

/// A record's lines, or none when its stand-in never ran.
fn record(dir: &Path, name: &str) -> Vec<String> {
    fs::read_to_string(dir.join(RECORDS).join(name))
        .map(|text| text.lines().map(str::to_owned).collect())
        .unwrap_or_default()
}

/// Writes the stand-ins in `dir`: on `PATH` the cap, which prints a line on each stream, and cargo, which records its
/// view of the hold and installs the binary's stand-in where the wrapper links it from; beside them the binary's
/// stand-in, which prints its working folder and records its view of the hold; and in the checkout `top`, at the
/// wrapper's `HOLD`, the holder's stand-in, which records its arguments before `--` and the tree lock as it finds it,
/// prints a pool line unless given `--quiet`, and runs the command after `--` with its marker set.
fn stubs(dir: &Path, top: &Path, wrapper: &Wrapper) {
    let stubs = dir.join(STUBS);
    write(
        &stubs.join(&wrapper.cap),
        &format!("#!/bin/sh\necho '{CAP_OUT}'\necho '{CAP_ERR}' >&2\n"),
        0o755,
    );
    let phase = &wrapper.build_phase;
    write(
        &stubs.join(CARGO),
        &format!(
            "#!/bin/sh\nprintf '%s %s\\n' \"${{{HELD_ENV}:-}}\" \"${{{phase}:+{SET}}}\" >> \"${RECORDS_ENV}/{CARGO_RECORD}\"\n\
             mkdir -p \"$CARGO_TARGET_DIR/release\" && {{ [ -e \"$CARGO_TARGET_DIR/release/{0}\" ] || \
             cp \"${BIN_SOURCE_ENV}\" \"$CARGO_TARGET_DIR/release/{0}\"; }}\n",
            wrapper.bin
        ),
        0o755,
    );
    write(
        &dir.join(BIN_STAND_IN),
        &format!("#!/bin/sh\npwd -P\nprintf '%s\\n' \"${{{HELD_ENV}:-}}\" >> \"${RECORDS_ENV}/{RUN_RECORD}\"\n"),
        0o755,
    );
    write(
        &top.join("tools/rs").join(&wrapper.hold),
        &format!(
            "#!/bin/zsh\nzmodload zsh/system\nquiet=\nhead=()\n\
             while (( $# )) && [[ $1 != -- ]]; do [[ $1 == {QUIET} ]] && quiet=1; head+=($1); shift; done\nshift\n\
             print -r -- \"$head\" >> \"${RECORDS_ENV}/{HOLD_RECORD}\"\n\
             if zsystem flock -t 0 -f fd \"${TREE_LOCK_ENV}\" 2>/dev/null; then\n  zsystem flock -u $fd\n  \
             print {FREE} >> \"${RECORDS_ENV}/{LOCK_RECORD}\"\nelse\n  \
             print {HELD} >> \"${RECORDS_ENV}/{LOCK_RECORD}\"\nfi\n\
             [[ -n $quiet ]] || print -r -- '{POOL_LINE}'\nexport {HELD_ENV}={HELD}\nexec \"$@\"\n"
        ),
        0o755,
    );
}

/// Checkout `top`'s lock file in the wrapper's trees folder under `target`: its path as git gives it, with the mark for
/// each `/`.
fn tree_lock(wrapper: &Wrapper, target: &Path, top: &Path) -> PathBuf {
    let path = fs::canonicalize(top).unwrap();
    target
        .join(&wrapper.trees)
        .join(format!(
            "v2{}",
            path.to_string_lossy()
                .replace('~', "~t")
                .replace('+', "~p")
                .replace('/', &wrapper.mark)
        ))
        .join(&wrapper.tree_lock)
}

/// Runs the wrapper's copy in checkout `top` from `working`, with `target` as `CARGO_TARGET_DIR` and the stand-ins first
/// on `PATH`.
fn run(dir: &Path, top: &Path, working: &Path, target: &Path, wrapper: &Wrapper) -> Output {
    let path = format!("{}:{}", dir.join(STUBS).display(), std::env::var("PATH").unwrap());
    let mut command = Command::new("zsh");
    command
        .arg(top.join("tools/rs").join(WRAPPER))
        .current_dir(working)
        .env("PATH", path)
        .env("CARGO_TARGET_DIR", target)
        .env(RECORDS_ENV, dir.join(RECORDS))
        .env(BIN_SOURCE_ENV, dir.join(BIN_STAND_IN))
        .env(TREE_LOCK_ENV, tree_lock(wrapper, target, top))
        .env_remove(&wrapper.build_phase)
        .env_remove(HELD_ENV);
    for name in GIT_REPO_ENVS {
        command.env_remove(name);
    }
    command.output().unwrap()
}

#[test]
fn the_build_runs_under_slots_and_stdout_is_the_binarys() {
    let wrapper = wrapper();
    let dir = test_dir("wrapper-hold");
    fs::create_dir_all(dir.join(RECORDS)).unwrap();
    let top = dir.join(CHECKOUT);
    install(&top.join("tools/rs").join(WRAPPER), &wrapper.text);
    stubs(&dir, &top, &wrapper);
    let init = Command::new("git")
        .args(["init", "-q"])
        .current_dir(&top)
        .status()
        .unwrap();
    assert!(init.success(), "git init in {}", top.display());
    let working = top.join(WORKING);
    fs::create_dir_all(&working).unwrap();
    let target = dir.join(OWN_TARGET);

    let out = run(&dir, &top, &working, &target, &wrapper);
    let stdout = String::from_utf8_lossy(&out.stdout);
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert!(out.status.success(), "{WRAPPER} failed: {stderr}");
    let expected = format!("{}\n", fs::canonicalize(&working).unwrap().display());
    assert_eq!(
        stdout, expected,
        "{WRAPPER}'s stdout isn't its binary's one line from the working folder"
    );
    assert!(stderr.is_empty(), "{WRAPPER} wrote to stderr: {stderr}");
    assert_eq!(
        record(&dir, HOLD_RECORD),
        [format!("slots {} {QUIET}", wrapper.hold_profile)],
        "{WRAPPER} didn't call {} once as `slots {} {QUIET}`",
        wrapper.hold,
        wrapper.hold_profile
    );
    assert!(
        tree_lock(&wrapper, &target, &top).is_file(),
        "{WRAPPER} made no tree lock before its holder ran"
    );
    assert_eq!(
        record(&dir, LOCK_RECORD),
        [FREE],
        "{WRAPPER} took its tree lock before its slots"
    );
    assert_eq!(
        record(&dir, CARGO_RECORD),
        [format!("{HELD} {SET}")],
        "{WRAPPER}'s cargo build didn't run once inside its holder with {} set",
        wrapper.build_phase
    );
    assert_eq!(
        record(&dir, RUN_RECORD),
        [""],
        "{WRAPPER}'s binary didn't run once, outside its holder"
    );
}

#[test]
fn the_shared_target_is_refused() {
    let wrapper = wrapper();
    let shared = value(&wrapper.text, SHARED_KEY);
    let refused: i32 = value(&wrapper.text, REFUSED_KEY).parse().unwrap();
    let dir = test_dir("wrapper-refusal");
    fs::create_dir_all(dir.join(RECORDS)).unwrap();
    let top = dir.join(CHECKOUT);
    install(&top.join("tools/rs").join(WRAPPER), &wrapper.text);
    stubs(&dir, &top, &wrapper);
    let out = run(&dir, &top, &top, Path::new(&format!("{shared}/")), &wrapper);
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert_eq!(
        out.status.code(),
        Some(refused),
        "{WRAPPER} took the shared target: {stderr}"
    );
    assert_eq!(
        stderr.lines().count(),
        1,
        "{WRAPPER}'s refusal isn't one line: {stderr}"
    );
    assert!(out.stdout.is_empty(), "{WRAPPER} wrote to stdout on a refusal");
    assert!(
        record(&dir, HOLD_RECORD).is_empty(),
        "{WRAPPER} ran its holder before refusing"
    );
    assert!(
        record(&dir, CARGO_RECORD).is_empty(),
        "{WRAPPER} ran cargo before refusing"
    );
}

/// A `mv` that fails like GNU's when its source and target are the same file, and otherwise moves.
const GNU_MV: &str = "#!/bin/sh\nfor a; do src=$dst; dst=$a; done\nif [ \"$src\" -ef \"$dst\" ]; then\n  \
    echo \"mv: '$src' and '$dst' are the same file\" >&2\n  exit 1\nfi\nexec /bin/mv \"$@\"\n";

#[test]
fn a_rerun_with_the_same_binary_leaves_no_temp_link() {
    let wrapper = wrapper();
    let dir = test_dir("wrapper-same-file");
    fs::create_dir_all(dir.join(RECORDS)).unwrap();
    let top = dir.join(CHECKOUT);
    install(&top.join("tools/rs").join(WRAPPER), &wrapper.text);
    stubs(&dir, &top, &wrapper);
    write(&dir.join(STUBS).join("mv"), GNU_MV, 0o755);
    let init = Command::new("git")
        .args(["init", "-q"])
        .current_dir(&top)
        .status()
        .unwrap();
    assert!(init.success(), "git init in {}", top.display());
    let working = top.join(WORKING);
    fs::create_dir_all(&working).unwrap();
    let target = dir.join(OWN_TARGET);
    let folder = tree_lock(&wrapper, &target, &top).parent().unwrap().to_path_buf();
    for round in 1..=2 {
        let out = run(&dir, &top, &working, &target, &wrapper);
        let stderr = String::from_utf8_lossy(&out.stderr);
        assert!(out.status.success(), "{WRAPPER} (run {round}) failed: {stderr}");
        let left: Vec<String> = fs::read_dir(&folder)
            .unwrap()
            .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
            .filter(|name| {
                name.strip_prefix(&format!("{}.", wrapper.bin))
                    .is_some_and(|rest| !rest.is_empty() && rest.chars().all(|c| c.is_ascii_digit()))
            })
            .collect();
        assert!(left.is_empty(), "{WRAPPER} (run {round}) left temp links {left:?}");
    }
}
