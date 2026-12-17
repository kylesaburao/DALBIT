//! mtargets' tests (`mjob::targets`), on temp folders with mtimes set explicitly (nothing sleeps):
//!
//! - the deletion order: idle targets oldest first, never a protected, busy or recently active one;
//! - idle detection by mtime: a target's newest file decides, at the idle window's edge;
//! - the prune loop stops as soon as the total is not over the cap, and a failed deletion frees nothing;
//! - a whole run on a temp repo with linked worktrees and a wrappers' shared folder, the cap injected: the caller's own
//!   targets and the main checkout's stay, a busy one stays, the others go oldest first, each with its line, and the
//!   summary line; under the cap nothing goes; a recently changed tracked file keeps its worktree's old targets; a
//!   process list that can't be read keeps every target;
//! - the line formats and the process-text matching, and the real `ps` and `lsof` probe (read-only) reads processes
//!   with working folders.
//!
//! Run: cargo test -p mjob --test targets
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs::{self, File};
use std::io;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, SystemTime};

use mjob::targets::busy::{self, Proc};
use mjob::targets::find::{self, IN_TREE_TARGET, PATH_MARK, TARGET_NAME};
use mjob::targets::format::{self, GB, KB, MB, Summary};
use mjob::targets::measure;
use mjob::targets::plan::{self, Target};
use mjob::targets::{self, Config};

const HOUR: Duration = Duration::from_secs(60 * 60);
const IDLE: Duration = Duration::from_secs(targets::IDLE_SECS);
/// A wrappers' trees folder name in a test's shared folder.
const TREES: &str = "run_suites-trees";

/// A fresh temp folder for one test, canonical.
fn scratch(test: &str) -> PathBuf {
    let root = std::env::temp_dir().join(format!("mtargets-{test}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&root);
    fs::create_dir_all(&root).unwrap();
    fs::canonicalize(&root).unwrap()
}

/// Writes `bytes` bytes to `path` and sets its modified time to `at`.
fn file_at(path: &Path, bytes: usize, at: SystemTime) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, vec![b'x'; bytes]).unwrap();
    File::options()
        .write(true)
        .open(path)
        .unwrap()
        .set_modified(at)
        .unwrap();
}

fn target(name: &str, bytes: u64, last_active: Option<SystemTime>) -> Target {
    Target {
        path: PathBuf::from(name),
        bytes,
        last_active,
        protected: false,
        busy: false,
    }
}

fn git(dir: &Path, args: &[&str]) {
    let out = Command::new("git").arg("-C").arg(dir).args(args).output().unwrap();
    assert!(
        out.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&out.stderr)
    );
}

#[test]
fn idle_targets_go_oldest_first() {
    let now = SystemTime::now();
    let mut targets = vec![
        target("b", 1, Some(now - 5 * HOUR)),
        target("recent", 1, Some(now - HOUR)),
        target("a", 1, Some(now - 9 * HOUR)),
        target("protected", 1, Some(now - 20 * HOUR)),
        target("busy", 1, Some(now - 20 * HOUR)),
        target("unknown", 1, None),
        target("c", 1, Some(now - 5 * HOUR)),
    ];
    targets[3].protected = true;
    targets[4].busy = true;
    let order = plan::idle_order(&targets, now, IDLE);
    let names: Vec<_> = order
        .iter()
        .map(|&i| targets[i].path.to_string_lossy().into_owned())
        .collect();
    assert_eq!(names, ["a", "b", "c"]);
}

#[test]
fn idle_is_by_the_newest_files_mtime() {
    let root = scratch("idle");
    let now = SystemTime::now();
    let dir = root.join(TARGET_NAME);
    file_at(&dir.join("debug/old.rlib"), 10, now - 5 * HOUR);
    file_at(&dir.join("debug/deps/older.rlib"), 10, now - 9 * HOUR);
    let usage = measure::usage(&dir);
    assert_eq!(usage.newest, Some(now - 5 * HOUR));
    assert!(plan::is_idle(usage.newest, now, IDLE));
    file_at(&dir.join("debug/new.rlib"), 10, now - IDLE + Duration::from_secs(1));
    let usage = measure::usage(&dir);
    assert!(
        !plan::is_idle(usage.newest, now, IDLE),
        "a file changed inside the window is activity"
    );
    assert!(plan::is_idle(Some(now - IDLE), now, IDLE), "exactly the window is idle");
    assert!(!plan::is_idle(None, now, IDLE), "an unknown time is never idle");
    assert!(usage.bytes > 0, "{usage:?}");
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn the_prune_stops_once_under_the_cap() {
    let now = SystemTime::now();
    let targets = vec![
        target("a", 40, Some(now - 9 * HOUR)),
        target("b", 30, Some(now - 8 * HOUR)),
        target("c", 20, Some(now - 7 * HOUR)),
    ];
    let order = plan::idle_order(&targets, now, IDLE);
    let mut asked = Vec::new();
    let pruned = plan::prune(&targets, &order, 90, 50, |p| {
        asked.push(p.to_path_buf());
        Ok(())
    });
    assert_eq!(asked, [PathBuf::from("a")], "deleting a leaves 50, not over the cap");
    assert_eq!(pruned.total, 50);
    let pruned = plan::prune(&targets, &order, 90, 49, |p| {
        if p == Path::new("a") {
            Err(io::Error::other("held"))
        } else {
            Ok(())
        }
    });
    let tried: Vec<_> = pruned.steps.iter().map(|(i, r)| (*i, r.is_ok())).collect();
    assert_eq!(
        tried,
        [(0, false), (1, true), (2, true)],
        "a failure frees nothing and the next is tried"
    );
    assert_eq!(pruned.total, 40);
    let pruned = plan::prune(&targets, &order, 90, 90, |_| panic!("under the cap nothing is deleted"));
    assert!(pruned.steps.is_empty());
}

/// A repo with the main checkout `main` and linked worktrees `caller`, `b` and `c`, each with an in-tree target, and a
/// shared folder with the wrappers' targets of the caller and of `b`; every file was last changed 5 hours ago except
/// `c`'s (its tracked file and its target), changed 9 hours ago, so `c` goes first. Returns (root, shared).
fn fixture(test: &str, now: SystemTime) -> (PathBuf, PathBuf) {
    let root = scratch(test);
    let main = root.join("main");
    fs::create_dir_all(&main).unwrap();
    git(&main, &["init", "-q"]);
    fs::write(main.join("README"), "x").unwrap();
    git(&main, &["add", "README"]);
    git(
        &main,
        &["-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "x"],
    );
    for name in ["caller", "b", "c"] {
        let wt = root.join(name);
        git(&main, &["worktree", "add", "-q", "--detach", wt.to_str().unwrap()]);
    }
    let shared = root.join("shared");
    for name in ["main", "caller", "b", "c"] {
        let wt = root.join(name);
        let age = if name == "c" { 9 * HOUR } else { 5 * HOUR };
        File::options()
            .write(true)
            .open(wt.join("README"))
            .unwrap()
            .set_modified(now - age)
            .unwrap();
        file_at(&wt.join(IN_TREE_TARGET).join("debug/x.rlib"), 5000, now - age);
    }
    for name in ["caller", "b"] {
        let checkout = root.join(name).to_string_lossy().replace('/', &PATH_MARK.to_string());
        file_at(
            &shared
                .join(TREES)
                .join(format!("{}{checkout}", find::TREE_PREFIX))
                .join(TARGET_NAME)
                .join("release/x"),
            5000,
            now - 5 * HOUR,
        );
    }
    (root, shared)
}

fn config(root: &Path, shared: &Path, cap: u64, now: SystemTime) -> Config {
    Config {
        cwd: root.join("caller"),
        shared: Some(shared.to_path_buf()),
        own_target: None,
        cap,
        idle: IDLE,
        recheck: Duration::ZERO,
        now,
        quiet: true,
    }
}

fn run(config: &Config, procs: Vec<Proc>) -> String {
    let mut out = Vec::new();
    targets::run(config, &|| Some(procs.clone()), &mut out).unwrap();
    String::from_utf8(out).unwrap()
}

#[test]
fn a_run_keeps_the_callers_and_mains_targets() {
    let now = SystemTime::now();
    let (root, shared) = fixture("run", now);
    let caller = find::toplevel(&root.join("caller")).unwrap();
    let found = find::targets(&caller, Some(&shared), None).unwrap();
    assert_eq!(found.len(), 6, "{found:#?}");
    let kept: Vec<_> = found.iter().filter(|f| f.protected).map(|f| f.path.clone()).collect();
    let callers_wrapper = found
        .iter()
        .find(|f| f.worktree == caller && f.path.starts_with(&shared))
        .unwrap();
    assert!(kept.contains(&callers_wrapper.path));
    assert!(kept.contains(&root.join("caller").join(IN_TREE_TARGET)));
    assert!(kept.contains(&root.join("main").join(IN_TREE_TARGET)));
    assert_eq!(kept.len(), 3, "{kept:#?}");

    let under = run(&config(&root, &shared, 100 * GB, now), Vec::new());
    assert_eq!(under, "", "under the cap a quiet run prints nothing");

    // b's wrapper target is busy: a process names it.
    let b_wrapper = found
        .iter()
        .find(|f| f.path.starts_with(&shared) && !f.protected)
        .unwrap()
        .path
        .clone();
    let busy = vec![Proc {
        args: format!("{}/release/run_suites --only x", b_wrapper.display()),
        cwd: None,
    }];
    let out = run(&config(&root, &shared, 0, now), busy);
    let lines: Vec<&str> = out.lines().collect();
    let c = root.join("c").join(IN_TREE_TARGET);
    let b = root.join("b").join(IN_TREE_TARGET);
    assert_eq!(lines.len(), 3, "{out}");
    assert!(
        lines[0].starts_with(&format!("mtargets: deleted {} (", c.display())),
        "{out}"
    );
    assert!(
        lines[1].starts_with(&format!("mtargets: deleted {} (", b.display())),
        "{out}"
    );
    assert!(lines[2].starts_with("mtargets: 6 targets, "), "{out}");
    assert!(
        lines[2].ends_with("in 2 deletions; cap 0 B (0 bytes); still over the cap: nothing else is idle"),
        "{out}"
    );
    assert!(!c.exists() && !b.exists());
    for kept in kept.iter().chain([&b_wrapper]) {
        assert!(kept.exists(), "{} was deleted", kept.display());
    }
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn a_run_outside_a_checkout_does_nothing() {
    let root = scratch("outside");
    let mut config = config(&root, &root, 0, SystemTime::now());
    config.cwd = root.clone();
    assert_eq!(run(&config, Vec::new()), "");
    config.quiet = false;
    assert_eq!(
        run(&config, Vec::new()),
        "mtargets: not in a git checkout; nothing checked\n"
    );
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn a_recent_run_skips() {
    let now = SystemTime::now();
    let (root, shared) = fixture("recheck", now);
    let mut config = config(&root, &shared, 0, now);
    config.recheck = HOUR;
    config.quiet = false;
    let first = run(&config, Vec::new());
    assert!(first.contains("deleted"), "{first}");
    let second = run(&config, Vec::new());
    assert_eq!(second, "mtargets: checked under 3600s ago; skipped\n");
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn the_lines_name_the_path_and_size() {
    assert_eq!(format::human(512), "512 B");
    assert_eq!(format::human(KB), "1.0 KB");
    assert_eq!(format::human(1536 * MB), "1.5 GB");
    assert_eq!(format::human(30 * GB), "30.0 GB");
    assert_eq!(
        format::deleted_line(Path::new("/w/tools/rs/target"), 2_500_000_000),
        "mtargets: deleted /w/tools/rs/target (2.5 GB, 2500000000 bytes)"
    );
    let summary = Summary {
        count: 4,
        before: 40 * GB,
        after: 28 * GB,
        cap: 30 * GB,
        deleted: 2,
    };
    assert_eq!(
        format::summary_line(&summary),
        "mtargets: 4 targets, 40.0 GB (40000000000 bytes) before, 28.0 GB (28000000000 bytes) after, freed 12.0 GB \
         (12000000000 bytes) in 2 deletions; cap 30.0 GB (30000000000 bytes)"
    );
}

#[test]
fn processes_match_whole_path_names() {
    let tree = Path::new("/w/tree");
    let target = Path::new("/private/tmp/t/target");
    assert!(busy::mentions(
        "cargo build --manifest-path /w/tree/tools/rs/Cargo.toml",
        tree
    ));
    assert!(!busy::mentions(
        "cargo build --manifest-path /w/tree-2/tools/rs/Cargo.toml",
        tree
    ));
    assert!(
        busy::mentions("x /tmp/t/target/debug/x", target),
        "the /tmp form names the same folder"
    );
    let in_tree = Proc {
        args: "/bin/zsh".into(),
        cwd: Some(PathBuf::from("/w/tree/tools/rs")),
    };
    let cargo = Proc {
        args: "/h/.cargo/bin/cargo test".into(),
        cwd: Some(PathBuf::from("/w/tree/tools/rs")),
    };
    assert!(
        !busy::uses(&[in_tree], target, tree),
        "only a build process working in the worktree counts"
    );
    assert!(busy::uses(&[cargo], target, tree));
    let ps = busy::parse_ps("  12 /bin/zsh -c x\n345 cargo build\n");
    assert_eq!(ps, [(12, "/bin/zsh -c x".to_owned()), (345, "cargo build".to_owned())]);
    let cwds = busy::parse_lsof("p12\nfcwd\nn/w/tree\np345\nfcwd\nn/\n");
    assert_eq!(cwds.get(&12), Some(&PathBuf::from("/w/tree")));
    assert_eq!(
        find::parse_worktrees("worktree /a\nHEAD x\n\nworktree /b\n"),
        [PathBuf::from("/a"), PathBuf::from("/b")]
    );
}

#[test]
fn a_recent_tracked_file_keeps_old_targets() {
    let now = SystemTime::now();
    let (root, shared) = fixture("tracked", now);
    let readme = root.join("b").join("README");
    File::options()
        .write(true)
        .open(&readme)
        .unwrap()
        .set_modified(now - HOUR)
        .unwrap();
    let out = run(&config(&root, &shared, 0, now), Vec::new());
    let c = root.join("c").join(IN_TREE_TARGET);
    let b = root.join("b").join(IN_TREE_TARGET);
    assert!(!c.exists(), "{out}");
    assert!(
        b.exists(),
        "b's tracked file changed an hour ago, so its target isn't idle: {out}"
    );
    assert_eq!(out.matches("deleted").count(), 1, "b's wrapper target stays too: {out}");
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn unreadable_processes_keep_every_target() {
    let now = SystemTime::now();
    let (root, shared) = fixture("blind", now);
    let mut out = Vec::new();
    targets::run(&config(&root, &shared, 0, now), &|| None, &mut out).unwrap();
    let out = String::from_utf8(out).unwrap();
    assert!(
        out.starts_with("mtargets: ps or lsof couldn't be read; every target kept\n"),
        "{out}"
    );
    assert!(!out.contains("deleted"), "{out}");
    assert!(root.join("c").join(IN_TREE_TARGET).exists());
    let _ = fs::remove_dir_all(&root);
}

#[test]
fn the_real_probe_reads_processes() {
    let procs = busy::probe().expect("ps and lsof are readable");
    assert!(!procs.is_empty());
    assert!(procs.iter().any(|p| p.cwd.is_some()), "lsof gave no working folder");
}

#[test]
fn wrapper_names_separate_literal_plus_and_keep_legacy_targets() {
    let (root, shared) = fixture("legacy", SystemTime::now());
    for (trees, name) in [(TREES, "v2+a~pb"), (TREES, "v2+a+b"), ("code_quality-trees", "+a+b")] {
        fs::create_dir_all(shared.join(trees).join(name).join(TARGET_NAME)).unwrap();
    }
    let found = find::targets(&root.join("caller"), Some(&shared), None).unwrap();
    let lookup = |name: &str| {
        found
            .iter()
            .find(|item| item.path.ends_with(Path::new(name).join(TARGET_NAME)))
            .unwrap()
    };
    assert_eq!(lookup("v2+a~pb").worktree, Path::new("/a+b"));
    assert_eq!(lookup("v2+a+b").worktree, Path::new("/a/b"));
    assert!(lookup("+a+b").protected);
    fs::remove_dir_all(root).unwrap();
}
