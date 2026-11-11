//! A cache the gate can't use is a miss, never a failure: with a read-only cache folder, or with entries it can't read,
//! the gate prints on stdout exactly what `--full` prints, exits the same, and says so in one `NOTE cache` line on
//! stderr (a sandbox that blocks writes to the shared cache runs cold).

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::os::unix::fs::PermissionsExt;
use std::path::{Path, PathBuf};

use gate::store::CACHE_TOOL;
use support::{Recorder, fixture, run_gate, tools_present};

/// Read and list, no write.
const READ_ONLY: u32 = 0o555;
/// Read, write and list.
const WRITABLE: u32 = 0o755;
/// No access at all.
const NO_ACCESS: u32 = 0o000;
/// Read and write.
const FILE_WRITABLE: u32 = 0o644;
/// Starts the gate's cache notes.
const NOTE: &str = "NOTE cache";

fn cache_dir(repo: &Path) -> PathBuf {
    repo.join(cache::CACHE_DIR).join(CACHE_TOOL)
}

fn chmod(path: &Path, mode: u32) {
    fs::set_permissions(path, fs::Permissions::from_mode(mode)).unwrap();
}

/// The gate on `repo` matches `--full` on stdout and in its exit code, with one NOTE line on stderr.
fn assert_cold_with_one_note(repo: &Path) {
    let full = run_gate(repo, &["--full"], &Recorder::default());
    let ran = Recorder::default();
    let gate = run_gate(repo, &[], &ran);
    assert_eq!(gate.stdout, full.stdout);
    assert_eq!(gate.code, full.code);
    let notes: Vec<&str> = gate.stderr.lines().collect();
    assert_eq!(notes.len(), 1, "{}", gate.stderr);
    assert!(notes[0].starts_with(NOTE), "{}", gate.stderr);
    assert!(!ran.analyzed().is_empty(), "the files are measured");
}

#[test]
fn a_read_only_cache_folder_is_a_miss() {
    if !tools_present() {
        eprintln!("SKIP: luau-lsp, rojo, selene, stylua or git is not installed");
        return;
    }
    let repo = fixture("read-only-cache");
    let dir = cache_dir(&repo);
    fs::create_dir_all(&dir).unwrap();
    chmod(&dir, READ_ONLY);
    assert_cold_with_one_note(&repo);
    assert_eq!(fs::read_dir(&dir).unwrap().count(), 0, "nothing is written");
    chmod(&dir, WRITABLE);
}

#[test]
fn entries_it_cannot_read_are_a_miss() {
    if !tools_present() {
        eprintln!("SKIP: luau-lsp, rojo, selene, stylua or git is not installed");
        return;
    }
    let repo = fixture("unreadable-entries");
    let warm = run_gate(&repo, &[], &Recorder::default());
    assert_eq!(warm.stderr, "");
    let entries: Vec<PathBuf> = fs::read_dir(cache_dir(&repo))
        .unwrap()
        .map(|e| e.unwrap().path())
        .collect();
    assert!(!entries.is_empty());
    for entry in &entries {
        chmod(entry, NO_ACCESS);
    }
    assert_cold_with_one_note(&repo);
    for entry in &entries {
        chmod(entry, FILE_WRITABLE);
    }
}
