//! `--check-new` on fixture repos with the real tools: its FAIL lines are `--rebaseline`'s (a new file that isn't
//! strict fails the strict check, a strict one with debt fails `new-debt`), a clean new file passes with a NEW note,
//! the files in the baseline print what the plain run prints, and nothing is written, the baseline least of all. It
//! is never combined with `--rebaseline` or `--dump-analyze`.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use gate::args::{CHECK_NEW, USAGE_EXIT};
use gate::baseline::BASELINE;
use gate::out::{Out, text};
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

/// The fixture's clean strict file, recorded in the baseline.
const KNOWN: &str = FILES[0].0;
/// A new file with the known file's clean source.
const FRESH: &str = "studio/src/Fresh.luau";
/// A new strict file with a literal-string name access.
const DEBT: (&str, &str) = (
    "studio/src/Debt.luau",
    "--!strict\nlocal v = workspace:FindFirstChild(\"A\")\nreturn v\n",
);
/// The known file with a literal-string name access added.
const KNOWN_RAISED: &str = "--!strict\nlocal v = workspace:FindFirstChild(\"A\")\nreturn { x = 1, v = v }\n";
/// The fixture's machine pool, the test's stand-in for the machine's lock files: its queue file and the files beside it
/// that start with its name.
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

/// The paths whose bytes differ between two snapshots, or that only one holds.
fn changed(before: &BTreeMap<PathBuf, Vec<u8>>, after: &BTreeMap<PathBuf, Vec<u8>>) -> Vec<PathBuf> {
    before
        .keys()
        .chain(after.keys())
        .filter(|p| before.get(*p) != after.get(*p))
        .cloned()
        .collect::<std::collections::BTreeSet<_>>()
        .into_iter()
        .collect()
}

/// The run's lines that start with `prefix`.
fn lines_with<'a>(printed: &'a str, prefix: &str) -> Vec<&'a str> {
    printed.lines().filter(|l| l.starts_with(prefix)).collect()
}

/// A scoped run on `repo`: `check_new` or the plain run or `--rebaseline`, its exit code and stdout.
fn scoped(repo: &Path, scope: &[&str], how: &str) -> (i32, String) {
    let (out, stdout, _) = Out::buffers();
    let runner = Recorder::default();
    let gate = support::gate(
        repo,
        &runner,
        &out,
        Some(scope.iter().map(|p| (*p).to_owned()).collect()),
    );
    let code = match how {
        CHECK_NEW => gate.check_new(false),
        "--rebaseline" => gate.run(true, false, false),
        _ => gate.run(false, false, false),
    }
    .unwrap();
    (code, text(&stdout))
}

#[test]
fn check_new_fails_as_rebaseline_fails_and_writes_nothing() {
    need_tools!();
    let repo = fixture("checknew-parity");
    let plain = run_gate(&repo, &[], &Recorder::default());
    let before = snapshot(&repo);
    let rebaseline = run_gate(&repo, &["--rebaseline"], &Recorder::default());
    let check = run_gate(&repo, &[CHECK_NEW], &Recorder::default());
    assert_eq!((plain.code, rebaseline.code, check.code), (1, 1, 1), "{}", check.stdout);
    assert_eq!(check.stderr, "");
    assert_eq!(
        lines_with(&check.stdout, "FAIL"),
        lines_with(&rebaseline.stdout, "FAIL"),
        "{}",
        check.stdout
    );
    assert!(lines_with(&check.stdout, "FAIL new ").is_empty(), "{}", check.stdout);
    assert!(
        check
            .stdout
            .contains("FAIL strict studio/src/Lone.luau: new file does not start with --!strict"),
        "{}",
        check.stdout
    );
    assert!(
        check
            .stdout
            .contains("FAIL new-debt studio/src/Chain.luau: a new file starts at 0, it has "),
        "{}",
        check.stdout
    );
    let added: Vec<String> = lines_with(&rebaseline.stdout, "ADDED ")
        .iter()
        .map(|l| l["ADDED ".len()..].to_owned())
        .collect();
    let new: Vec<String> = lines_with(&check.stdout, "NEW ")
        .iter()
        .map(|l| l["NEW ".len()..].split(':').next().unwrap().to_owned())
        .collect();
    assert_eq!(new, added);
    assert_eq!(
        lines_with(&check.stdout, "totals: "),
        lines_with(&plain.stdout, "totals: ")
    );
    assert_eq!(
        changed(&before, &snapshot(&repo)),
        Vec::<PathBuf>::new(),
        "nothing but the cache is written"
    );
    assert!(!repo.join(BASELINE).exists());
}

#[test]
fn known_files_print_as_plain_and_a_clean_new_file_passes() {
    need_tools!();
    let repo = fixture("checknew-known");
    assert_eq!(scoped(&repo, &[KNOWN], "--rebaseline").0, 0);
    write(&repo, FRESH, FILES[0].1);
    let scope = [KNOWN, FRESH];
    let (plain_code, plain) = scoped(&repo, &scope, "");
    let before = snapshot(&repo);
    let (code, check) = scoped(&repo, &scope, CHECK_NEW);
    assert_eq!((plain_code, code), (1, 0), "{check}");
    let note = format!("NEW {FRESH}: strict, every count 0 (record it with --rebaseline)\n");
    let fail = format!("FAIL new {FRESH}: not in the baseline (record it with --rebaseline)\n");
    assert!(plain.contains(&fail), "{plain}");
    assert_eq!(check, plain.replace(&fail, &note).replace("1 failures\n", "ALL PASS\n"));
    assert_eq!(
        changed(&before, &snapshot(&repo)),
        Vec::<PathBuf>::new(),
        "a passing --check-new writes nothing, the baseline least of all"
    );

    write(&repo, KNOWN, KNOWN_RAISED);
    write(&repo, DEBT.0, DEBT.1);
    let scope = [KNOWN, FRESH, DEBT.0];
    let (plain_code, plain) = scoped(&repo, &scope, "");
    let (rebaseline_code, rebaseline) = scoped(&repo, &scope, "--rebaseline");
    let before = snapshot(&repo);
    let (code, check) = scoped(&repo, &scope, CHECK_NEW);
    assert_eq!((plain_code, rebaseline_code, code), (1, 1, 1), "{check}");
    assert_eq!(lines_with(&check, "FAIL"), lines_with(&rebaseline, "FAIL"), "{check}");
    let known = |printed: &str| -> Vec<String> {
        printed
            .lines()
            .filter(|l| !l.contains(FRESH) && !l.contains(DEBT.0) && !l.ends_with(" failures"))
            .map(str::to_owned)
            .collect()
    };
    assert_eq!(
        known(&check),
        known(&plain),
        "the known file's lines are the plain run's"
    );
    assert!(
        check.contains(&format!("FAIL literals {KNOWN}: literals 1 > baseline 0")),
        "{check}"
    );
    assert!(
        check.contains(&format!("FAIL new-debt {}: a new file starts at 0, it has ", DEBT.0)),
        "{check}"
    );
    assert_eq!(
        changed(&before, &snapshot(&repo)),
        Vec::<PathBuf>::new(),
        "a failing --check-new writes nothing"
    );
}

#[test]
fn check_new_never_runs_with_rebaseline_or_dump_analyze() {
    let repo = fixture("checknew-usage");
    let before = snapshot(&repo);
    let dump = repo.join("dump.json");
    for argv in [
        vec![CHECK_NEW, "--rebaseline"],
        vec![CHECK_NEW, "--rebaseline", "--allow-raise"],
        vec![CHECK_NEW, "--dump-analyze", dump.to_str().unwrap()],
    ] {
        let ran = run_gate(&repo, &argv, &Recorder::default());
        assert_eq!(ran.code, USAGE_EXIT, "{argv:?}");
        assert_eq!(ran.stdout, "", "{argv:?}: no run and no tampering warning");
        assert!(
            ran.stderr
                .ends_with("error: --check-new is check-only: not with --rebaseline or --dump-analyze\n"),
            "{argv:?}: {}",
            ran.stderr
        );
    }
    assert_eq!(changed(&before, &snapshot(&repo)), Vec::<PathBuf>::new());
}
