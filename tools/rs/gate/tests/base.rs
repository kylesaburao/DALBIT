//! The ratchet against the base commit, on fixture repos with the real tools (each fixture's one commit is origin/main
//! too, so it is the default base):
//! - `a_tree_at_its_base_passes_and_writes_nothing`: every file is its base's, so the run passes, prints `base <sha>`,
//!   writes nothing but cache entries and leaves no worktree behind;
//! - `a_rise_fails_and_a_drop_passes`: a count above the base's fails with `FAIL <key> <path>: <key> <now> > base
//!   <old>`; a count below it passes and nothing records it;
//! - `new_files_start_at_zero`: a clean strict new file passes with a NEW note, a new file with a count fails new-debt,
//!   a new file without `--!strict` fails strict;
//! - `a_deleted_file_is_ignored_and_a_renamed_one_is_new`: with `--base HEAD~1`, a file deleted since the base is not
//!   looked at and a renamed file is held to a new file's rules;
//! - `an_accepted_raise_passes_only_as_written`: an exceptions line lets its raise through with an ACCEPTED line, and
//!   no further; a line from another base value doesn't apply; a bad line stops the run;
//! - `check_new_is_the_plain_run` and `the_retired_options_are_refused`: `--check-new` prints what the plain run
//!   prints; `--rebaseline` and `--allow-raise` are unrecognized; `--dump-analyze` takes neither `--base` nor
//!   `--check-new`.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use gate::args::{CHECK_NEW, USAGE_EXIT};
use gate::exceptions::EXCEPTIONS;
use support::{FILES, Recorder, fixture, run_gate, tools_present, write};

/// Skips a test (with a line saying so) when the tools aren't installed.
macro_rules! need_tools {
    () => {
        if !tools_present() {
            eprintln!("SKIP: luau-lsp, rojo, selene, stylua or git is not installed");
            return;
        }
    };
}

/// The fixture's clean strict file.
const KNOWN: &str = FILES[0].0;
/// The fixture's non-strict file with one literal-string name access.
const LONE: &str = FILES[4].0;
/// A new file with the known file's clean source.
const FRESH: &str = "studio/src/Fresh.luau";
/// A new strict file with a literal-string name access.
const DEBT: (&str, &str) = (
    "studio/src/Debt.luau",
    "--!strict\nlocal v = workspace:FindFirstChild(\"A\")\nreturn v\n",
);
/// A new file without `--!strict`.
const LOOSE: (&str, &str) = ("studio/src/Loose.luau", "return 1\n");
/// The known file with a literal-string name access added.
const KNOWN_RAISED: &str = "--!strict\nlocal v = workspace:FindFirstChild(\"A\")\nreturn { x = 1, v = v }\n";
/// The string-requiring file (no mirror holds it) with a literal-string name access added.
const STR_RAISED: &str = "--!strict\nlocal T = require(\"./Types\")\nlocal v: number = T.x\nreturn { v = v, w = workspace:FindFirstChild(\"A\") }\n";
/// The non-strict file without its literal access.
const LONE_LOWERED: &str = "local x=1\nreturn x\n";
/// The fixture's machine pool: its queue file and the files beside it that start with its name.
const POOL: &str = "pool.lock";
/// The folders a snapshot leaves out: git's own and the cache's.
const UNSNAPSHOTTED: [&str; 2] = [".git", cache::CACHE_DIR];

/// Every file under `repo` but git's, the cache's and the pool's, with its bytes (a link's target).
fn snapshot(repo: &Path) -> BTreeMap<PathBuf, Vec<u8>> {
    fn walk(dir: &Path, repo: &Path, into: &mut BTreeMap<PathBuf, Vec<u8>>) {
        for entry in fs::read_dir(dir).unwrap() {
            let path = entry.unwrap().path();
            let rel = path.strip_prefix(repo).unwrap().to_owned();
            let pool = rel.to_str().is_some_and(|r| r.starts_with(POOL));
            if pool || UNSNAPSHOTTED.iter().any(|skip| rel == Path::new(skip)) {
                continue;
            }
            let meta = fs::symlink_metadata(&path).unwrap();
            if meta.is_dir() {
                walk(&path, repo, into);
            } else if meta.file_type().is_symlink() {
                into.insert(rel, fs::read_link(&path).unwrap().into_os_string().into_encoded_bytes());
            } else {
                into.insert(rel, fs::read(&path).unwrap());
            }
        }
    }
    let mut files = BTreeMap::new();
    walk(repo, repo, &mut files);
    files
}

fn git(repo: &Path, args: &[&str]) -> String {
    let out = Command::new("git")
        .args([
            "-c",
            "user.name=gate-test",
            "-c",
            "user.email=gate-test@invalid",
            "-c",
            "commit.gpgsign=false",
        ])
        .args(args)
        .current_dir(repo)
        .output()
        .unwrap();
    assert!(out.status.success(), "git {args:?}");
    String::from_utf8(out.stdout).unwrap().trim_end().to_owned()
}

/// The run's lines that start with `prefix`.
fn lines_with<'a>(printed: &'a str, prefix: &str) -> Vec<&'a str> {
    printed.lines().filter(|l| l.starts_with(prefix)).collect()
}

#[test]
fn a_tree_at_its_base_passes_and_writes_nothing() {
    need_tools!();
    let repo = fixture("base-same");
    let before = snapshot(&repo);
    let ran = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(ran.code, 0, "{}", ran.stdout);
    let head = git(&repo, &["rev-parse", "HEAD"]);
    assert!(
        ran.stdout.lines().any(|l| l == format!("base {head}")),
        "{}",
        ran.stdout
    );
    assert!(ran.stdout.ends_with("ALL PASS\n"), "{}", ran.stdout);
    assert_eq!(snapshot(&repo), before, "nothing but the cache is written");
    assert_eq!(
        git(&repo, &["worktree", "list"]).lines().count(),
        1,
        "the base's worktree is removed"
    );
}

#[test]
fn a_rise_fails_and_a_drop_passes() {
    need_tools!();
    let repo = fixture("base-rise");
    write(&repo, KNOWN, KNOWN_RAISED);
    let risen = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(risen.code, 1, "{}", risen.stdout);
    assert!(
        risen
            .stdout
            .contains(&format!("FAIL literals {KNOWN}: literals 1 > base 0\n")),
        "{}",
        risen.stdout
    );
    write(&repo, KNOWN, FILES[0].1);
    write(&repo, LONE, LONE_LOWERED);
    let lowered = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(lowered.code, 0, "{}", lowered.stdout);
    assert!(lines_with(&lowered.stdout, "FAIL").is_empty(), "{}", lowered.stdout);
}

#[test]
fn new_files_start_at_zero() {
    need_tools!();
    let repo = fixture("base-new");
    write(&repo, FRESH, FILES[0].1);
    write(&repo, DEBT.0, DEBT.1);
    write(&repo, LOOSE.0, LOOSE.1);
    git(&repo, &["add", "-A"]);
    let ran = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(ran.code, 1, "{}", ran.stdout);
    assert!(
        ran.stdout.contains(&format!("NEW {FRESH}: strict, every count 0\n")),
        "{}",
        ran.stdout
    );
    assert!(
        ran.stdout
            .contains(&format!("FAIL new-debt {}: a new file starts at 0, it has ", DEBT.0)),
        "{}",
        ran.stdout
    );
    assert!(
        ran.stdout.contains(&format!(
            "FAIL strict {}: new file does not start with --!strict",
            LOOSE.0
        )),
        "{}",
        ran.stdout
    );
    assert_eq!(lines_with(&ran.stdout, "FAIL").len(), 2, "{}", ran.stdout);
}

#[test]
fn a_deleted_file_is_ignored_and_a_renamed_one_is_new() {
    need_tools!();
    let repo = fixture("base-moved");
    git(&repo, &["rm", "-q", FILES[3].0]);
    git(&repo, &["mv", LONE, "studio/src/Moved.luau"]);
    git(&repo, &["commit", "-qm", "delete and rename"]);
    let ran = run_gate(&repo, &["--base", "HEAD~1"], &Recorder::default());
    assert_eq!(ran.code, 1, "{}", ran.stdout);
    assert_eq!(
        lines_with(&ran.stdout, "FAIL"),
        ["FAIL strict studio/src/Moved.luau: new file does not start with --!strict"],
        "{}",
        ran.stdout
    );
    assert!(!ran.stdout.contains(FILES[3].0), "{}", ran.stdout);
}

#[test]
fn an_accepted_raise_passes_only_as_written() {
    need_tools!();
    let repo = fixture("base-exception");
    let str_file = FILES[3].0;
    write(&repo, str_file, STR_RAISED);
    let line =
        |from: u32, to: u32| format!("# accepted raises\n{str_file}\tliterals\t{from}\t{to}\tthe user, fixture\n");
    write(&repo, EXCEPTIONS, &line(0, 1));
    let accepted = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(accepted.code, 0, "{}", accepted.stdout);
    assert!(
        accepted.stdout.contains(&format!(
            "ACCEPTED {str_file}: literals 1 > base 0, allowed up to 1 (the user, fixture)\n"
        )),
        "{}",
        accepted.stdout
    );
    write(&repo, EXCEPTIONS, &line(3, 5));
    let other_base = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(other_base.code, 1, "{}", other_base.stdout);
    write(&repo, EXCEPTIONS, &format!("{str_file}\tliterals\t0\n"));
    let bad = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(bad.code, 1, "{}", bad.stdout);
    assert!(bad.stderr.contains(EXCEPTIONS), "{}", bad.stderr);
}

#[test]
fn check_new_is_the_plain_run() {
    need_tools!();
    let repo = fixture("base-checknew");
    write(&repo, KNOWN, KNOWN_RAISED);
    write(&repo, FRESH, FILES[0].1);
    git(&repo, &["add", "-A"]);
    let plain = run_gate(&repo, &[], &Recorder::default());
    let check = run_gate(&repo, &[CHECK_NEW], &Recorder::default());
    assert_eq!((plain.code, check.code), (1, 1));
    assert_eq!(check.stdout, plain.stdout);
}

#[test]
fn the_retired_options_are_refused() {
    let repo = fixture("base-usage");
    let before = snapshot(&repo);
    for retired in ["--rebaseline", "--allow-raise"] {
        let ran = run_gate(&repo, &[retired], &Recorder::default());
        assert_eq!(ran.code, USAGE_EXIT, "{retired}");
        assert!(
            ran.stderr
                .ends_with(&format!("error: unrecognized arguments: {retired}\n")),
            "{retired}: {}",
            ran.stderr
        );
    }
    let dump = repo.join("dump.json");
    for argv in [
        vec!["--base", "HEAD", "--dump-analyze", dump.to_str().unwrap()],
        vec![CHECK_NEW, "--dump-analyze", dump.to_str().unwrap()],
    ] {
        let ran = run_gate(&repo, &argv, &Recorder::default());
        assert_eq!(ran.code, USAGE_EXIT, "{argv:?}");
        assert!(
            ran.stderr
                .ends_with("error: --dump-analyze runs only the analyze step: not with --check-new or --base\n"),
            "{argv:?}: {}",
            ran.stderr
        );
    }
    assert_eq!(snapshot(&repo), before);
}
