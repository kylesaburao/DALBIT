//! The wrapper in `tools/rs/bin` whose `CRATE=` line names this test's crate runs the build of its own checkout and
//! clears the folders of checkouts that are gone. Two fixture checkouts, A and B, each a git repo with a `tools/rs`
//! workspace whose library crate `marker` holds the checkout's name and whose crate of this test's name prints it from
//! the wrapper's binary, both written before any build, share one private target folder (`CARGO_TARGET_DIR`). The
//! wrapper builds under its holder (its `HOLD=` line, `bin/mhold`), so each fixture also has a copy of the real holder
//! wrapper and a stand-in of the holder's crate that runs the command after `--` and takes no slot: the machine's pool
//! is never touched.
//!
//! - `each_checkout_runs_its_own_build`: running the real wrapper in A, B, A, B, each run prints its own checkout's
//!   name and nothing on stderr. It catches a shared cargo target: cargo's unit for a workspace crate is the same in
//!   every checkout of the workspace and is fresh by file times, so B's first run finds A's build fresh (B's files are
//!   older than it) and prints A. The marker sits in a library so a fix that only picks another path for the binary
//!   still fails. It also catches a build folder whose path rustc's strip can't take, which prints a warning on every
//!   run that callers reading the wrapper's output with its stderr (`tools/land.sh`) take for its first line.
//! - `a_vanished_checkouts_folder_goes`: after B's checkout is removed, a run in A removes B's folder in the wrapper's
//!   trees folder and keeps A's and a folder not named by a path. It catches folders piling up for every removed
//!   worktree (each mjob job adds one), and a cleanup that reaches past checkout folders.
//! - `another_checkouts_build_holds_nothing_up`: while A's wrapper is inside its build (A's crate has a build script
//!   that signals through one FIFO and waits on another), the shared lock is free, A's own lock is held (so a second
//!   run in A waits for this one), and a run in B builds, prints B and clears a vanished checkout's folder. It catches a
//!   lock held across the build that every checkout shares, which makes one checkout's cold build hold up every
//!   other checkout's wrapper (and land.sh with it), and a build in a checkout that no longer serialises its own runs.
//! - `the_shared_folder_itself_is_refused`: the real wrapper, run with `CARGO_TARGET_DIR` at its `SHARED_TARGET` as
//!   written, with one or two trailing `/` and in its `TMP_LINK` form, exits with its `REFUSED_EXIT` and one stderr line
//!   naming the rule and the allowed route, before anything else; at a folder inside `SHARED_TARGET` it goes on. It
//!   catches a caller whose `CARGO_TARGET_DIR` points its own cargo runs at the target every checkout would share. Each
//!   run is in a folder outside any git repo, so a wrapper that goes on stops at `git rev-parse`, before any build.
//!
//! - `a_hit_in_a_new_worktree_runs_without_cargo`: after A's build is committed and stored in the prebuilt cache
//!   (tools/rs/README.md "prebuilt"), a new worktree of A, run with a cargo on `PATH` that only records that it ran,
//!   prints A, nothing on stderr, and never calls cargo. It catches a cache that isn't shared by every checkout of the
//!   repo, a key that names the checkout, and a hit that still builds.
//! - `a_source_change_misses`: an uncommitted edit to the marker, then a committed one, each print the new name: a
//!   key that misses a dirty tree, or a committed change, runs the stored build of other sources.
//! - `a_corrupt_entry_never_runs`: with the stored binary's byte flipped in place (its size kept), then cut to half,
//!   each run takes the build path (the recording cargo ran) rather than run the entry; with the real cargo it then
//!   rebuilds and prints A. It catches a hit that trusts an entry's name without its digest.
//! - `a_rerun_with_the_same_binary_leaves_no_temp_link`: with a `mv` first on `PATH` that fails like GNU's when its
//!   source and target are one file, three runs after A's build is stored (a cache hit, a rebuild of unchanged sources, a hit
//!   again) all succeed and leave no `<binary>.<pid>` temp link in A's folder. It catches a refresh of the
//!   binary's link that moves a temp link onto the link it already shares an inode with, which fails every rerun on
//!   Linux and leaves the temp link behind on a cache hit.
//!
//! The whichsuites crate runs this file too, for its own wrapper.
//! Run: cargo test -p suites --test wrapper_tree_test (or -p whichsuites)
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output, Stdio};

/// The wrappers' folder, beside the crates in the workspace.
const WRAPPERS_DIR: &str = "bin";
/// A wrapper's lines naming the crate it builds, its binary, its trees folder, the mark that stands for `/` in a
/// checkout folder's name, its shared lock and a checkout folder's lock.
const CRATE_KEY: &str = "CRATE=";
const BIN_KEY: &str = "BIN_NAME=";
const TREES_KEY: &str = "TREES_DIR=";
const TREE_PATH_KEY: &str = "TREE_PATH=";
const PREFIX_KEY: &str = "TREE_PREFIX=";
const MARK_KEY: &str = "PATH_MARK=";
const LOCK_KEY: &str = "LOCK_NAME=";
const TREE_LOCK_KEY: &str = "TREE_LOCK=";
/// A wrapper's lines naming the machine's shared build folder, the link and the folder it reads as one (`/tmp` and
/// `/private/tmp`), and its refusal's exit code.
const SHARED_KEY: &str = "SHARED_TARGET=";
const TMP_LINK_KEY: &str = "TMP_LINK=";
const TMP_REAL_KEY: &str = "TMP_REAL=";
const REFUSED_EXIT_KEY: &str = "REFUSED_EXIT=";
/// The refusal's line: what it says is wrong, the rule it names and its allowed route.
const REFUSAL_WHAT: &str = "CARGO_TARGET_DIR is the shared folder";
const REFUSAL_RULE: &str = "docs/BUILDER.md";
const REFUSAL_ROUTE: &str = "leave CARGO_TARGET_DIR unset";
const REFUSAL_OWN: &str = "or use a folder of your own";
/// Stops git's search for a repo above a folder.
const GIT_CEILING_ENV: &str = "GIT_CEILING_DIRECTORIES";
/// git's variables that name a repo outright, removed so a run outside any repo stays outside one.
const GIT_REPO_ENVS: [&str; 2] = ["GIT_DIR", "GIT_WORK_TREE"];
/// The wrapper's line naming its holder, a wrapper beside it in the workspace.
const HOLD_KEY: &str = "HOLD=";
/// The wrapper's line naming the prebuilt cache's helper, beside it, and the helper's lines naming the cache's folder at
/// the main checkout's root, its own folder there, and an entry's binary.
const PREBUILT_KEY: &str = "PREBUILT=";
const CACHE_DIR_KEY: &str = "PB_CACHE_DIR=";
const CACHE_FOLDER_KEY: &str = "PB_FOLDER=";
const ENTRY_EXE_KEY: &str = "PB_ENTRY_EXE=";
/// git's identity for the fixtures' commits.
const GIT_IDENTITY: [&str; 4] = [
    "-c",
    "user.name=wrapper-tree-test",
    "-c",
    "user.email=wrapper-tree-test@invalid",
];
/// The fixture's ignore file, which keeps the cache out of its commits.
const GITIGNORE: (&str, &str) = (".gitignore", "/cache/\n");
/// The recording cargo's folder in a fixture, its record, and its exit code.
const NO_CARGO: &str = "no-cargo";
const CARGO_RECORD: &str = "cargo-ran";
const NO_CARGO_EXIT: i32 = 97;
/// A new worktree of A, beside it.
const WORKTREE: &str = "A2";
/// The holder's stand-in: runs the command after this argument with the holder's environment as it is.
const HOLD_STAND_IN: &str = "fn main() {\n    let args: Vec<std::ffi::OsString> = std::env::args_os().collect();\n    \
    let start = args.iter().position(|a| a == \"--\").map_or(args.len(), |i| i + 1);\n    let status = \
    std::process::Command::new(&args[start]).args(&args[start + 1..]).status().unwrap();\n    \
    std::process::exit(status.code().unwrap_or(1));\n}\n";
/// The fixture's library crate, which holds the checkout's name.
const MARKER: &str = "marker";
/// The fixture checkouts, in the order of the first runs: B's first run is the one a shared target gets wrong.
const TREES: [&str; 2] = ["A", "B"];
/// Copied from the real workspace so the fixture builds with the pinned toolchain.
const TOOLCHAIN_FILE: &str = "rust-toolchain.toml";
/// A folder in the trees folder that no checkout path names: the cleanup leaves it.
const STRAY: &str = "stray";
/// A checkout folder's name whose path doesn't exist, after the mark: the cleanup removes it.
const VANISHED: &str = "vanished-checkout";
/// The FIFOs A's build script signals its start through and waits on, in the fixture's root.
const STARTED_FIFO: &str = "started";
const RELEASE_FIFO: &str = "release";
/// What A's build script writes to the start FIFO; an empty read means A's wrapper ended before its build.
const STARTED: &str = "building";

/// The wrapper under test, read from its own lines.
struct Wrapper {
    file: String,
    bin: String,
    trees: String,
    mark: String,
    tree_path: String,
    prefix: String,
    lock: String,
    tree_lock: String,
    shared: String,
    tmp_link: String,
    tmp_real: String,
    refused_exit: i32,
    /// The prebuilt cache's helper beside the wrapper, its cache folder at the main checkout's root, its own folder
    /// there and an entry's binary.
    prebuilt: String,
    cache_dir: String,
    cache_folder: String,
    entry_exe: String,
    /// The holder wrapper's path in the workspace, its crate and its binary.
    hold: String,
    hold_crate: String,
    hold_bin: String,
}

/// The real workspace, `tools/rs`: the parent of this crate's folder.
fn workspace() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).parent().unwrap().to_path_buf()
}

/// The value after `key` on the line that starts with it, up to whitespace or a comment.
fn value(text: &str, key: &str) -> Option<String> {
    text.lines().find_map(|line| {
        let rest = line.trim_start().strip_prefix(key)?;
        rest.split(|c: char| c.is_whitespace() || c == '#')
            .next()
            .map(str::to_owned)
    })
}

/// The wrapper whose `CRATE=` names this test's crate.
fn wrapper() -> Wrapper {
    let krate = env!("CARGO_PKG_NAME");
    let dir = workspace().join(WRAPPERS_DIR);
    for entry in fs::read_dir(&dir).unwrap() {
        let path = entry.unwrap().path();
        let Ok(text) = fs::read_to_string(&path) else { continue };
        if value(&text, CRATE_KEY).as_deref() == Some(krate) {
            let named = |key: &str| value(&text, key).unwrap_or_else(|| panic!("{} has no {key} line", path.display()));
            let hold = named(HOLD_KEY);
            let hold_text = fs::read_to_string(workspace().join(&hold)).unwrap();
            let hold_named = |key: &str| value(&hold_text, key).unwrap_or_else(|| panic!("{hold} has no {key} line"));
            let prebuilt = named(PREBUILT_KEY);
            let helper = fs::read_to_string(dir.join(&prebuilt)).unwrap();
            let helper_named =
                |key: &str| value(&helper, key).unwrap_or_else(|| panic!("{prebuilt} has no {key} line"));
            let tree_path = named(TREE_PATH_KEY);
            let prefix = value(&fs::read_to_string(dir.join(&tree_path)).unwrap(), PREFIX_KEY).unwrap();
            return Wrapper {
                prefix,
                tree_path,
                cache_dir: helper_named(CACHE_DIR_KEY),
                cache_folder: helper_named(CACHE_FOLDER_KEY),
                entry_exe: helper_named(ENTRY_EXE_KEY),
                prebuilt,
                hold_crate: hold_named(CRATE_KEY),
                hold_bin: hold_named(BIN_KEY),
                hold,
                file: path.file_name().unwrap().to_string_lossy().into_owned(),
                bin: named(BIN_KEY),
                trees: named(TREES_KEY),
                mark: named(MARK_KEY),
                lock: named(LOCK_KEY),
                tree_lock: named(TREE_LOCK_KEY),
                shared: named(SHARED_KEY),
                tmp_link: named(TMP_LINK_KEY),
                tmp_real: named(TMP_REAL_KEY),
                refused_exit: named(REFUSED_EXIT_KEY).parse().unwrap(),
            };
        }
    }
    panic!("no wrapper in {} names crate {krate}", dir.display());
}

fn write(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

/// Writes checkout `name` under `root`: a git repo whose `tools/rs` has the marker library, this test's crate with the
/// wrapper's binary, and a copy of the real wrapper.
fn checkout(root: &Path, name: &str, wrapper: &Wrapper) -> PathBuf {
    let krate = env!("CARGO_PKG_NAME");
    let top = root.join(name);
    let rs = top.join("tools/rs");
    write(
        &rs.join("Cargo.toml"),
        &format!(
            "[workspace]\nresolver = \"3\"\nmembers = [\"{MARKER}\", \"{krate}\", \"{}\"]\n",
            wrapper.hold_crate
        ),
    );
    write(
        &rs.join(&wrapper.hold_crate).join("Cargo.toml"),
        &format!(
            "[package]\nname = \"{}\"\nversion = \"0.1.0\"\nedition = \"2024\"\n\n[[bin]]\nname = \"{}\"\n\
             path = \"src/main.rs\"\n",
            wrapper.hold_crate, wrapper.hold_bin
        ),
    );
    write(&rs.join(&wrapper.hold_crate).join("src/main.rs"), HOLD_STAND_IN);
    write(
        &rs.join(&wrapper.hold),
        &fs::read_to_string(workspace().join(&wrapper.hold)).unwrap(),
    );
    fs::set_permissions(
        rs.join(&wrapper.hold),
        fs::metadata(workspace().join(&wrapper.hold)).unwrap().permissions(),
    )
    .unwrap();
    fs::copy(workspace().join(TOOLCHAIN_FILE), rs.join(TOOLCHAIN_FILE)).unwrap();
    write(
        &rs.join(MARKER).join("Cargo.toml"),
        &format!("[package]\nname = \"{MARKER}\"\nversion = \"0.1.0\"\nedition = \"2024\"\n"),
    );
    write(
        &rs.join(MARKER).join("src/lib.rs"),
        &format!("pub const TREE: &str = \"{name}\";\n"),
    );
    write(
        &rs.join(krate).join("Cargo.toml"),
        &format!(
            "[package]\nname = \"{krate}\"\nversion = \"0.1.0\"\nedition = \"2024\"\n\n[[bin]]\nname = \"{}\"\n\
             path = \"src/main.rs\"\n\n[dependencies]\n{MARKER} = {{ path = \"../{MARKER}\" }}\n",
            wrapper.bin
        ),
    );
    write(
        &rs.join(krate).join("src/main.rs"),
        &format!("fn main() {{\n    println!(\"{{}}\", {MARKER}::TREE);\n}}\n"),
    );
    for file in [&wrapper.file, &wrapper.prebuilt, &wrapper.tree_path] {
        write(
            &rs.join(WRAPPERS_DIR).join(file),
            &fs::read_to_string(workspace().join(WRAPPERS_DIR).join(file)).unwrap(),
        );
    }
    write(&top.join(GITIGNORE.0), GITIGNORE.1);
    let init = Command::new("git")
        .args(["init", "-q"])
        .current_dir(&top)
        .status()
        .unwrap();
    assert!(init.success(), "git init in {}", top.display());
    top
}

/// A fresh fixture for `test`: its root, the shared target in it, and checkouts A and B.
fn fixture(test: &str, wrapper: &Wrapper) -> (PathBuf, PathBuf, Vec<PathBuf>) {
    let root = std::env::temp_dir().join(format!(
        "wrapper-tree-{}-{test}-{}",
        env!("CARGO_PKG_NAME"),
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&root);
    let tops = TREES.iter().map(|name| checkout(&root, name, wrapper)).collect();
    let target = root.join("target");
    (root, target, tops)
}

/// The wrapper's copy in checkout `top`, as a command with `target` as the shared folder.
fn command(wrapper: &Wrapper, top: &Path, target: &Path) -> Command {
    let mut command = Command::new("zsh");
    command
        .arg(top.join("tools/rs").join(WRAPPERS_DIR).join(&wrapper.file))
        .current_dir(top)
        .env("CARGO_TARGET_DIR", target);
    command
}

/// Runs the wrapper's copy in checkout `top` with `target` as the shared folder; it must succeed.
fn run(wrapper: &Wrapper, top: &Path, target: &Path) -> Output {
    let out = command(wrapper, top, target).output().unwrap();
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert!(
        out.status.success(),
        "{} in {} failed: {stderr}",
        wrapper.file,
        top.display()
    );
    out
}

/// Checkout `top`'s folder in the wrapper's trees folder: its path as git gives it, with the mark for each `/`.
fn tree_folder(wrapper: &Wrapper, target: &Path, top: &Path) -> PathBuf {
    let path = fs::canonicalize(top).unwrap();
    let encoded = path
        .to_string_lossy()
        .replace('~', "~t")
        .replace('+', "~p")
        .replace('/', &wrapper.mark);
    target.join(&wrapper.trees).join(format!("{}{encoded}", wrapper.prefix))
}

#[test]
fn each_checkout_runs_its_own_build() {
    let wrapper = wrapper();
    let (root, target, tops) = fixture("own", &wrapper);
    for round in 1..=2 {
        for (name, top) in TREES.iter().zip(&tops) {
            let out = run(&wrapper, top, &target);
            let printed = String::from_utf8_lossy(&out.stdout);
            let file = &wrapper.file;
            assert_eq!(
                printed.trim(),
                *name,
                "{file} in checkout {name} (run {round}) ran another checkout's build"
            );
            let stderr = String::from_utf8_lossy(&out.stderr);
            assert!(
                stderr.is_empty(),
                "{file} in checkout {name} (run {round}) wrote to stderr: {stderr}"
            );
        }
    }
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn a_vanished_checkouts_folder_goes() {
    let wrapper = wrapper();
    let (root, target, tops) = fixture("gone", &wrapper);
    for top in &tops {
        run(&wrapper, top, &target);
    }
    let folders: Vec<PathBuf> = tops.iter().map(|top| tree_folder(&wrapper, &target, top)).collect();
    for folder in &folders {
        assert!(folder.is_dir(), "no checkout folder {}", folder.display());
    }
    let stray = target.join(&wrapper.trees).join(STRAY);
    fs::create_dir_all(&stray).unwrap();
    fs::remove_dir_all(&tops[1]).unwrap();
    run(&wrapper, &tops[0], &target);
    assert!(
        !folders[1].exists(),
        "{} kept the folder of removed checkout B",
        wrapper.file
    );
    assert!(folders[0].is_dir(), "{} removed live checkout A's folder", wrapper.file);
    assert!(
        stray.is_dir(),
        "{} removed a folder no checkout path names",
        wrapper.file
    );
    let _ = fs::remove_dir_all(&root);
}

/// Whether lock file `file` is free now: one try with no wait, by zsh as the wrappers take it (creating the file first,
/// as they do).
fn lock_free(file: &Path) -> bool {
    Command::new("zsh")
        .args([
            "-c",
            "zmodload zsh/system && : >> $1 && zsystem flock -t 0 -f fd $1 2>/dev/null",
            "zsh",
        ])
        .arg(file)
        .status()
        .unwrap()
        .success()
}

#[test]
fn another_checkouts_build_holds_nothing_up() {
    let wrapper = wrapper();
    let file = &wrapper.file;
    let (root, target, tops) = fixture("lock", &wrapper);
    let (started, release) = (root.join(STARTED_FIFO), root.join(RELEASE_FIFO));
    for fifo in [&started, &release] {
        let made = Command::new("mkfifo").arg(fifo).status().unwrap();
        assert!(made.success(), "mkfifo {}", fifo.display());
    }
    // A's build script: opening the start FIFO waits for the test to read it, and reading the release FIFO waits for
    // the test to write it, so A's wrapper is inside its build from the signal until the release.
    write(
        &tops[0].join("tools/rs").join(env!("CARGO_PKG_NAME")).join("build.rs"),
        &format!(
            "fn main() {{\n    std::fs::write({:?}, {STARTED:?}).unwrap();\n    let _ = std::fs::read({:?});\n}}\n",
            started.to_string_lossy(),
            release.to_string_lossy()
        ),
    );
    let a = command(&wrapper, &tops[0], &target)
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let watched = started.clone();
    let a_done = std::thread::spawn(move || {
        let out = a.wait_with_output().unwrap();
        // Opening a FIFO read-write never waits, and it ends a read of the start FIFO that A's wrapper left waiting.
        drop(fs::OpenOptions::new().read(true).write(true).open(&watched));
        out
    });
    if fs::read_to_string(&started).unwrap() != STARTED {
        let out = a_done.join().unwrap();
        panic!(
            "{file} in A ended before its build: {}",
            String::from_utf8_lossy(&out.stderr)
        );
    }
    let shared_free = lock_free(&target.join(&wrapper.lock));
    let a_folder = tree_folder(&wrapper, &target, &tops[0]);
    let a_lock_held = !lock_free(&a_folder.join(&wrapper.tree_lock));
    let vanished = target
        .join(&wrapper.trees)
        .join(format!("{}{}{VANISHED}", wrapper.prefix, wrapper.mark));
    fs::create_dir_all(&vanished).unwrap();
    // B's run waits on the shared lock when A's build holds it, so it runs only when that lock is free.
    let b = shared_free.then(|| command(&wrapper, &tops[1], &target).output().unwrap());
    fs::write(&release, "").unwrap();
    let a = a_done.join().unwrap();
    assert!(
        shared_free,
        "{file} holds its shared lock through a checkout's build: every other checkout's run waits for it"
    );
    assert!(
        a_lock_held,
        "{file} builds without its checkout's own lock: two runs in one checkout don't wait for each other"
    );
    let b = b.unwrap();
    assert!(
        b.status.success(),
        "{file} in B failed during A's build: {}",
        String::from_utf8_lossy(&b.stderr)
    );
    assert_eq!(String::from_utf8_lossy(&b.stdout).trim(), TREES[1]);
    assert!(!vanished.exists(), "{file} in B kept a vanished checkout's folder");
    assert!(
        a.status.success(),
        "{file} in A failed: {}",
        String::from_utf8_lossy(&a.stderr)
    );
    assert_eq!(String::from_utf8_lossy(&a.stdout).trim(), TREES[0]);
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn the_shared_folder_itself_is_refused() {
    let wrapper = wrapper();
    let file = &wrapper.file;
    let root = std::env::temp_dir().join(format!(
        "wrapper-tree-{}-refuse-{}",
        env!("CARGO_PKG_NAME"),
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    let real = workspace().join(WRAPPERS_DIR).join(file);
    let run = |target: &str| {
        let mut command = Command::new("zsh");
        command
            .arg(&real)
            .current_dir(&root)
            .env("CARGO_TARGET_DIR", target)
            .env(GIT_CEILING_ENV, root.parent().unwrap());
        for name in GIT_REPO_ENVS {
            command.env_remove(name);
        }
        command.output().unwrap()
    };
    let shared = &wrapper.shared;
    let linked = shared.replacen(&wrapper.tmp_real, &wrapper.tmp_link, 1);
    assert_ne!(
        &linked, shared,
        "{file}'s SHARED_TARGET {shared} is not under {}",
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
        let out = run(form);
        let stderr = String::from_utf8_lossy(&out.stderr);
        assert_eq!(
            out.status.code(),
            Some(wrapper.refused_exit),
            "{file} with CARGO_TARGET_DIR={form} wasn't refused: {stderr}"
        );
        assert!(
            out.stdout.is_empty(),
            "{file} with CARGO_TARGET_DIR={form} wrote to stdout"
        );
        let lines: Vec<&str> = stderr.lines().collect();
        assert_eq!(lines.len(), 1, "{file}'s refusal for {form} isn't one line: {stderr}");
        let line = lines[0];
        assert!(
            line.starts_with(&format!("{}: {REFUSAL_WHAT}", wrapper.bin)),
            "{file}: {line}"
        );
        for part in [REFUSAL_RULE, REFUSAL_ROUTE, REFUSAL_OWN] {
            assert!(line.contains(part), "{file}'s refusal doesn't say {part:?}: {line}");
        }
    }
    let inside = format!("{shared}/{}", wrapper.trees);
    let out = run(&inside);
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert!(
        !stderr.contains(REFUSAL_WHAT),
        "{file} refused a folder inside the shared folder, {inside}: {stderr}"
    );
    let _ = fs::remove_dir_all(&root);
}

/// Runs git in `dir` with the fixture's identity; it must succeed.
fn git(dir: &Path, args: &[&str]) {
    let status = Command::new("git")
        .args(GIT_IDENTITY)
        .args(args)
        .current_dir(dir)
        .status()
        .unwrap();
    assert!(status.success(), "git {args:?} in {}", dir.display());
}

/// The prebuilt cache's entries for the wrapper's binary in checkout `top`'s cache.
fn entries(wrapper: &Wrapper, top: &Path) -> Vec<PathBuf> {
    let folder = top.join(&wrapper.cache_dir).join(&wrapper.cache_folder);
    let prefix = format!("{}.", wrapper.bin);
    let Ok(list) = fs::read_dir(&folder) else {
        return Vec::new();
    };
    list.map(|entry| entry.unwrap().path())
        .filter(|path| {
            let name = path.file_name().unwrap().to_string_lossy();
            name.strip_prefix(&prefix)
                .is_some_and(|rest| !rest.is_empty() && rest.chars().all(|c| c.is_ascii_hexdigit()))
        })
        .collect()
}

/// A fixture whose checkout A has its build committed and stored: A's first run builds (cargo writes A's lock during
/// it, so that build isn't stored), the commit takes the lock, and the second run stores the build.
fn stored(test: &str, wrapper: &Wrapper) -> (PathBuf, PathBuf, PathBuf) {
    let (root, target, tops) = fixture(test, wrapper);
    let top = tops[0].clone();
    run(wrapper, &top, &target);
    git(&top, &["add", "-A"]);
    git(&top, &["commit", "-q", "-m", "fixture"]);
    run(wrapper, &top, &target);
    assert_eq!(
        entries(wrapper, &top).len(),
        1,
        "{} stored no entry for a committed, built checkout",
        wrapper.file
    );
    (root, target, top)
}

/// Runs the wrapper's copy in checkout `top` with a cargo on `PATH` that records that it ran and fails, so only a hit
/// succeeds.
fn run_without_cargo(wrapper: &Wrapper, root: &Path, top: &Path, target: &Path) -> Output {
    let stubs = root.join(NO_CARGO);
    let cargo = stubs.join("cargo");
    write(
        &cargo,
        &format!("#!/bin/sh\n: > {:?}\nexit {NO_CARGO_EXIT}\n", root.join(CARGO_RECORD)),
    );
    let made = Command::new("chmod").arg("+x").arg(&cargo).status().unwrap();
    assert!(made.success(), "chmod {}", cargo.display());
    let path = format!("{}:{}", stubs.display(), std::env::var("PATH").unwrap());
    command(wrapper, top, target).env("PATH", path).output().unwrap()
}

#[test]
fn a_hit_in_a_new_worktree_runs_without_cargo() {
    let wrapper = wrapper();
    let file = &wrapper.file;
    let (root, target, top) = stored("hit", &wrapper);
    let worktree = root.join(WORKTREE);
    git(&top, &["worktree", "add", "-q", "--detach", worktree.to_str().unwrap()]);
    let out = run_without_cargo(&wrapper, &root, &worktree, &target);
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert!(
        !root.join(CARGO_RECORD).exists(),
        "{file} in a new worktree at A's sources called cargo: {stderr}"
    );
    assert!(out.status.success(), "{file} in a new worktree failed: {stderr}");
    assert_eq!(String::from_utf8_lossy(&out.stdout).trim(), TREES[0]);
    assert!(stderr.is_empty(), "{file} in a new worktree wrote to stderr: {stderr}");
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn a_source_change_misses() {
    let wrapper = wrapper();
    let file = &wrapper.file;
    let (root, target, top) = stored("change", &wrapper);
    let lib = top.join("tools/rs").join(MARKER).join("src/lib.rs");
    for (name, commit) in [("dirty", false), ("committed", true)] {
        write(&lib, &format!("pub const TREE: &str = \"{name}\";\n"));
        if commit {
            git(&top, &["commit", "-q", "-a", "-m", name]);
        }
        let out = run(&wrapper, &top, &target);
        assert_eq!(
            String::from_utf8_lossy(&out.stdout).trim(),
            name,
            "{file} ran a stored build of other sources after a {name} change"
        );
    }
    let _ = fs::remove_dir_all(&root);
}

/// A change made in place to a stored binary's bytes.
type Corruption = fn(&mut Vec<u8>);

#[test]
fn a_corrupt_entry_never_runs() {
    let wrapper = wrapper();
    let file = &wrapper.file;
    let (root, target, top) = stored("corrupt", &wrapper);
    let corruptions: [(&str, Corruption); 2] = [
        ("a flipped byte", |bytes| {
            let middle = bytes.len() / 2;
            bytes[middle] ^= 0xff;
        }),
        ("a cut to half", |bytes| bytes.truncate(bytes.len() / 2)),
    ];
    for (what, corrupt) in corruptions {
        let entry = entries(&wrapper, &top);
        assert_eq!(entry.len(), 1, "{file} has no single entry before {what}");
        let exe = entry[0].join(&wrapper.entry_exe);
        let mut bytes = fs::read(&exe).unwrap();
        corrupt(&mut bytes);
        fs::write(&exe, bytes).unwrap();
        let _ = fs::remove_file(root.join(CARGO_RECORD));
        let out = run_without_cargo(&wrapper, &root, &top, &target);
        assert!(
            root.join(CARGO_RECORD).exists(),
            "{file} ran an entry with {what} instead of building: {}",
            String::from_utf8_lossy(&out.stderr)
        );
        let out = run(&wrapper, &top, &target);
        assert_eq!(
            String::from_utf8_lossy(&out.stdout).trim(),
            TREES[0],
            "{file} didn't rebuild after {what}"
        );
    }
    let _ = fs::remove_dir_all(&root);
}

/// A `mv` that fails like GNU's when its source and target are the same file, and otherwise moves.
const GNU_MV: &str = "#!/bin/sh\nfor a; do src=$dst; dst=$a; done\nif [ \"$src\" -ef \"$dst\" ]; then\n  \
    echo \"mv: '$src' and '$dst' are the same file\" >&2\n  exit 1\nfi\nexec /bin/mv \"$@\"\n";
/// The folder of that `mv` in a fixture.
const GNU_MV_DIR: &str = "gnu-mv";

#[test]
fn a_rerun_with_the_same_binary_leaves_no_temp_link() {
    let wrapper = wrapper();
    let file = &wrapper.file;
    let (root, target, top) = stored("same-file", &wrapper);
    let mv = root.join(GNU_MV_DIR).join("mv");
    write(&mv, GNU_MV);
    let made = Command::new("chmod").arg("+x").arg(&mv).status().unwrap();
    assert!(made.success(), "chmod {}", mv.display());
    let path = format!("{}:{}", mv.parent().unwrap().display(), std::env::var("PATH").unwrap());
    let folder = tree_folder(&wrapper, &target, &top);
    for round in 1..=3 {
        // Runs 1 and 3 take the cache; with the entry gone, run 2 builds unchanged sources, so cargo leaves the same
        // binary under its target and the wrapper's link already shares its inode.
        if round == 2 {
            for entry in entries(&wrapper, &top) {
                fs::remove_dir_all(entry).unwrap();
            }
        }
        let out = command(&wrapper, &top, &target).env("PATH", &path).output().unwrap();
        let stderr = String::from_utf8_lossy(&out.stderr);
        assert!(out.status.success(), "{file} (run {round}) failed: {stderr}");
        let left: Vec<String> = fs::read_dir(&folder)
            .unwrap()
            .map(|e| e.unwrap().file_name().to_string_lossy().into_owned())
            .filter(|name| {
                name.strip_prefix(&format!("{}.", wrapper.bin))
                    .is_some_and(|rest| !rest.is_empty() && rest.chars().all(|c| c.is_ascii_digit()))
            })
            .collect();
        assert!(
            left.is_empty(),
            "{file} (run {round}) left temp links {left:?} in {}",
            folder.display()
        );
    }
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn ignored_include_and_indeterminate_git_never_store() {
    let wrapper = wrapper();
    for ignored in [true, false] {
        let (root, target, tops) = fixture(if ignored { "ignored" } else { "indeterminate" }, &wrapper);
        let top = &tops[0];
        let src = top.join("tools/rs").join(MARKER).join("src");
        write(
            &src.join("lib.rs"),
            "pub const TREE: &str = include_str!(\"local.txt\");\n",
        );
        write(&src.join("local.txt"), TREES[0]);
        if ignored {
            write(&top.join(".git/info/exclude"), "local.txt\n");
        }
        run(&wrapper, top, &target);
        git(top, &["add", "-A"]);
        git(top, &["commit", "-q", "-m", "fixture"]);
        let mut cmd = command(&wrapper, top, &target);
        if !ignored {
            let stub = root.join("git");
            write(
                &stub,
                "#!/bin/sh\nif [ \"$3\" = check-ignore ]; then exit 128; fi\nPATH=$REAL_PATH exec git \"$@\"\n",
            );
            assert!(Command::new("chmod").arg("+x").arg(stub).status().unwrap().success());
            let path = std::env::var("PATH").unwrap();
            cmd.env("PATH", format!("{}:{path}", root.display()))
                .env("REAL_PATH", path);
        }
        let out = cmd.output().unwrap();
        assert!(out.status.success(), "{out:?}");
        assert!(entries(&wrapper, top).is_empty(), "{ignored}");
        fs::remove_dir_all(root).unwrap();
    }
}

#[test]
fn literal_marks_cannot_alias_path_separators() {
    let wrapper = wrapper();
    let (root, target, tops) = fixture("collision", &wrapper);
    let paths = [root.join("a+b"), root.join("a/b"), root.join("a~pb")];
    fs::rename(&tops[0], &paths[0]).unwrap();
    fs::create_dir_all(paths[1].parent().unwrap()).unwrap();
    fs::rename(&tops[1], &paths[1]).unwrap();
    checkout(&root, "a~pb", &wrapper);
    for top in &paths {
        run(&wrapper, top, &target);
    }
    for top in &paths {
        assert!(tree_folder(&wrapper, &target, top).is_dir(), "{}", top.display());
    }
    let legacy = target.join(&wrapper.trees).join(format!("{}{VANISHED}", wrapper.mark));
    fs::create_dir_all(&legacy).unwrap();
    run(&wrapper, &paths[0], &target);
    assert!(legacy.is_dir());
    fs::remove_dir_all(root).unwrap();
}
