//! The default selection's base is the branch's own range: `git merge-base HEAD origin/main` to HEAD, with the working
//! tree. On a scratch git repository holding a three-crate Cargo workspace (`top` depends on `lib` by path; `solo`
//! depends on nothing), with no registry and no network, main changes `solo` after the branch point and the branch
//! changes `top`: the selection names `top` only, before and after the branch is rebased onto main's tip. It catches a
//! diff taken against main's tip rather than the fork point, which hands main's newer changes to the branch.
//!
//! Run: cargo test -p checkset --test default_base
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

    fn done(self) {
        fs::remove_dir_all(&self.dir).unwrap();
    }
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
        [
            "testing top (changed: top; reverse dependents: none)",
            "fmt clippy test",
            "-p",
            "top"
        ],
        "main's solo change is not the branch's"
    );
    // The branch rebased onto main's tip: still only its own commit.
    git(&repo.dir, &["rebase", "-q", &main]);
    assert_eq!(
        repo.selection(),
        [
            "testing top (changed: top; reverse dependents: none)",
            "fmt clippy test",
            "-p",
            "top"
        ]
    );
    repo.done();
}
