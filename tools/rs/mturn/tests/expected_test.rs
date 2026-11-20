//! `mturn expected` on a throwaway git repository built in a temp folder (no network, nothing of the real history).
//!
//! The repository holds, oldest first: a commit to `studio/build`, to `studio/context`, to `building.sums`, to an
//! unrelated path, to `studio/build` again, then to `studio/context` again; `origin/main` is a ref at its tip.
//!
//! - `lists_commits_since_the_base_oldest_first`: the listing is each build or context commit after the base, oldest
//!   first, one `<short sha> <ISO date> <subject>` line each, and a last `expected: N commits since <base>` line.
//! - `the_count_line_counts_zero`: a base at the tip lists nothing and says `expected: 0 commits`.
//! - `candidates_list_the_sums_commits`: `--candidates` heads the sums file's last commits with an explanatory line.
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
    assert_eq!(got.len(), 4, "{got:?}");
    let expect = [(1, "context two"), (4, "build five"), (5, "context six")];
    for (line, (index, subject)) in got.iter().zip(expect) {
        let mut parts = line.splitn(3, ' ');
        assert_eq!(parts.next().unwrap(), fx.shas[index]);
        let date = parts.next().unwrap();
        assert!(date.len() >= 19 && date.contains('T'), "ISO date: {date}");
        assert_eq!(parts.next().unwrap(), subject);
    }
    assert_eq!(got[3], format!("expected: 3 commits since {base}"));
}

#[test]
fn the_count_line_counts_zero() {
    let fx = fixture("zero");
    let tip = fx.shas[5].clone();
    let output = mturn(&fx, &["expected", "District", "--base", &tip]);
    assert!(output.status.success());
    assert_eq!(lines(&output), [format!("expected: 0 commits since {tip}")]);
}

#[test]
fn candidates_list_the_sums_commits() {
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
