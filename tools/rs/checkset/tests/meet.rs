//! `checkset --meet <base> <main tip> <branch tip>` end to end, on a scratch git repository holding a three-crate Cargo
//! workspace (`top` depends on `lib` by path; `solo` depends on nothing), with no registry and no network: main changes
//! the crate it names, the branch another, and the binary prints the selection's line and `cargo test` arguments for the
//! crates both reach. It catches a meet read from the wrong revisions (the working tree, or the branch's range against
//! the base rather than main's tip), and one that names a crate only one side reaches.
//!
//!
//! The same repository, with an `origin/main` ref, also holds the default selection's base: the branch's own range
//! (`git merge-base HEAD origin/main` to HEAD, with the working tree), so a file main changed after the branch point,
//! which the branch doesn't touch, never selects its crate.
//!
//! Run: cargo test -p checkset --test meet
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

/// A crate's manifest: `deps` are path dependencies on sibling crates.
fn manifest(name: &str, deps: &[&str]) -> String {
    let deps: String = deps
        .iter()
        .map(|dep| format!("{dep} = {{ path = \"../{dep}\" }}\n"))
        .collect();
    format!("[package]\nname = \"{name}\"\nversion = \"0.1.0\"\nedition = \"2021\"\n\n[dependencies]\n{deps}")
}

fn git(dir: &Path, args: &[&str]) -> String {
    let out = Command::new("git")
        .current_dir(dir)
        .env("GIT_CONFIG_GLOBAL", "/dev/null")
        .env("GIT_CONFIG_NOSYSTEM", "1")
        .env("GIT_AUTHOR_NAME", "fixture")
        .env("GIT_AUTHOR_EMAIL", "fixture@example.invalid")
        .env("GIT_COMMITTER_NAME", "fixture")
        .env("GIT_COMMITTER_EMAIL", "fixture@example.invalid")
        .args(args)
        .output()
        .unwrap();
    assert!(
        out.status.success(),
        "git {args:?}: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    String::from_utf8(out.stdout).unwrap().trim_end().to_owned()
}

fn write(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

/// A scratch repository on `main` holding the workspace; the folder is removed with `done`.
struct Repo {
    dir: PathBuf,
}

impl Repo {
    fn new(name: &str) -> Repo {
        let dir = std::env::temp_dir().join(format!("checkset-meet-{name}-{}", std::process::id()));
        let _ = fs::remove_dir_all(&dir);
        fs::create_dir_all(&dir).unwrap();
        git(&dir, &["init", "-q", "-b", "main"]);
        write(
            &dir.join("Cargo.toml"),
            "[workspace]\nmembers = [\"lib\", \"top\", \"solo\"]\nresolver = \"2\"\n",
        );
        for (name, deps) in [("lib", vec![]), ("top", vec!["lib"]), ("solo", vec![])] {
            write(&dir.join(name).join("Cargo.toml"), &manifest(name, &deps));
            write(&dir.join(name).join("src/lib.rs"), "");
        }
        git(&dir, &["add", "-A"]);
        git(&dir, &["commit", "-q", "-m", "base"]);
        Repo { dir }
    }

    /// A commit on a new branch from `from` changing `crate_name`'s source; its sha.
    fn change(&self, from: &str, branch: &str, crate_name: &str) -> String {
        git(&self.dir, &["checkout", "-q", "-b", branch, from]);
        write(&self.dir.join(crate_name).join("src/lib.rs"), &format!("// {branch}\n"));
        git(&self.dir, &["add", "-A"]);
        git(&self.dir, &["commit", "-q", "-m", branch]);
        git(&self.dir, &["rev-parse", "HEAD"])
    }

    /// The binary's output for the meet of main's `main_tip` and the branch's `branch_tip` over `base`.
    fn meet(&self, base: &str, main_tip: &str, branch_tip: &str) -> Vec<String> {
        let out = Command::new(env!("CARGO_BIN_EXE_checkset"))
            .current_dir(&self.dir)
            .args(["--meet", base, main_tip, branch_tip])
            .output()
            .unwrap();
        assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
        String::from_utf8(out.stdout)
            .unwrap()
            .lines()
            .map(str::to_owned)
            .collect()
    }

    fn done(self) {
        fs::remove_dir_all(&self.dir).unwrap();
    }
}

#[test]
fn main_changing_what_the_branchs_crate_depends_on_selects_that_crate_only() {
    let repo = Repo::new("shared");
    let base = git(&repo.dir, &["rev-parse", "HEAD"]);
    let main = repo.change(&base, "main-lib", "lib");
    let branch = repo.change(&base, "branch-top", "top");
    // main reaches lib and top, the branch reaches top: only top is both.
    assert_eq!(
        repo.meet(&base, &main, &branch),
        [
            "testing top (meet: the crates main's and the branch's changes both reach)",
            "-p",
            "top"
        ]
    );
    repo.done();
}

#[test]
fn main_changing_an_unrelated_crate_selects_nothing() {
    let repo = Repo::new("unrelated");
    let base = git(&repo.dir, &["rev-parse", "HEAD"]);
    let main = repo.change(&base, "main-solo", "solo");
    let branch = repo.change(&base, "branch-top", "top");
    assert_eq!(
        repo.meet(&base, &main, &branch),
        ["testing nothing (meet: main's and the branch's changes reach no crate in common)"]
    );
    repo.done();
}

#[test]
fn the_branchs_changes_are_read_from_its_merge_base_with_main() {
    let repo = Repo::new("merge-base");
    let base = git(&repo.dir, &["rev-parse", "HEAD"]);
    // Main changes solo; the branch, rebased on main's tip, changes top: the branch's own diff is top alone.
    let main = repo.change(&base, "main-solo", "solo");
    let branch = repo.change(&main, "branch-top", "top");
    assert_eq!(
        repo.meet(&base, &main, &branch),
        ["testing nothing (meet: main's and the branch's changes reach no crate in common)"]
    );
    repo.done();
}

impl Repo {
    /// The binary's output for the default selection, run in the repository.
    fn selection(&self) -> Vec<String> {
        let out = Command::new(env!("CARGO_BIN_EXE_checkset"))
            .current_dir(&self.dir)
            .env_remove("CHECK_BASE")
            .output()
            .unwrap();
        assert!(out.status.success(), "{}", String::from_utf8_lossy(&out.stderr));
        String::from_utf8(out.stdout)
            .unwrap()
            .lines()
            .map(str::to_owned)
            .collect()
    }
}

#[test]
fn the_default_selection_is_the_branchs_range_not_mains_newer_changes() {
    let repo = Repo::new("default-base");
    let base = git(&repo.dir, &["rev-parse", "HEAD"]);
    // Main moves on after the branch point, in a crate the branch doesn't touch.
    let main = repo.change(&base, "main-solo", "solo");
    git(&repo.dir, &["update-ref", "refs/remotes/origin/main", &main]);
    repo.change(&base, "branch-top", "top");
    assert_eq!(
        repo.selection(),
        ["testing top (changed: top; reverse dependents: none)", "-p", "top"],
        "main's solo change is not the branch's"
    );
    // The branch rebased onto main's tip: still only its own commit.
    git(&repo.dir, &["rebase", "-q", &main]);
    assert_eq!(
        repo.selection(),
        ["testing top (changed: top; reverse dependents: none)", "-p", "top"]
    );
    repo.done();
}
