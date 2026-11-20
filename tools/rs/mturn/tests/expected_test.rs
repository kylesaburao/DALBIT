//! `mturn expected` on a throwaway git repository built in a temp folder (no network, nothing of the real history).
//!
//! The repository holds, oldest first: a commit
//! to `studio/build`, to `studio/context`, to `building.sums`, to an unrelated path, to `studio/build` again, then to
//! `studio/context` again; `origin/main` is a ref at its tip.
//!
//! - `lists_commits_since_the_base_oldest_first`: the first line, then each build or context commit after the base,
//!   oldest first, as `<short sha> <ISO date> <author> <subject> | <files>`, then `rojo <served>..origin/main 0 vanishing folders`, `PASS rojo`.
//! - `the_count_line_counts_zero`: a base at the tip lists no commits and still ends in `PASS rojo`.
//! - `a_file_delete_or_rename_that_leaves_its_folder_passes_rojo`, `a_folders_last_file_deleted_fails_rojo`,
//!   `init_luau_swapped_for_a_module_file_fails_rojo`, `a_vanishing_folder_in_a_tests_or_unmapped_path_fails_rojo`:
//!   the rojo verdict and its `VANISHES` lines.
//! - `a_folder_vanishing_before_the_served_commit_passes_rojo`, `a_folder_vanishing_after_the_served_commit_fails_rojo`,
//!   `an_unreadable_served_commit_fails_rojo`, `the_default_served_commit_is_the_main_checkouts_head`: the rojo
//!   range is `served..head`, not `base..head`.
//! - `candidates_list_the_sums_commits_and_live_at_lines`: `--candidates` heads the sums file's last commits with an
//!   explanatory line, then the `live at <sha>` lines of the handoff files, each with its file and line.
//! - `no_base_fails`, `an_unknown_root_fails`, `a_bad_base_fails`: each prints a FAIL line and exits non-zero.
//!
//! Run: cargo test -p mturn --test expected_test
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

const MTURN: &str = env!("CARGO_BIN_EXE_mturn");

fn git(repo: &Path, args: &[&str]) -> String {
    let output = Command::new("git")
        .arg("-C")
        .arg(repo)
        .args([
            "-c",
            "user.name=t",
            "-c",
            "user.email=t@example.com",
            "-c",
            "commit.gpgsign=false",
        ])
        .args(args)
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8(output.stdout).unwrap().trim().to_owned()
}

fn commit(repo: &Path, path: &str, subject: &str) -> String {
    let file = repo.join(path);
    fs::create_dir_all(file.parent().unwrap()).unwrap();
    fs::write(&file, subject).unwrap();
    git(repo, &["add", path]);
    git(repo, &["commit", "-q", "-m", subject]);
    git(repo, &["rev-parse", "--short", "HEAD"])
}

/// A fixture: its temp folder, and the short sha of each commit in order.
struct Fixture {
    dir: PathBuf,
    shas: Vec<String>,
}

impl Drop for Fixture {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.dir);
    }
}

fn fixture(name: &str) -> Fixture {
    let dir = std::env::temp_dir().join(format!("mturn-test-{name}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    git(&dir, &["init", "-q", "-b", "main"]);
    git(&dir, &["commit", "-q", "--allow-empty", "-m", "root"]);
    let shas = vec![
        commit(&dir, "studio/build/Kit.luau", "build one"),
        commit(&dir, "studio/context/Sky.luau", "context two"),
        commit(&dir, "studio/snapshots/building.sums", "sums three"),
        commit(&dir, "docs/note.md", "unrelated four"),
        commit(&dir, "studio/build/Plan.luau", "build five"),
        commit(&dir, "studio/context/Park.luau", "context six"),
    ];
    git(&dir, &["update-ref", "refs/remotes/origin/main", "HEAD"]);
    Fixture { dir, shas }
}

fn mturn(fixture: &Fixture, args: &[&str]) -> Output {
    Command::new(MTURN)
        .args(args)
        .arg("--repo")
        .arg(&fixture.dir)
        .output()
        .unwrap()
}

fn lines(output: &Output) -> Vec<String> {
    String::from_utf8(output.stdout.clone())
        .unwrap()
        .lines()
        .map(str::to_owned)
        .collect()
}

#[test]
fn lists_commits_since_the_base_oldest_first() {
    let fx = fixture("list");
    let base = fx.shas[0].clone();
    let output = mturn(&fx, &["expected", "Building", "--base", &base]);
    assert!(output.status.success());
    let got = lines(&output);
    assert_eq!(got.len(), 6, "{got:?}");
    assert_eq!(got[0], format!("expected Building {base}..origin/main 3 commits"));
    let expect = [
        (1, "context two", "studio/context/Sky.luau"),
        (4, "build five", "studio/build/Plan.luau"),
        (5, "context six", "studio/context/Park.luau"),
    ];
    for (line, (index, subject, file)) in got[1..4].iter().zip(expect) {
        let (head, files) = line.split_once(" | ").unwrap();
        assert_eq!(files, file);
        let mut parts = head.splitn(4, ' ');
        assert_eq!(parts.next().unwrap(), fx.shas[index]);
        let date = parts.next().unwrap();
        assert!(date.len() >= 19 && date.contains('T'), "ISO date: {date}");
        assert_eq!(parts.next().unwrap(), "t");
        assert_eq!(parts.next().unwrap(), subject);
    }
    assert_eq!(got[4], format!("rojo {}..origin/main 0 vanishing folders", fx.shas[5]));
    assert_eq!(got[5], "PASS rojo");
}

#[test]
fn a_commit_lists_its_build_files_comma_separated() {
    let fx = fixture("files");
    let base = fx.shas[5].clone();
    fs::write(fx.dir.join("studio/build/A.luau"), "a").unwrap();
    fs::write(fx.dir.join("studio/context/B.luau"), "b").unwrap();
    fs::write(fx.dir.join("docs/other.md"), "c").unwrap();
    git(&fx.dir, &["add", "."]);
    git(&fx.dir, &["commit", "-q", "-m", "both"]);
    git(&fx.dir, &["update-ref", "refs/remotes/origin/main", "HEAD"]);
    let got = lines(&mturn(&fx, &["expected", "Building", "--base", &base]));
    assert!(
        got[1].ends_with(" both | studio/build/A.luau,studio/context/B.luau"),
        "{got:?}"
    );
}

#[test]
fn the_count_line_counts_zero() {
    let fx = fixture("zero");
    let tip = fx.shas[5].clone();
    let output = mturn(&fx, &["expected", "District", "--base", &tip]);
    assert!(output.status.success());
    assert_eq!(
        lines(&output),
        [
            format!("expected District {tip}..origin/main 0 commits"),
            format!("rojo {tip}..origin/main 0 vanishing folders"),
            "PASS rojo".to_owned()
        ]
    );
}

fn tip_of(fx: &Fixture, message: &str) {
    git(&fx.dir, &["add", "-A"]);
    git(&fx.dir, &["commit", "-q", "-m", message]);
    git(&fx.dir, &["update-ref", "refs/remotes/origin/main", "HEAD"]);
}

/// The report with the rojo check starting at `served`, the commit the serve has.
fn rojo_tail(fx: &Fixture, base: &str, served: &str) -> (bool, Vec<String>) {
    let output = mturn(fx, &["expected", "Building", "--base", base, "--served", served]);
    (output.status.success(), lines(&output))
}

#[test]
fn a_file_delete_or_rename_that_leaves_its_folder_passes_rojo() {
    let fx = fixture("safe");
    commit(&fx.dir, "studio/build/Other.luau", "second file");
    let base = git(&fx.dir, &["rev-parse", "--short", "HEAD"]);
    git(&fx.dir, &["rm", "-q", "studio/build/Kit.luau"]);
    git(
        &fx.dir,
        &["mv", "studio/context/Sky.luau", "studio/context/Heaven.luau"],
    );
    tip_of(&fx, "remove and move");
    let (ok, got) = rojo_tail(&fx, &base, &base);
    assert!(ok, "{got:?}");
    assert_eq!(
        got[got.len() - 2],
        format!("rojo {base}..origin/main 0 vanishing folders")
    );
    assert_eq!(got[got.len() - 1], "PASS rojo");
}

#[test]
fn a_folders_last_file_deleted_fails_rojo() {
    let fx = fixture("last");
    let base = fx.shas[5].clone();
    git(&fx.dir, &["rm", "-q", "studio/snapshots/building.sums"]);
    tip_of(&fx, "remove last");
    let (ok, got) = rojo_tail(&fx, &base, &base);
    assert!(!ok);
    let n = got.len();
    assert_eq!(got[n - 3], format!("rojo {base}..origin/main 1 vanishing folders"));
    assert_eq!(got[n - 2], "  VANISHES studio/snapshots");
    assert_eq!(got[n - 1], "FAIL rojo");
}

#[test]
fn init_luau_swapped_for_a_module_file_fails_rojo() {
    let fx = fixture("swap");
    commit(&fx.dir, "studio/build/Mod/init.luau", "a module folder");
    let base = git(&fx.dir, &["rev-parse", "--short", "HEAD"]);
    git(&fx.dir, &["rm", "-q", "studio/build/Mod/init.luau"]);
    fs::write(fx.dir.join("studio/build/Mod.luau"), "m").unwrap();
    tip_of(&fx, "swap");
    let (ok, got) = rojo_tail(&fx, &base, &base);
    assert!(!ok);
    let n = got.len();
    assert_eq!(got[n - 2], "  VANISHES studio/build/Mod");
    assert_eq!(got[n - 1], "FAIL rojo");
}

#[test]
fn a_vanishing_folder_in_a_tests_or_unmapped_path_fails_rojo() {
    let fx = fixture("benign");
    commit(&fx.dir, "studio/build/tests/Kit_test.luau", "a test");
    commit(&fx.dir, "docs/z/gone.md", "a doc");
    let base = git(&fx.dir, &["rev-parse", "--short", "HEAD"]);
    git(
        &fx.dir,
        &["rm", "-q", "studio/build/tests/Kit_test.luau", "docs/z/gone.md"],
    );
    tip_of(&fx, "remove ignored");
    let (ok, got) = rojo_tail(&fx, &base, &base);
    assert!(!ok);
    let n = got.len();
    assert_eq!(got[n - 4], format!("rojo {base}..origin/main 2 vanishing folders"));
    assert_eq!(got[n - 3], "  VANISHES docs/z");
    assert_eq!(got[n - 2], "  VANISHES studio/build/tests");
    assert_eq!(got[n - 1], "FAIL rojo");
}

#[test]
fn a_folder_vanishing_before_the_served_commit_passes_rojo() {
    let fx = fixture("before");
    let base = fx.shas[5].clone();
    git(&fx.dir, &["rm", "-q", "studio/snapshots/building.sums"]);
    git(&fx.dir, &["commit", "-q", "-m", "remove last"]);
    let served = git(&fx.dir, &["rev-parse", "--short", "HEAD"]);
    commit(&fx.dir, "studio/build/Later.luau", "after served");
    git(&fx.dir, &["update-ref", "refs/remotes/origin/main", "HEAD"]);
    let (ok, got) = rojo_tail(&fx, &base, &served);
    assert!(ok, "{got:?}");
    assert_eq!(
        got[got.len() - 2],
        format!("rojo {served}..origin/main 0 vanishing folders")
    );
    assert_eq!(got[got.len() - 1], "PASS rojo");
}

#[test]
fn a_folder_vanishing_after_the_served_commit_fails_rojo() {
    let fx = fixture("after");
    let base = fx.shas[0].clone();
    let served = fx.shas[5].clone();
    git(&fx.dir, &["rm", "-q", "studio/snapshots/building.sums"]);
    tip_of(&fx, "remove last");
    let (ok, got) = rojo_tail(&fx, &base, &served);
    assert!(!ok);
    let n = got.len();
    assert_eq!(got[n - 3], format!("rojo {served}..origin/main 1 vanishing folders"));
    assert_eq!(got[n - 2], "  VANISHES studio/snapshots");
    assert_eq!(got[n - 1], "FAIL rojo");
}

#[test]
fn an_unreadable_served_commit_fails_rojo() {
    let fx = fixture("unreadable");
    let output = mturn(
        &fx,
        &[
            "expected",
            "Building",
            "--base",
            &fx.shas[0],
            "--served",
            "0123456789abcdef",
        ],
    );
    assert!(!output.status.success());
    let got = lines(&output);
    assert_eq!(got.len(), 1, "{got:?}");
    assert!(
        got[0].starts_with("FAIL rojo: MOONLIGHT's served HEAD can't be read ("),
        "{}",
        got[0]
    );
}

#[test]
fn the_default_served_commit_is_the_main_checkouts_head() {
    let fx = fixture("default");
    let base = fx.shas[0].clone();
    git(&fx.dir, &["rm", "-q", "studio/snapshots/building.sums"]);
    tip_of(&fx, "remove last");
    // The checkout's HEAD is the tip, so nothing vanishes after it.
    let tip = git(&fx.dir, &["rev-parse", "--short", "HEAD"]);
    let got = lines(&mturn(&fx, &["expected", "Building", "--base", &base]));
    assert_eq!(
        got[got.len() - 2],
        format!("rojo {tip}..origin/main 0 vanishing folders")
    );
    // A linked worktree reads the main checkout's HEAD, not its own.
    let tree = fx.dir.with_extension("tree");
    git(
        &fx.dir,
        &["worktree", "add", "-q", "--detach", tree.to_str().unwrap(), &base],
    );
    let output = Command::new(MTURN)
        .args(["expected", "Building", "--base", &base])
        .arg("--repo")
        .arg(&tree)
        .output()
        .unwrap();
    let _ = fs::remove_dir_all(&tree);
    let got = lines(&output);
    assert_eq!(
        got[got.len() - 2],
        format!("rojo {tip}..origin/main 0 vanishing folders")
    );
}

#[test]
fn candidates_list_the_sums_commits_and_live_at_lines() {
    let fx = fixture("candidates");
    let output = mturn(&fx, &["expected", "Building", "--candidates"]);
    assert!(output.status.success());
    let got = lines(&output);
    assert_eq!(got.len(), 2, "{got:?}");
    assert!(
        got[0].contains("last sums commits") && got[0].contains("Building"),
        "{}",
        got[0]
    );
    assert!(
        got[1].starts_with(&fx.shas[2]) && got[1].ends_with("sums three"),
        "{}",
        got[1]
    );
    let none = mturn(&fx, &["expected", "SkyMask", "--candidates"]);
    assert_eq!(lines(&none).len(), 1);

    fs::create_dir_all(fx.dir.join("docs/builders")).unwrap();
    fs::write(
        fx.dir.join("docs/DIRECTOR-HANDOFF.md"),
        "intro\nBuilding live at abc1234 today\nLive at abc1234 is ignored\nlive at abc12 is short\n",
    )
    .unwrap();
    fs::write(
        fx.dir.join("docs/builders/food.md"),
        format!("live at {} and more\nlive at xyz\n", "f".repeat(40)),
    )
    .unwrap();
    fs::write(fx.dir.join("docs/notes.md"), "live at abc1234\n").unwrap();
    tip_of(&fx, "handoffs");
    let got = lines(&mturn(&fx, &["expected", "Building", "--candidates"]));
    assert_eq!(got.len(), 4, "{got:?}");
    assert_eq!(got[2], "docs/DIRECTOR-HANDOFF.md:2 Building live at abc1234 today");
    assert_eq!(
        got[3],
        format!("docs/builders/food.md:1 live at {} and more", "f".repeat(40))
    );
}

#[test]
fn no_base_fails() {
    let fx = fixture("nobase");
    let output = mturn(&fx, &["expected", "Context"]);
    assert!(!output.status.success());
    assert_eq!(
        lines(&output),
        ["FAIL no base for Context: pass --base (or --candidates for hints)"]
    );
}

#[test]
fn an_unknown_root_fails() {
    let fx = fixture("root");
    let output = mturn(&fx, &["expected", "Attic", "--base", &fx.shas[0]]);
    assert!(!output.status.success());
    let got = lines(&output);
    assert_eq!(got.len(), 1);
    assert!(got[0].starts_with("FAIL unknown root Attic"), "{}", got[0]);
    for root in [
        "Building",
        "Context",
        "District",
        "VerticalSlice",
        "SkyMask",
        "GroundHall",
    ] {
        assert!(got[0].contains(root), "{}", got[0]);
    }
}

#[test]
fn a_bad_base_fails() {
    let fx = fixture("badbase");
    for base in ["0123456789abcdef", "--all"] {
        let output = mturn(&fx, &["expected", "Building", "--base", base]);
        assert!(!output.status.success(), "{base}");
        let got = lines(&output);
        assert_eq!(got.len(), 1, "{got:?}");
        assert!(got[0].starts_with("FAIL unknown base"), "{}", got[0]);
    }
}
