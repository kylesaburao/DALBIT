//! The code-hash closure on a fixture workspace: transitive path dependencies, each crate once, dev- and
//! build-dependencies left out, target-specific and table-form dependencies and workspace-inherited paths followed, and
//! a manifest it can't read with certainty refused.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

use cache::{CARGO_TOML, CacheError, SRC_DIR, code_closure_of, code_dirs_of};

/// The fixture workspace's root manifest: a path dependency every member may inherit, and one from a registry.
const ROOT: &str = r#"# The fixture's root: an apostrophe in a comment isn't a string's start.
[workspace]
members = [
    "a", "b", "c",
    "d", "e", "f", "t", "w",
]

[workspace.dependencies]
w = { path = "w" }
serde = "1"
"#;

/// The crate the closure starts at: every dependency form, with the dev- and build-dependencies that must stay out.
const A: &str = r#"[package]
name = "a" # a comment with path = "../d"
description = "a \"quoted\" [name]"

[[bin]]
name = "a"
path = "src/main.rs"

[dependencies]
b = { path = "../b", features = ["x", "y"] }
c = { path = "../c" }
w.workspace = true
serde.workspace = true
regex = "1" # it's from a registry

[dependencies.f]
path = "../f"
features = [
    "one",
]

[target.'cfg(unix)'.dependencies]
t = { path = "../t" }

[dev-dependencies]
d = { path = "../d" }

[build-dependencies]
e = { path = "../e" }

[target.'cfg(unix)'.dev-dependencies]
d = { path = "../d" }
"#;

/// Reached from `a` directly and through `b`: once in the closure.
const B: &str = "[package]\nname = \"b\"\n\n[dependencies]\nc = { path = \"../c\" }\n";
/// A leaf.
const LEAF: &str = "[package]\nname = \"leaf\"\n";

fn workspace(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("cache-closure").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    fs::write(dir.join(CARGO_TOML), ROOT).unwrap();
    for (krate, manifest) in [
        ("a", A),
        ("b", B),
        ("c", LEAF),
        ("d", LEAF),
        ("e", LEAF),
        ("f", LEAF),
        ("t", LEAF),
        ("w", LEAF),
    ] {
        fs::create_dir_all(dir.join(krate).join(SRC_DIR)).unwrap();
        fs::write(dir.join(krate).join(CARGO_TOML), manifest).unwrap();
    }
    fs::canonicalize(dir).unwrap()
}

#[test]
fn the_closure_is_transitive_deduplicated_and_runtime_only() {
    let root = workspace("closure");
    let closure = code_closure_of(&root.join("a")).unwrap();
    let crates = ["a", "b", "c", "f", "t", "w"];
    let want: Vec<PathBuf> = crates.iter().map(|c| root.join(c).join(SRC_DIR)).collect();
    assert_eq!(closure.dirs, want, "d and e are dev and build dependencies only");
    let mut manifests: Vec<PathBuf> = crates.iter().map(|c| root.join(c).join(CARGO_TOML)).collect();
    manifests.push(root.join(CARGO_TOML));
    manifests.sort();
    assert_eq!(closure.manifests, manifests, "the root is read for w");
    assert_eq!(code_dirs_of(&root.join("a")).unwrap(), want);
    assert_eq!(
        code_dirs_of(&root.join("c")).unwrap(),
        vec![root.join("c").join(SRC_DIR)]
    );
}

#[test]
fn a_manifest_it_cant_read_or_resolve_is_an_error() {
    let root = workspace("refused");
    let refused = |manifest: &str| {
        fs::write(root.join("c").join(CARGO_TOML), manifest).unwrap();
        code_dirs_of(&root.join("c"))
    };
    for manifest in [
        "[dependencies]\nb = { path = \"../b\",\n",
        "[dependencies]\n\"b\" = { path = \"../b\" }\n",
        "[dependencies]\nb = { path = \"..\\\\b\" }\n",
        "[package]\ndescription = \"\"\"\nmany lines\n\"\"\"\n",
        "[dependencies]\nb = { path = \"../b }\n",
        "[dependencies]\nb.workspace = true\nmissing.workspace = true\n",
    ] {
        assert!(
            matches!(refused(manifest), Err(CacheError::Manifest { .. })),
            "{manifest:?} is refused"
        );
    }
    assert!(
        matches!(
            refused("[dependencies]\ngone = { path = \"../gone\" }\n"),
            Err(CacheError::Io { .. })
        ),
        "a missing folder"
    );
}
