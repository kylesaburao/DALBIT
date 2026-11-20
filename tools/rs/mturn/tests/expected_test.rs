//! `mturn expected` on a throwaway git repository built in a temp folder (no network, nothing of the real history).
//!
//! The repository holds, oldest first: a `default.project.json` mapping `studio/build` and `studio/context`, a commit
//! to `studio/build`, to `studio/context`, to `building.sums`, to an unrelated path, to `studio/build` again, then to
//! `studio/context` again; `origin/main` is a ref at its tip.
//!
//! - `lists_commits_since_the_base_oldest_first`: the first line, then each build or context commit after the base,
//!   oldest first, as `<short sha> <ISO date> <author> <subject> | <files>`, then `rojo 0 rename/delete`, `PASS rojo`.
//! - `the_count_line_counts_zero`: a base at the tip lists no commits and still ends in `PASS rojo`.
//! - `a_delete_or_rename_under_a_mapped_path_fails_rojo`, `a_delete_under_tests_or_an_unmapped_path_passes_rojo`:
//!   the rojo verdict and its indented lines.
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

const PROJECT: &str = r#"{"tree":{"A":{"$path":"studio/build","B":{"$path":"studio/context"}}}}"#;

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
    fs::write(dir.join("default.project.json"), PROJECT).unwrap();
    git(&dir, &["add", "default.project.json"]);
    git(&dir, &["commit", "-q", "-m", "project"]);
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
    assert_eq!(got[4], "rojo 0 rename/delete");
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
            "rojo 0 rename/delete".to_owned(),
            "PASS rojo".to_owned()
        ]
    );
}

fn tip_of(fx: &Fixture, message: &str) {
    git(&fx.dir, &["add", "-A"]);
    git(&fx.dir, &["commit", "-q", "-m", message]);
    git(&fx.dir, &["update-ref", "refs/remotes/origin/main", "HEAD"]);
}

#[test]
fn a_delete_or_rename_under_a_mapped_path_fails_rojo() {
    let fx = fixture("risky");
    let base = fx.shas[5].clone();
    git(&fx.dir, &["rm", "-q", "studio/build/Kit.luau"]);
    git(
        &fx.dir,
        &["mv", "studio/context/Sky.luau", "studio/context/Heaven.luau"],
    );
    tip_of(&fx, "remove and move");
    let output = mturn(&fx, &["expected", "Building", "--base", &base]);
    assert!(!output.status.success());
    let got = lines(&output);
    assert_eq!(got.len(), 6, "{got:?}");
    assert_eq!(got[2], "rojo 2 rename/delete");
    assert_eq!(got[3], "  D studio/build/Kit.luau");
    assert_eq!(got[4], "  R100 studio/context/Sky.luau -> studio/context/Heaven.luau");
    assert_eq!(got[5], "FAIL rojo");
}

#[test]
fn a_delete_under_tests_or_an_unmapped_path_passes_rojo() {
    let fx = fixture("benign");
    commit(&fx.dir, "studio/build/tests/Kit_test.luau", "a test");
    commit(&fx.dir, "docs/gone.md", "a doc");
    let base = git(&fx.dir, &["rev-parse", "--short", "HEAD"]);
    git(
        &fx.dir,
        &["rm", "-q", "studio/build/tests/Kit_test.luau", "docs/gone.md"],
    );
    tip_of(&fx, "remove unmapped");
    let output = mturn(&fx, &["expected", "Building", "--base", &base]);
    assert!(output.status.success());
    let got = lines(&output);
    assert_eq!(got[got.len() - 2], "rojo 0 rename/delete");
    assert_eq!(got[got.len() - 1], "PASS rojo");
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
